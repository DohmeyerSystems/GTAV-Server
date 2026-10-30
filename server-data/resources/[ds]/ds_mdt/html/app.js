'use strict';

// Sicherheit: Daten von Spielern (Namen, Gründe, Berichte) nur per textContent einsetzen, nie per innerHTML.

const RESOURCE = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_mdt';
const $ = (id) => document.getElementById(id);
const asArray = (v) => (Array.isArray(v) ? v : Object.values(v || {}));
const FEHLER = 'Das hat nicht geklappt. Versuch es gleich noch einmal.';
const RANG_FEHLT = 'Dafür reicht dein Dienstgrad nicht.';

let dash = null;          // Dashboard-Daten (inkl. Strafkatalog)
let currentTab = 'dashboard';
let refreshTimer = null;

// ---------------------------------------------------------------------------
// Grundlagen
// ---------------------------------------------------------------------------

function el(tag, className, text) {
    const node = document.createElement(tag);
    if (className) node.className = className;
    if (text !== undefined && text !== null) node.textContent = String(text);
    return node;
}

function append(parent, ...children) {
    for (const c of children) if (c) parent.appendChild(typeof c === 'string' ? document.createTextNode(c) : c);
    return parent;
}

// cls: 'primary' (Hauptaktion), sonst sekundär ('ghost …')
function button(label, cls, onClick) {
    const b = el('button', cls && cls.startsWith('primary') ? cls : 'ghost ' + (cls || ''), label);
    b.addEventListener('click', onClick);
    return b;
}

// Badge mit Wort und Symbol: good / warn / bad / no / info
function tag(text, kind) { return el('span', 'tag' + (kind ? ' sym ' + kind : ''), text); }

function mono(text) { return el('span', 'mono', text); }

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

async function req(name, ...args) {
    const res = await post('request', { name, args });
    return res ? [res.result, res.extra] : [null, null];
}

function toast(text, ok = true) {
    const t = el('div', 'toast ' + (ok ? 'good' : 'bad'), text);
    t.setAttribute('role', ok ? 'status' : 'alert');
    // Fehler bleiben länger stehen und lassen sich wegklicken
    if (!ok) t.addEventListener('click', () => t.remove());
    $('toasts').appendChild(t);
    setTimeout(() => t.remove(), ok ? 3500 : 12000);
}

function money(v) { return '$ ' + Number(v || 0).toLocaleString('de-DE'); }

// Unumkehrbares braucht einen zweiten Klick innerhalb von 3 s
let scharf = null;
function zweiterKlick(b, frage) {
    if (scharf && scharf.b === b) { clearTimeout(scharf.t); scharf = null; return true; }
    if (scharf) { scharf.b.textContent = scharf.text; scharf.b.classList.remove('armed'); clearTimeout(scharf.t); }
    const text = b.textContent;
    b.textContent = frage;
    b.classList.add('armed');
    scharf = { b, text, t: setTimeout(() => { b.textContent = text; b.classList.remove('armed'); scharf = null; }, 3000) };
    return false;
}

// Bestätigung für Geld und Haft: nennt Betrag und Person
let bestaetigung = null;
function bestaetigen(titel, teile, knopf) {
    return new Promise((resolve) => {
        $('confirm-title').textContent = titel;
        $('confirm-text').replaceChildren(...teile.map((t) => (Array.isArray(t) ? el('b', null, t[0]) : document.createTextNode(t))));
        $('confirm-yes').textContent = knopf;
        $('confirm').classList.remove('hidden');
        bestaetigung = resolve;
        $('confirm-yes').focus();
    });
}
function bestaetigungZu(ja) {
    $('confirm').classList.add('hidden');
    if (bestaetigung) { const r = bestaetigung; bestaetigung = null; r(ja); }
}

function details(rows) {
    const dl = el('dl', 'details');
    for (const [k, v] of rows) {
        const dd = el('dd');
        if (v instanceof Node) dd.appendChild(v); else dd.textContent = v || '–';
        append(dl, el('dt', null, k), dd);
    }
    return dl;
}

function card(title, ...children) {
    const c = el('div', 'card');
    if (title) c.appendChild(el('h2', null, title));
    return append(c, ...children);
}

function cardCount(title, n, ...children) {
    const c = el('div', 'card');
    c.appendChild(append(el('h2', null, title), el('span', 'count', n)));
    return append(c, ...children);
}

function emptyText(text) { return el('div', 'empty', text); }

function input(type, placeholder, value) {
    const i = el(type === 'textarea' ? 'textarea' : 'input');
    if (type !== 'textarea') i.type = type;
    if (placeholder) i.placeholder = placeholder;
    if (value !== undefined) i.value = value;
    return i;
}

function field(label, control) {
    const l = el('label', 'field');
    return append(l, el('span', null, label), control);
}

function item(onClick) {
    const i = el(onClick ? 'button' : 'div', 'item');
    if (onClick) i.addEventListener('click', onClick);
    return i;
}

function openModal(title, ...body) {
    $('modal-title').textContent = title;
    $('modal-body').replaceChildren(...body.filter(Boolean));
    $('modal').classList.remove('hidden');
    const f = $('modal-body').querySelector('input, textarea');
    if (f) setTimeout(() => f.focus(), 50);
}

function closeModal() { $('modal').classList.add('hidden'); }

function actions(...btns) { return append(el('div', 'actions'), button('Abbrechen', '', closeModal), ...btns); }

// Kopfzeile: Titel + (höchstens eine) Hauptaktion rechts
function setHeader(title, ...acts) {
    $('title').textContent = title;
    $('top-actions').replaceChildren(...acts.filter(Boolean));
}

function setContent(...nodes) {
    $('content').replaceChildren(...nodes.filter(Boolean));
    $('content').scrollTop = 0;
}

function statusChip(n, label) {
    return append(el('span', 'st st-' + n), el('b', null, n), label ? el('span', null, label) : null);
}

function parse(json) {
    try { return asArray(JSON.parse(json)); } catch (e) { return []; }
}

// ---------------------------------------------------------------------------
// Leitstelle (Dashboard)
// ---------------------------------------------------------------------------

async function loadDashboard() {
    const [data] = await req('getDashboard');
    if (!data) return;
    dash = normalizeDash(data);
    sidebar();
    if (currentTab === 'dashboard') renderDashboard();
}

function normalizeDash(d) {
    d.officers = asArray(d.officers);
    d.dispatches = asArray(d.dispatches);
    d.warrants = asArray(d.warrants);
    d.penalCode = asArray(d.penalCode);
    // Lua schickt die Funkstatus 1–6 als JSON-Liste (Index 0 = Status 1) – sonst wäre jeder Knopf um eins verschoben
    d.statusList = Array.isArray(d.statuses)
        ? d.statuses.map((label, i) => ({ n: i + 1, label })).filter((s) => s.label)
        : Object.entries(d.statuses || {}).map(([k, v]) => ({ n: Number(k), label: v })).sort((a, b) => a.n - b.n);
    return d;
}

function sidebar() {
    const [firm, ...rest] = String(dash.title || 'MDT').split(' · ');
    $('firm').textContent = firm;
    $('device-name').textContent = rest.join(' · ') || 'Mobile Data Terminal';
    // Der Server setzt den Rufnamen vor den Namen – hier steht er in der Zeile darunter
    const cs = dash.me.callsign;
    $('me-name').textContent = cs && dash.me.name.startsWith(cs + ' ') ? dash.me.name.slice(cs.length + 1) : dash.me.name;
    $('me-rang').replaceChildren(...(cs ? [mono(cs), ' · '] : []), `${dash.me.job} · ${dash.me.grade}`);
    const me = dash.officers.find((o) => o.source === dash.me.source);
    $('me-status').replaceChildren(me ? statusChip(me.status, me.statusLabel) : el('span', 'me-rang', 'Kein Funkstatus'));

    const offen = dash.dispatches.filter((d) => !d.assigned).length;
    const panik = dash.dispatches.some((d) => d.type === 'panik');
    const b = $('badge-dashboard');
    b.textContent = offen;
    b.classList.toggle('hidden', !offen);
    b.classList.toggle('alarm', panik);
    const w = $('badge-fahndungen');
    w.textContent = dash.warrants.length;
    w.classList.toggle('hidden', !dash.warrants.length);
}

function renderDashboard() {
    const me = dash.officers.find((o) => o.source === dash.me.source);
    setHeader('Leitstelle');

    // Notrufe – Panik zuerst, dann offene, dann übernommene
    const order = (d) => (d.type === 'panik' ? 0 : d.assigned ? 2 : 1);
    const calls = el('div', 'list');
    for (const d of [...dash.dispatches].sort((a, b) => order(a) - order(b))) {
        const it = el('div', 'item' + (d.type === 'panik' ? ' panik' : ''));
        const ort = [d.caller, d.phone ? 'Tel. ' + d.phone : null, d.street].filter(Boolean).join(' · ');
        const main = append(el('div', 'main'),
            append(el('div', 't'), mono('#' + d.id), d.title,
                d.type === 'panik' ? tag('Notfall', 'bad') : null,
                d.type === 'kontrolle' ? tag('Verkehrskontrolle', 'warn') : null,
                d.assigned ? tag('Übernommen: ' + d.assigned, 'good') : tag('Offen', 'warn')),
            el('div', 'm', `${d.time}${ort ? ' · ' + ort : ''}`),
            d.text ? el('div', 'b', d.text) : null);
        const acts = append(el('div', 'acts'), button('Wegpunkt', 'small', () => post('waypoint', d.coords)));
        if (!d.assigned) {
            acts.appendChild(button('Übernehmen', 'small', async () => {
                const [ok] = await req('assignDispatch', d.id);
                if (!ok) return toast('Der Einsatz ist nicht mehr offen.', false);
                post('waypoint', d.coords);
                toast('Einsatz übernommen – Status 3, Wegpunkt gesetzt.');
                loadDashboard();
            }));
        }
        calls.appendChild(append(it, main, acts));
    }
    const dispatchCard = cardCount('Notrufe und Meldungen', dash.dispatches.length, dash.dispatches.length ? calls : emptyText('Keine Notrufe. Neue Meldungen erscheinen hier automatisch.'));

    // Eigene Einheit: Funkstatus + Rufname
    const grid = el('div', 'status-grid');
    for (const s of dash.statusList) {
        const b = append(el('button', 'status-btn' + (me && me.status === s.n ? ' on' : '')), statusChip(s.n), el('span', null, s.label));
        b.setAttribute('aria-pressed', String(!!(me && me.status === s.n)));
        b.addEventListener('click', async () => {
            const [ok] = await req('setStatus', s.n);
            if (!ok) return toast(FEHLER, false);
            toast(`Status ${s.n}: ${s.label}`);
            loadDashboard();
        });
        grid.appendChild(b);
    }
    const callsign = input('text', 'z. B. 1-ADAM-12', dash.me.callsign);
    callsign.maxLength = 10;
    callsign.classList.add('plate');
    const saveCs = async () => {
        const [ok] = await req('setCallsign', callsign.value);
        toast(ok ? 'Rufname gespeichert.' : 'Gib einen Rufnamen mit höchstens 10 Zeichen ein.', ok);
        if (ok) loadDashboard();
    };
    callsign.addEventListener('keydown', (e) => { if (e.key === 'Enter') saveCs(); });
    const unit = card('Meine Einheit', grid, field('Rufname', append(el('div', 'line'), callsign, button('Rufname speichern', '', saveCs))));

    // Beamte im Dienst
    const table = el('table');
    append(table, append(el('tr'), el('th', null, 'Rufname'), el('th', null, 'Name'), el('th', null, 'Status'), el('th', 'num', 'Funk')));
    for (const o of dash.officers) {
        append(table, append(el('tr'),
            append(el('td'), mono(o.callsign || '–')),
            append(el('td'), el('div', null, o.name), el('div', 'me-rang', `${o.job} · ${o.grade}`)),
            append(el('td'), statusChip(o.status, o.statusLabel)),
            append(el('td', 'num'), o.radio ? mono(`${o.radio} MHz`) : '–')));
    }
    const officers = cardCount('Im Dienst', dash.officers.length, dash.officers.length ? table : emptyText('Niemand im Dienst.'));

    // Aktive Fahndungen
    const wl = el('div', 'list');
    for (const w of dash.warrants) {
        wl.appendChild(append(item(() => (w.typ === 'person' ? openPerson(w.ziel) : openVehicleSearch(w.ziel))), append(el('div', 'main'),
            append(el('div', 't'), w.typ === 'fahrzeug' ? mono(w.ziel_label) : w.ziel_label, tag(w.typ === 'person' ? 'Person' : 'Fahrzeug')),
            el('div', 'm', `#${w.id} · ${w.datum}`), el('div', 'b', w.grund))));
    }
    const warrantsCard = cardCount('Aktive Fahndungen', dash.warrants.length, dash.warrants.length ? wl : emptyText('Keine aktiven Fahndungen.'));

    setContent(append(el('div', 'cols wide'),
        append(el('div', 'stack'), dispatchCard, officers),
        append(el('div', 'stack'), unit, warrantsCard)));
}

// ---------------------------------------------------------------------------
// Personen
// ---------------------------------------------------------------------------

function renderPersonSearch(initial) {
    setHeader('Personen');
    const q = input('text', 'Name, Bürger-ID oder Telefonnummer', initial || '');
    const results = el('div');
    const search = async () => {
        if (q.value.trim().length < 2) return toast('Gib mindestens 2 Zeichen ein.', false);
        const [list] = await req('searchPersons', q.value);
        const arr = asArray(list);
        if (!arr.length) return results.replaceChildren(el('p', 'sub', `Keine Person zu „${q.value.trim()}“ gefunden. Prüfe die Schreibweise oder suche nach der Bürger-ID.`));
        const l = el('div', 'list');
        for (const p of arr) {
            l.appendChild(append(item(() => openPerson(p.citizenid)), append(el('div', 'main'),
                append(el('div', 't'), p.name, p.warrant ? tag('Fahndung', 'bad') : null),
                append(el('div', 'm'), mono(p.citizenid), ` · geb. ${p.birthdate || '–'}`))));
        }
        results.replaceChildren(el('div', 'sec', `${arr.length} Treffer`), l);
        results.lastChild.style.marginTop = '12px';
    };
    q.addEventListener('keydown', (e) => { if (e.key === 'Enter') search(); });
    setContent(el('p', 'sub', 'Suche in allen Einwohnern von Los Santos.'),
        append(el('div', 'line'), q, button('Suchen', 'primary', search)), results);
    q.focus();
    if (initial) search();
}

async function openPerson(citizenid) {
    switchTab('personen', true);
    const [p] = await req('getPerson', citizenid);
    if (!p) return toast('Keine Person mit dieser Bürger-ID gefunden.', false);
    const lic = p.licences || {};
    const vehicles = asArray(p.vehicles);
    const bills = asArray(p.bills);
    const records = asArray(p.records);
    const notes = asArray(p.notes);

    setHeader(p.name, button('Zur Suche', '', () => renderPersonSearch()), button('Strafe verhängen', 'primary', () => chargeModal(p)));

    const kopf = append(el('div', 'akte-kopf'), mono(p.citizenid),
        p.online ? tag('In der Stadt', 'good') : tag('Nicht in der Stadt', 'no'),
        el('span', 'spacer'),
        p.konto ? button(p.konto.gefroren ? 'Konto freigeben' : 'Konto einfrieren', p.konto.gefroren ? '' : 'danger', () => kontoModal(p)) : null,
        button('Fahndung anlegen', '', () => warrantModal('person', p.citizenid, p.name)),
        button('Bericht schreiben', '', () => reportModal([p.citizenid])));

    const banner = p.warrant ? append(el('div', 'banner'), el('span', 'ic'), append(el('div'),
        el('b', null, `Fahndung #${p.warrant.id}`), el('p', null, p.warrant.grund), el('small', null, `${p.warrant.autor} · ${p.warrant.datum}`))) : null;

    const vl = el('div', 'list');
    for (const v of vehicles) {
        vl.appendChild(append(item(() => openVehicleSearch(v.plate)), append(el('div', 'main'),
            append(el('div', 't'), mono(v.plate), v.impounded ? tag('Abschlepphof', 'warn') : null), el('div', 'm', v.label))));
    }

    const bl = el('div', 'list');
    for (const b of bills) {
        bl.appendChild(append(el('div', 'item'), append(el('div', 'main'),
            append(el('div', 't'), money(b.betrag), tag(b.typ === 'bussgeld' ? 'Bußgeld' : 'Rechnung', b.typ === 'bussgeld' ? 'warn' : 'info')),
            el('div', 'm', b.job), el('div', 'b', b.grund))));
    }

    const rl = el('div', 'list');
    for (const r of records) {
        const charges = parse(r.delikte);
        rl.appendChild(append(el('div', 'item'), append(el('div', 'main'),
            append(el('div', 't'), charges.map((c) => c.label).join(', ') || 'Eintrag',
                r.bussgeld ? el('span', 'tag money', money(r.bussgeld)) : null,
                r.haft ? tag(`${r.haft} Min. Haft · ${r.haft_status}`, r.haft_status === 'ausstehend' || r.haft_status === 'Zelle ausstehend' ? 'bad' : 'no') : null),
            el('div', 'm', `#${r.id} · ${r.datum} · ${r.beamter}`),
            r.notiz ? el('div', 'b', r.notiz) : null)));
    }

    const nl = el('div', 'list');
    for (const n of notes) {
        const del = button('Löschen', 'small danger', async () => {
            if (!zweiterKlick(del, 'Wirklich löschen?')) return;
            const [ok] = await req('deleteNote', n.id);
            toast(ok ? 'Notiz gelöscht.' : RANG_FEHLT, ok);
            if (ok) openPerson(p.citizenid);
        });
        nl.appendChild(append(el('div', 'item'), append(el('div', 'main'), el('div', 'b', n.text), el('div', 'm', `${n.autor} · ${n.datum}`)), del));
    }
    const noteInput = input('textarea', 'Was sollen Kollegen über diese Person wissen?');
    noteInput.rows = 2;
    const noteAdd = button('Notiz speichern', '', async () => {
        const [ok] = await req('addNote', p.citizenid, noteInput.value);
        toast(ok ? 'Notiz gespeichert.' : 'Die Notiz braucht mindestens 2 Zeichen.', ok);
        if (ok) openPerson(p.citizenid);
    });

    const licTag = (has, label) => tag(label, has ? 'good' : 'no');

    setContent(kopf, banner,
        append(el('div', 'cols three'),
            card('Stammdaten', details([['Geburtsdatum', p.birthdate], ['Geschlecht', p.gender], ['Nationalität', p.nationality], ['Telefon', p.phone ? mono(p.phone) : '–'], ['Beruf', p.job],
                ['Bankkonto', p.konto ? append(el('span'), mono(p.konto.nr), ' ', p.konto.gefroren ? tag(p.konto.von === 'mdt' ? 'Eingefroren (MDT)' : 'Eingefroren', 'bad') : tag('Aktiv', 'good')) : '–']])),
            card('Lizenzen', details([
                ['Führerschein', licTag(lic.driver, lic.driver ? (p.klassen ? `Klasse ${p.klassen}` : 'vorhanden') : 'keiner')],
                ['Waffenschein', licTag(lic.weapon, lic.weapon ? 'vorhanden' : 'keiner')]])),
            cardCount('Fahrzeuge', vehicles.length, vehicles.length ? vl : emptyText('Keine Fahrzeuge.'))),
        append(el('div', 'cols'),
            cardCount('Strafregister', records.length, records.length ? rl : emptyText('Keine Einträge.')),
            append(el('div', 'stack'),
                cardCount('Offene Rechnungen und Bußgelder', bills.length, bills.length ? bl : emptyText('Nichts offen.')),
                cardCount('Notizen', notes.length, notes.length ? nl : null, noteInput, append(el('div', 'line end'), noteAdd)))));
}

// ---------------------------------------------------------------------------
// Strafen verhängen
// ---------------------------------------------------------------------------

// Klassen-Kennzeichen: I = Ordnungswidrigkeit, M = Vergehen (Zelle), F = Verbrechen (Staatsgefängnis)
function klasseTag(k) {
    const name = (dash.klassen || {})[k] || k;
    return el('span', 'klasse k-' + String(k).toLowerCase(), k ? name : '');
}

function chargeModal(person) {
    const selected = new Set();
    const list = el('div', 'charges');
    const maxJail = dash.maxJail || 120;
    const zelleMax = dash.zelleMax || 30;
    let fine = 0; let jail = 0; let felony = false; let deckel = maxJail;

    const fineB = el('b'); const jailB = el('b'); const jailHint = el('small');
    const ortB = el('b'); const ortHint = el('small');
    const sum = append(el('div', 'sum'),
        append(el('div'), el('span', null, 'Bußgeld'), fineB),
        append(el('div'), el('span', null, 'Haft'), jailB, jailHint),
        append(el('div', 'sum-wide'), el('span', null, 'Haftort'), ortB, ortHint));

    const update = () => {
        fine = 0; jail = 0; felony = false;
        let fs = false; let ws = false;
        for (const c of dash.penalCode) if (selected.has(c.id)) {
            fine += c.fine; jail += c.jail;
            if (c.klasse === 'F') felony = true;
            if (c.fs) fs = true;
            if (c.ws) ws = true;
        }
        deckel = felony ? maxJail : zelleMax;
        fineB.textContent = money(fine);
        jailB.textContent = jail ? `${Math.min(jail, deckel)} Min.` : '–';
        jailHint.textContent = jail > deckel ? `auf ${deckel} Min. gedeckelt (Summe ${jail})` : '';
        ortB.textContent = !jail ? 'keine Haft' : felony ? 'Staatsgefängnis (Verbrechen)' : 'Zelle im Revier (Vergehen)';
        const hinweise = [];
        if (!felony && jail) hinweise.push('Im Revier per Ziel-Auge „In Zelle sperren“ – Minuten und Grund sind dort vorausgefüllt.');
        if (fs) hinweise.push('Führerschein einziehen.');
        if (ws) hinweise.push('Waffenschein einziehen.');
        ortHint.textContent = hinweise.join(' ');
        jailNowRow.classList.toggle('hidden', !felony);
        submit.disabled = !selected.size;
    };

    let lastCat = null;
    for (const c of dash.penalCode) {
        if (c.category !== lastCat) { list.appendChild(el('div', 'charge-cat', c.category)); lastCat = c.category; }
        const row = el('label', 'pick');
        const cb = el('input');
        cb.type = 'checkbox';
        cb.addEventListener('change', () => {
            if (cb.checked) selected.add(c.id); else selected.delete(c.id);
            row.classList.toggle('on', cb.checked);
            update();
        });
        const lbl = el('span', 'lbl', c.label);
        if (c.hinweis || c.fs || c.ws) lbl.append(el('small', 'zusatz', [c.fs ? 'Führerschein einziehen' : '', c.ws ? 'Waffenschein einziehen' : '', c.hinweis || ''].filter(Boolean).join(' · ')));
        append(row, cb, el('span', 'id', c.id), klasseTag(c.klasse), lbl, el('span', 'val', `${money(c.fine)}${c.jail ? ` · ${c.jail} Min.` : ''}`));
        list.appendChild(row);
    }

    const note = input('textarea', 'Was ist passiert? (optional)');
    note.rows = 3;
    const reportId = input('number', 'z. B. 42 (optional)');
    const jailNow = el('input');
    jailNow.type = 'checkbox';
    jailNow.checked = true;
    const jailNowRow = append(el('label', 'pick'), jailNow, el('span', 'lbl', 'Haft im Staatsgefängnis sofort vollstrecken – die Person muss neben dir stehen, sonst bleibt die Haft „ausstehend“.'));

    const submit = button('Weiter zur Bestätigung', 'primary', async () => {
        if (!selected.size) return;
        const teile = ['', [money(fine)], ' Bußgeld'];
        if (jail) teile.push(' und ', [`${Math.min(jail, deckel)} Min. Haft`], felony ? ' im Staatsgefängnis' : ' in der Zelle im Revier');
        teile.push(' für ', [person.name], ` (${selected.size} ${selected.size === 1 ? 'Delikt' : 'Delikte'}).`);
        if (!(await bestaetigen('Strafe verhängen?', teile, 'Strafe verhängen'))) return;
        submit.disabled = true;
        const [ok, result] = await req('applyCharges', {
            citizenid: person.citizenid, charges: [...selected], note: note.value,
            reportId: reportId.value ? Number(reportId.value) : null, jailNow: felony && jailNow.checked,
        });
        submit.disabled = false;
        if (!ok) return toast(typeof result === 'string' ? result : FEHLER, false);
        closeModal();
        const haft = result.jail ? ` · ${result.jail} Min. Haft (${result.jailStatus})` : '';
        const lizenz = [result.fs ? 'Führerschein' : '', result.ws ? 'Waffenschein' : ''].filter(Boolean).join(' und ');
        toast(`Eintrag #${result.recordId}: ${money(result.fine)} Bußgeld${haft}${lizenz ? ` · ${lizenz} einziehen` : ''}`);
        openPerson(person.citizenid);
    });

    update();
    openModal(`Strafe verhängen: ${person.name}`,
        list, sum,
        jailNowRow,
        append(el('div', 'cols'), field('Sachverhalt', note), field('Zugehöriger Bericht (Nr.)', reportId)),
        actions(submit));
}

// ---------------------------------------------------------------------------
// Fahrzeuge
// ---------------------------------------------------------------------------

function renderVehicleSearch(initial) {
    setHeader('Fahrzeuge');
    const q = input('text', 'Kennzeichen, z. B. 46EEK572', initial || '');
    q.maxLength = 8;
    q.classList.add('plate');
    const result = el('div', 'stack');
    const search = async () => {
        if (!q.value.trim()) return toast('Gib ein Kennzeichen ein.', false);
        const [v] = await req('searchVehicle', q.value);
        if (!v) return result.replaceChildren(el('p', 'sub', 'Dieses Kennzeichen ist ungültig. Prüfe die Eingabe.'));
        const banner = v.warrant ? append(el('div', 'banner'), el('span', 'ic'), append(el('div'),
            el('b', null, `Fahndung #${v.warrant.id}`), el('p', null, v.warrant.grund))) : null;
        const pap = v.owner && v.owner.papiere;
        const rows = v.owner
            ? [['Fahrzeug', v.owner.vehicle], ['Halter', v.owner.name], ['Bürger-ID', mono(v.owner.citizenid)]]
            : [['Halter', tag('Nicht im Register', 'warn')]];
        if (pap) {
            rows.push(['Zulassung', pap.zugelassen ? tag('Zugelassen', 'good') : (pap.kurzzeit ? tag(`Kurzzeit bis ${pap.kurzzeit}`, 'warn') : tag('Nicht zugelassen', 'bad'))]);
            rows.push(['Versicherung', pap.versicherung ? tag(pap.versicherung, 'good') : tag('Keine', 'bad')]);
            rows.push(['HU', pap.huGueltig ? tag(`Gültig bis ${pap.hu}`, 'good') : tag(`Abgelaufen (${pap.hu})`, 'bad')]);
        }
        const history = el('div', 'list');
        for (const h of asArray(v.history)) {
            history.appendChild(append(el('div', 'item'), append(el('div', 'main'), el('div', 't', `${h.von} an ${h.an}`), el('div', 'm', h.datum))));
        }
        const kontrollen = el('div', 'list');
        for (const k of asArray(v.kontrollen)) {
            kontrollen.appendChild(append(el('div', 'item'), append(el('div', 'main'),
                el('div', 't', k.ergebnis ? `${k.ergebnis}${k.notiz ? ` – ${k.notiz}` : ''}` : 'Läuft'),
                el('div', 'm', `${k.datum} · ${k.beamter}${k.ort ? ` · ${k.ort}` : ''}`))));
        }
        const acts = append(el('div', 'line'),
            v.owner ? button('Akte des Halters', '', () => openPerson(v.owner.citizenid)) : null,
            v.warrant ? null : button('Fahndung anlegen', '', () => warrantModal('fahrzeug', v.plate, v.plate)));
        result.replaceChildren(...[banner,
            append(el('div', 'cols'),
                append(card(null), append(el('h2'), 'Kennzeichen ', mono(v.plate)), details(rows), acts),
                cardCount('Halterwechsel', asArray(v.history).length, asArray(v.history).length ? history : emptyText('Keine Halterwechsel.'))),
            cardCount('Verkehrskontrollen', asArray(v.kontrollen).length, asArray(v.kontrollen).length ? kontrollen : emptyText('Dieses Kennzeichen wurde noch nicht kontrolliert.'))].filter(Boolean));
    };
    q.addEventListener('keydown', (e) => { if (e.key === 'Enter') search(); });
    setContent(el('p', 'sub', 'Halterabfrage über die Zulassungsstelle.'),
        append(el('div', 'line'), q, button('Abfragen', 'primary', search)), result);
    q.focus();
    if (initial) search();
}

function openVehicleSearch(plate) {
    switchTab('fahrzeuge', true);
    renderVehicleSearch(plate);
}

// ---------------------------------------------------------------------------
// Fahndungen
// ---------------------------------------------------------------------------

// Ohne Ziel: Typ und Ziel im Dialog wählen
// Bankkonto einfrieren/freigeben (ds_bank)
function kontoModal(p) {
    const k = p.konto;
    if (k.gefroren) {
        const send = button('Konto freigeben', 'primary', async () => {
            const [ok, err] = await req('kontoEinfrieren', p.citizenid, false);
            toast(ok ? 'Konto freigegeben.' : err || FEHLER, ok);
            if (ok) { closeModal(); openPerson(p.citizenid); }
        });
        return openModal(`Konto freigeben: ${p.name}`, el('p', 'sub', `Konto ${k.nr} ist eingefroren${k.grund ? `: ${k.grund}` : ''}${k.wer ? ` (${k.wer})` : ''}.`), actions(send));
    }
    const reason = input('textarea', 'Aktenzeichen, Grund (z. B. Geldwäsche-Verdacht)');
    reason.rows = 3;
    const send = button('Konto einfrieren', 'primary', async () => {
        const [ok, err] = await req('kontoEinfrieren', p.citizenid, true, reason.value);
        toast(ok ? 'Konto eingefroren – keine Ein- und Ausgänge mehr.' : err || FEHLER, ok);
        if (ok) { closeModal(); openPerson(p.citizenid); }
    });
    openModal(`Konto einfrieren: ${p.name}`, el('p', 'sub', `Konto ${k.nr}. Gehalt, Kartenzahlung, Überweisungen und Abhebungen sind danach gesperrt, bis es freigegeben wird.`),
        field('Grund', reason), actions(send));
}

function warrantModal(typ, ziel, label) {
    const reason = input('textarea', 'Grund, Beschreibung, Gefährlichkeit …');
    reason.rows = 4;
    let typSel = null; let zielIn = null;
    if (!ziel) {
        typSel = el('select');
        append(typSel, Object.assign(el('option', null, 'Fahrzeug (Kennzeichen)'), { value: 'fahrzeug' }), Object.assign(el('option', null, 'Person (Bürger-ID)'), { value: 'person' }));
        zielIn = input('text', 'Kennzeichen oder Bürger-ID');
        zielIn.classList.add('plate');
    }
    const send = button('Fahndung ausschreiben', 'primary', async () => {
        const t = typSel ? typSel.value : typ;
        const z = zielIn ? zielIn.value.trim().toUpperCase() : ziel;
        if (!z) return toast('Gib ein Kennzeichen oder eine Bürger-ID ein.', false);
        if (reason.value.trim().length < 3) return toast('Gib einen Grund an (mindestens 3 Zeichen).', false);
        const [ok, err] = await req('createWarrant', t, z, reason.value);
        if (!ok) return toast(err || FEHLER, false);
        closeModal();
        toast('Fahndung ausgeschrieben – alle Streifen wurden informiert.');
        loadDashboard();
        if (currentTab === 'fahndungen') renderWarrants(true);
    });
    openModal(ziel ? `Fahndung: ${label}` : 'Neue Fahndung',
        ziel ? el('p', 'sub', typ === 'person' ? 'Personenfahndung / Haftbefehl. Geht sofort an alle Streifen.' : 'Fahrzeugfahndung. Geht sofort an alle Streifen.') : null,
        typSel ? append(el('div', 'cols'), field('Art', typSel), field('Ziel', zielIn)) : null,
        field('Grund', reason),
        actions(send));
}

async function renderWarrants(onlyActive = true) {
    const [list] = await req('getWarrants', onlyActive);
    const arr = asArray(list);
    setHeader('Fahndungen', button('Fahndung anlegen', 'primary', () => warrantModal()));

    const items = el('div', 'list');
    for (const w of arr) {
        const acts = append(el('div', 'acts'), button('Öffnen', 'small', () => (w.typ === 'person' ? openPerson(w.ziel) : openVehicleSearch(w.ziel))));
        if (w.aktiv) {
            const done = button('Erledigt', 'small', async () => {
                if (!zweiterKlick(done, 'Wirklich erledigt?')) return;
                const [ok] = await req('closeWarrant', w.id);
                toast(ok ? 'Fahndung erledigt.' : RANG_FEHLT, ok);
                loadDashboard();
                renderWarrants(onlyActive);
            });
            acts.appendChild(done);
        }
        items.appendChild(append(el('div', 'item'), append(el('div', 'main'),
            append(el('div', 't'), w.typ === 'fahrzeug' ? mono(w.ziel_label) : w.ziel_label, tag(w.typ === 'person' ? 'Person' : 'Fahrzeug'), w.aktiv ? tag('Aktiv', 'bad') : tag('Erledigt', 'good')),
            el('div', 'm', `#${w.id} · ${w.datum} · ${w.autor}${w.erledigt_von ? ' · erledigt von ' + w.erledigt_von : ''}`),
            el('div', 'b', w.grund)), acts));
    }

    const segBtn = (label, aktiv) => {
        const b = el('button', aktiv === onlyActive ? 'on' : '', label);
        b.setAttribute('aria-pressed', String(aktiv === onlyActive));
        b.addEventListener('click', () => renderWarrants(aktiv));
        return b;
    };
    const seg = append(el('div', 'seg'), segBtn('Nur aktive', true), segBtn('Alle', false));

    setContent(
        append(el('div', 'line'), el('p', 'sub', 'Neue Fahndungen gehen sofort an alle Streifen.'), el('span', 'spacer'), seg),
        arr.length ? items : el('p', 'sub', onlyActive ? 'Keine aktiven Fahndungen.' : 'Noch keine Fahndungen.'));
}

// ---------------------------------------------------------------------------
// Berichte
// ---------------------------------------------------------------------------

function reportModal(involved = []) {
    const title = input('text', 'z. B. Verkehrskontrolle Vespucci Blvd.');
    title.maxLength = 150;
    const content = input('textarea', 'Sachverhalt, Beteiligte, Maßnahmen, Beweise …');
    content.rows = 10;
    const people = input('text', 'Bürger-IDs, mit Komma getrennt', involved.join(', '));
    people.classList.add('plate');
    openModal('Einsatzbericht schreiben',
        field('Titel', title), field('Bericht', content), field('Beteiligte (Bürger-IDs)', people),
        actions(button('Bericht speichern', 'primary', async () => {
            const ids = people.value.split(',').map((s) => s.trim().toUpperCase()).filter(Boolean);
            const [ok, result] = await req('createReport', { titel: title.value, inhalt: content.value, beteiligte: ids });
            if (!ok) return toast(typeof result === 'string' ? result : FEHLER, false);
            closeModal();
            toast(`Bericht #${result} gespeichert.`);
            if (currentTab === 'berichte') renderReports();
        })));
}

async function viewReport(id) {
    const [r] = await req('getReport', id);
    if (!r) return toast('Diesen Bericht gibt es nicht mehr.', false);
    const people = el('div', 'line');
    for (const p of parse(r.beteiligte)) people.appendChild(button(p.name, 'small', () => { closeModal(); openPerson(p.citizenid); }));
    openModal(`Bericht #${r.id}: ${r.titel}`,
        el('p', 'sub', `${r.autor} · ${r.datum}`),
        people.childNodes.length ? people : null,
        el('div', 'bericht', r.inhalt),
        append(el('div', 'actions'), button('Schließen', '', closeModal)));
}

async function renderReports(query = '') {
    const [list] = await req('getReports', query);
    const arr = asArray(list);
    setHeader('Einsatzberichte', button('Bericht schreiben', 'primary', () => reportModal()));
    const q = input('text', 'Suche nach Titel, Name oder Nummer', query);
    q.addEventListener('keydown', (e) => { if (e.key === 'Enter') renderReports(q.value); });
    const items = el('div', 'list');
    for (const r of arr) {
        const involved = parse(r.beteiligte);
        items.appendChild(append(item(() => viewReport(r.id)), append(el('div', 'main'),
            append(el('div', 't'), mono('#' + r.id), r.titel),
            el('div', 'm', `${r.autor} · ${r.datum}${involved.length ? ' · ' + involved.map((p) => p.name).join(', ') : ''}`))));
    }
    setContent(
        append(el('div', 'line'), q, button('Suchen', '', () => renderReports(q.value))),
        el('p', 'sub', query ? `${arr.length} Treffer zu „${query}“.` : 'Die letzten 50 Berichte.'),
        arr.length ? items : el('p', 'sub', 'Keine Berichte gefunden.'));
}

// ---------------------------------------------------------------------------
// Strafkatalog
// ---------------------------------------------------------------------------

function renderPenalCode() {
    setHeader('Strafkatalog');
    const q = input('text', 'Delikt oder Nummer suchen');
    const table = el('table');
    const draw = () => {
        const s = q.value.trim().toLowerCase();
        table.replaceChildren(append(el('tr'), el('th', null, 'Code'), el('th', null, 'Delikt'), el('th', null, 'Klasse'), el('th', null, 'Kategorie'), el('th', 'num', 'Bußgeld'), el('th', 'num', 'Haft')));
        for (const c of dash.penalCode) {
            const klasse = (dash.klassen || {})[c.klasse] || '';
            if (s && !`${c.id} ${c.label} ${c.category} ${klasse}`.toLowerCase().includes(s)) continue;
            const delikt = el('td', null, c.label);
            if (c.hinweis || c.fs || c.ws) delikt.append(el('small', 'zusatz', [c.fs ? 'Führerschein einziehen' : '', c.ws ? 'Waffenschein einziehen' : '', c.hinweis || ''].filter(Boolean).join(' · ')));
            append(table, append(el('tr'), append(el('td'), mono(c.id)), delikt, append(el('td'), klasseTag(c.klasse)), el('td', 'muted', c.category),
                el('td', 'num', money(c.fine)), el('td', 'num', c.jail ? `${c.jail} Min.` : '–')));
        }
    };
    q.addEventListener('input', draw);
    draw();
    setContent(el('p', 'sub', 'Strafen verhängst du in der Akte einer Person. Ordnungswidrigkeit = nur Bußgeld · Vergehen = Zelle im Revier (max. 30 Min.) · Verbrechen = Staatsgefängnis.'), q, card(null, table));
}

// ---------------------------------------------------------------------------
// Navigation
// ---------------------------------------------------------------------------

function switchTab(name, keepContent) {
    currentTab = name;
    document.querySelectorAll('.nav').forEach((b) => b.classList.toggle('active', b.dataset.tab === name));
    if (keepContent) return;
    if (name === 'dashboard') renderDashboard();
    else if (name === 'personen') renderPersonSearch();
    else if (name === 'fahrzeuge') renderVehicleSearch();
    else if (name === 'fahndungen') renderWarrants(true);
    else if (name === 'berichte') renderReports();
    else if (name === 'strafkatalog') renderPenalCode();
}

document.querySelectorAll('.nav').forEach((b) => b.addEventListener('click', () => switchTab(b.dataset.tab)));
$('btn-close').addEventListener('click', () => post('close'));
$('btn-dienst').addEventListener('click', (e) => { if (zweiterKlick(e.currentTarget, 'Dienst wirklich beenden?')) post('dienstEnde'); });
$('confirm-yes').addEventListener('click', () => bestaetigungZu(true));
$('confirm-no').addEventListener('click', () => bestaetigungZu(false));

document.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape' || $('app').classList.contains('hidden')) return;
    if (!$('confirm').classList.contains('hidden')) return bestaetigungZu(false);
    if (!$('modal').classList.contains('hidden')) return closeModal();
    post('close');
});

const uhr = () => { $('clock').textContent = new Date().toLocaleTimeString('de-DE', { hour: '2-digit', minute: '2-digit' }); };
setInterval(uhr, 10000);

window.addEventListener('message', (event) => {
    const msg = event.data;
    if (!msg || !msg.action) return;
    if (msg.action === 'open') {
        dash = normalizeDash(msg.data);
        sidebar();
        uhr();
        $('app').classList.remove('hidden');
        if (msg.plate) openVehicleSearch(msg.plate); else switchTab('dashboard');
        clearInterval(refreshTimer);
        refreshTimer = setInterval(() => {
            const typing = ['INPUT', 'TEXTAREA', 'SELECT'].includes(document.activeElement && document.activeElement.tagName);
            if (currentTab === 'dashboard' && $('modal').classList.contains('hidden') && !typing) loadDashboard();
        }, 10000);
    } else if (msg.action === 'close') {
        closeModal();
        bestaetigungZu(false);
        clearInterval(refreshTimer);
        $('app').classList.add('hidden');
    }
});
