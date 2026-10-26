'use strict';

// Wichtig: Alle Daten von Spielern (Namen, Gründe, Texte) nur über textContent einsetzen,
// niemals über innerHTML – sonst könnte jemand über einen Rechnungsgrund HTML/JS einschleusen.

const RESOURCE = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_tablet';
// Akzentfarben aus dem Design System (alle mit dunkler Schrift lesbar); erste = Standard „Sunset“
const ACCENTS = ['#ff7a45', '#ffd84d', '#4fd68c', '#3fd0e6', '#5b9bff', '#c08bff', '#ff6b8a'];
const akzent = (s) => (ACCENTS.includes(s.accent) ? s.accent : ACCENTS[0]);

let state = null;

const $ = (id) => document.getElementById(id);

function el(tag, className, text) {
    const node = document.createElement(tag);
    if (className) node.className = className;
    if (text !== undefined && text !== null) node.textContent = String(text);
    return node;
}

async function post(name, data = {}) {
    try {
        const res = await fetch(`https://${RESOURCE}/${name}`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json; charset=UTF-8' },
            body: JSON.stringify(data),
        });
        return await res.json();
    } catch (e) {
        return null;
    }
}

// Leere Lua-Tabellen kommen je nach Serialisierung als {} statt [] an
const asArray = (value) => (Array.isArray(value) ? value : Object.values(value || {}));

function normalize(data) {
    data.bills = asArray(data.bills);
    data.reports = asArray(data.reports);
    data.reportCategories = asArray(data.reportCategories);
    data.keybinds = asArray(data.keybinds);
    data.character.licences = data.character.licences || {};
    return data;
}

function money(value) {
    if (state && state.settings.streamerMode) return '$ •••••';
    return '$ ' + Number(value || 0).toLocaleString('de-DE');
}

function secret(value) {
    if (state && state.settings.streamerMode) return '•••••';
    return value || '–';
}

function hexToRgba(hex, alpha) {
    const n = parseInt(hex.slice(1), 16);
    return `rgba(${(n >> 16) & 255}, ${(n >> 8) & 255}, ${n & 255}, ${alpha})`;
}

function fillDetails(target, rows) {
    target.replaceChildren();
    for (const [label, value, cls] of rows) {
        target.appendChild(el('dt', null, label));
        target.appendChild(el('dd', cls || null, value));
    }
}

// ---------------------------------------------------------------------------
// Rendern
// ---------------------------------------------------------------------------

function renderCharacter() {
    const c = state.character;
    $('char-name').textContent = c.name;
    $('char-sub').textContent = `Bürger-ID ${c.citizenid} · Server-ID ${state.server.serverId}`;
    $('char-cash').textContent = money(c.cash);
    $('char-bank').textContent = money(c.bank);

    const openTotal = state.bills.reduce((sum, b) => sum + b.betrag, 0);
    $('char-bills').textContent = state.bills.length ? `${state.bills.length} · ${money(openTotal)}` : 'keine';

    fillDetails($('char-details'), [
        ['Geburtsdatum', c.birthdate ? c.birthdate.split('-').reverse().join('.') : '–'],
        ['Geschlecht', c.gender],
        ['Nationalität', c.nationality],
        ['Telefon', secret(c.phone)],
        ['Kontonummer', secret(c.account)],
    ]);

    const job = c.job || {};
    const rows = [
        ['Arbeitgeber', job.label || '–'],
        ['Rang', job.grade || '–'],
        ['Dienst', job.onduty ? 'im Dienst' : 'außer Dienst', job.onduty ? 'status-on' : 'status-off'],
    ];
    if (c.gang) rows.push(['Gruppierung', `${c.gang.label}${c.gang.grade ? ' · ' + c.gang.grade : ''}`]);
    fillDetails($('char-job'), rows);

    const names = { id: 'Ausweis', driver: 'Führerschein', weapon: 'Waffenschein', business: 'Gewerbeschein' };
    const chips = $('char-licences');
    chips.replaceChildren();
    for (const key of Object.keys(names)) {
        if (!(key in c.licences)) continue;
        const has = c.licences[key] === true;
        chips.appendChild(el('span', 'chip ' + (has ? 'yes' : 'nein'), names[key]));
    }
    if (!chips.children.length) chips.appendChild(el('span', 'chip', 'Keine Lizenzen'));
}

function renderBills() {
    const list = $('bill-list');
    list.replaceChildren();

    const total = state.bills.reduce((sum, b) => sum + b.betrag, 0);
    $('bill-summary').textContent = state.bills.length
        ? `${state.bills.length} offene Posten · zusammen ${money(total)} · bezahlt wird vom Bankkonto`
        : 'Keine offenen Rechnungen.';

    const badge = $('bill-badge');
    badge.textContent = state.bills.length;
    badge.classList.toggle('hidden', state.bills.length === 0);

    if (!state.bills.length) {
        list.appendChild(el('div', 'empty', 'Alles bezahlt – keine offenen Posten.'));
        return;
    }

    for (const bill of state.bills) {
        const item = el('div', 'list-item');
        const main = el('div', 'main');
        const title = el('div', 'title', bill.job);
        title.appendChild(el('span', 'tag ' + bill.typ, bill.typ === 'bussgeld' ? 'Bußgeld' : 'Rechnung'));
        main.appendChild(title);
        main.appendChild(el('div', 'meta', `#${bill.id} · ausgestellt von ${bill.aussteller}`));
        main.appendChild(el('div', 'reason', bill.grund));
        item.appendChild(main);
        item.appendChild(el('div', 'amount', money(bill.betrag)));

        const pay = el('button', 'btn', 'Bezahlen');
        pay.addEventListener('click', () => {
            confirmDialog(
                `${bill.typ === 'bussgeld' ? 'Bußgeld' : 'Rechnung'} #${bill.id} bezahlen?`,
                `${money(bill.betrag)} an ${bill.job} – wird vom Bankkonto abgebucht.\n${bill.grund}`,
                async () => {
                    pay.disabled = true;
                    const res = await post('payBill', { id: bill.id });
                    if (!res || !res.ok) {
                        pay.disabled = false;
                        infoDialog('Zahlung fehlgeschlagen', (res && res.error) || 'Die Zahlung ging nicht durch. Prüfe dein Bankkonto und versuche es erneut.');
                    }
                },
                `${money(bill.betrag)} bezahlen`,
            );
        });
        item.appendChild(pay);
        list.appendChild(item);
    }
}

function renderServer() {
    const s = state.server;
    $('server-name').textContent = s.name;
    $('srv-online').textContent = `${s.online} / ${s.maxPlayers}`;
    $('srv-police').textContent = s.police;
    $('srv-ems').textContent = s.ems;

    const infos = [['Deine Server-ID', s.serverId]];
    if (s.website) infos.push(['Website', s.website]);
    if (s.discord) infos.push(['Discord', s.discord]);
    if (s.rules) infos.push(['Regelwerk', s.rules]);
    fillDetails($('srv-info'), infos);

    const select = $('report-category');
    if (!select.options.length) {
        for (const cat of state.reportCategories) select.appendChild(el('option', null, cat));
    }

    const list = $('report-list');
    list.replaceChildren();
    if (!state.reports.length) {
        list.appendChild(el('div', 'empty', 'Noch keine Anfragen.'));
    }
    for (const r of state.reports) {
        const item = el('div', 'list-item clickable');
        const main = el('div', 'main');
        const title = el('div', 'title', `#${r.id} · ${r.kategorie}`);
        title.appendChild(el('span', 'tag ' + (r.status === 'erledigt' ? 'erledigt' : 'offen'), r.status));
        if (r.letzter === 'team' && r.status !== 'erledigt') title.appendChild(el('span', 'tag neu', 'Antwort vom Team'));
        main.appendChild(title);
        const count = Number(r.nachrichten || 0);
        main.appendChild(el('div', 'meta', `${r.datum}${r.bearbeiter ? ' · ' + r.bearbeiter : ''}${count ? ` · ${count} Nachricht${count === 1 ? '' : 'en'}` : ''}`));
        main.appendChild(el('div', 'reason', r.text));
        item.appendChild(main);
        item.addEventListener('click', () => openThread(r.id));
        list.appendChild(item);
    }
}

// ---------------------------------------------------------------------------
// Support-Verlauf
// ---------------------------------------------------------------------------

let threadId = null;

async function openThread(id) {
    const thread = await post('getReportThread', { id });
    if (!thread) return infoDialog('Nicht gefunden', 'Die Anfrage konnte nicht geladen werden.');
    threadId = id;

    $('thread-title').textContent = `Anfrage #${thread.id} · ${thread.kategorie}`;
    $('thread-meta').textContent = `Status: ${thread.status}${thread.bearbeiter ? ' · Bearbeiter: ' + thread.bearbeiter : ''}`;
    $('thread-feedback').textContent = '';

    const box = $('thread-messages');
    box.replaceChildren();
    const first = el('div', 'bubble spieler');
    first.appendChild(el('span', 'who', 'Deine Anfrage'));
    first.appendChild(document.createTextNode(thread.text));
    box.appendChild(first);

    for (const m of asArray(thread.messages)) {
        const bubble = el('div', 'bubble ' + (m.autor_typ === 'team' ? 'team' : 'spieler'));
        bubble.appendChild(el('span', 'who', `${m.autor_typ === 'team' ? 'Team · ' : ''}${m.autor} · ${m.datum}`));
        bubble.appendChild(document.createTextNode(m.text));
        box.appendChild(bubble);
    }

    $('thread-reply').classList.toggle('hidden', thread.status === 'erledigt');
    $('thread').classList.remove('hidden');
    box.scrollTop = box.scrollHeight;
}

function closeThread() {
    $('thread').classList.add('hidden');
    threadId = null;
}

$('thread-close').addEventListener('click', closeThread);
$('thread-send').addEventListener('click', async () => {
    const text = $('thread-text').value.trim();
    const feedback = $('thread-feedback');
    if (text.length < 2 || threadId === null) return;
    $('thread-send').disabled = true;
    const res = await post('replyReport', { id: threadId, text });
    $('thread-send').disabled = false;
    if (res && res.ok) {
        $('thread-text').value = '';
        openThread(threadId);
        post('refresh');
    } else {
        feedback.className = 'hint error';
        feedback.textContent = (res && res.error) || 'Senden fehlgeschlagen. Bitte gleich noch einmal versuchen.';
    }
});

function renderSettings() {
    const s = state.settings;
    $('set-streamer').checked = s.streamerMode;
    $('set-scale').value = s.scale;
    $('set-scale-value').textContent = s.scale;

    const swatches = $('set-accent');
    swatches.replaceChildren();
    for (const color of ACCENTS) {
        const sw = el('button', 'swatch' + (color === akzent(s) ? ' active' : ''));
        sw.setAttribute('aria-label', `Akzentfarbe ${color}`);
        sw.style.background = color;
        sw.addEventListener('click', () => saveSettings({ accent: color }));
        swatches.appendChild(sw);
    }

    const kb = $('keybinds');
    kb.replaceChildren();
    for (const k of state.keybinds) {
        const cell = el('div');
        cell.appendChild(el('kbd', null, k.key));
        kb.appendChild(cell);
        kb.appendChild(el('div', null, k.label));
    }

    applySettings();
}

function applySettings() {
    const s = state.settings;
    document.documentElement.style.setProperty('--accent', akzent(s));
    document.documentElement.style.setProperty('--accent-soft', hexToRgba(akzent(s), 0.16));
    // Bei kleinen Auflösungen zusätzlich verkleinern, damit das Tablet immer ganz sichtbar ist
    const fit = Math.min(1, window.innerWidth / 1220, window.innerHeight / 780);
    document.documentElement.style.setProperty('--scale', (s.scale / 100) * fit);
}

function renderAll() {
    renderCharacter();
    renderBills();
    renderServer();
    renderSettings();
}

async function saveSettings(changes) {
    const saved = await post('saveSettings', changes);
    if (saved) {
        state.settings = saved;
        renderAll();
    }
}

// ---------------------------------------------------------------------------
// Dialoge
// ---------------------------------------------------------------------------

let modalConfirm = null;

function confirmDialog(title, text, onConfirm, label) {
    $('modal-title').textContent = title;
    $('modal-text').textContent = text;
    $('modal-cancel').classList.remove('hidden');
    $('modal-confirm').textContent = label || 'Bestätigen';
    modalConfirm = onConfirm;
    $('modal').classList.remove('hidden');
}

function infoDialog(title, text) {
    $('modal-title').textContent = title;
    $('modal-text').textContent = text;
    $('modal-cancel').classList.add('hidden');
    $('modal-confirm').textContent = 'Verstanden';
    modalConfirm = null;
    $('modal').classList.remove('hidden');
}

function closeModal() {
    $('modal').classList.add('hidden');
    modalConfirm = null;
}

$('modal-cancel').addEventListener('click', closeModal);
$('modal-confirm').addEventListener('click', () => {
    const fn = modalConfirm;
    closeModal();
    if (fn) fn();
});

// ---------------------------------------------------------------------------
// Bedienung
// ---------------------------------------------------------------------------

function switchTab(name) {
    const knopf = document.querySelector(`.nav-item[data-tab="${name}"]`);
    if (knopf) $('tab-title').textContent = name === 'rechnungen' ? 'Rechnungen & Bußgelder' : knopf.childNodes[1].textContent.trim();
    document.querySelectorAll('.nav-item').forEach((b) => b.classList.toggle('active', b.dataset.tab === name));
    document.querySelectorAll('.tab').forEach((t) => t.classList.toggle('active', t.id === 'tab-' + name));
    karteAktiv(name === 'karte');
}

// Karte (ds_karte als iframe): Position kommt vom Client, Wegpunkte gehen zurück
let karteFrame = null;
function karteAktiv(an) {
    if (an && !karteFrame) {
        karteFrame = document.createElement('iframe');
        karteFrame.src = 'https://cfx-nui-ds_karte/html/karte.html?dunkel=1';
        karteFrame.className = 'karte-frame';
        $('karte-rahmen').innerHTML = '';
        $('karte-rahmen').appendChild(karteFrame);
    }
    post('karte', { an });
}
window.addEventListener('message', (e) => {
    const d = e.data;
    if (!d || d.quelle !== 'ds_karte') return;
    if (d.typ === 'wegpunkt') post('karteWegpunkt', { x: d.x, y: d.y, text: d.text });
    else if (d.typ === 'plzWegpunkt') post('karteWegpunkt', { plz: d.plz });
});

document.querySelectorAll('.nav-item[data-tab]').forEach((btn) => btn.addEventListener('click', () => switchTab(btn.dataset.tab)));
$('btn-karriere').addEventListener('click', () => post('openKarriere'));

$('btn-close').addEventListener('click', () => post('close'));
$('btn-refresh').addEventListener('click', () => post('refresh'));
$('btn-hud').addEventListener('click', () => post('openHudSettings'));
$('set-streamer').addEventListener('change', (e) => saveSettings({ streamerMode: e.target.checked }));
$('set-scale').addEventListener('input', (e) => { $('set-scale-value').textContent = e.target.value; });
$('set-scale').addEventListener('change', (e) => saveSettings({ scale: Number(e.target.value) }));

$('report-send').addEventListener('click', async () => {
    const feedback = $('report-feedback');
    const text = $('report-text').value.trim();
    if (text.length < 5) {
        feedback.className = 'hint error';
        feedback.textContent = 'Bitte beschreibe dein Anliegen (mind. 5 Zeichen).';
        return;
    }
    $('report-send').disabled = true;
    const res = await post('sendReport', { category: $('report-category').value, text });
    $('report-send').disabled = false;
    if (res && res.ok) {
        $('report-text').value = '';
        feedback.className = 'hint success';
        feedback.textContent = res.staffOnline > 0
            ? `Gesendet. ${res.staffOnline} Teammitglied(er) online.`
            : 'Gesendet. Gerade ist niemand vom Team online – wir melden uns.';
    } else {
        feedback.className = 'hint error';
        feedback.textContent = (res && res.error) || 'Senden fehlgeschlagen. Bitte gleich noch einmal versuchen.';
    }
});

document.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape' || $('tablet').classList.contains('hidden')) return;
    if (!$('modal').classList.contains('hidden')) return closeModal();
    if (!$('thread').classList.contains('hidden')) return closeThread();
    post('close');
});

window.addEventListener('resize', () => { if (state) applySettings(); });

function tickClock() {
    const now = new Date();
    $('clock').textContent = now.toLocaleTimeString('de-DE', { hour: '2-digit', minute: '2-digit' });
}
setInterval(tickClock, 10000);
tickClock();

window.addEventListener('message', (event) => {
    const msg = event.data;
    if (!msg || !msg.action) return;

    if (msg.action === 'open') {
        state = normalize(msg.data);
        renderAll();
        $('report-feedback').textContent = '';
        $('tablet').classList.remove('hidden');
    } else if (msg.action === 'update' && state) {
        state = normalize(msg.data);
        renderAll();
    } else if (msg.action === 'karte') {
        if (karteFrame && karteFrame.contentWindow) {
            karteFrame.contentWindow.postMessage({ typ: 'position', x: msg.x, y: msg.y, h: msg.h }, '*');
            karteFrame.contentWindow.postMessage({ typ: 'wegpunkt', x: msg.wx, y: msg.wy }, '*');
        }
    } else if (msg.action === 'close') {
        post('karte', { an: false });
        closeModal();
        closeThread();
        $('tablet').classList.add('hidden');
    }
});
