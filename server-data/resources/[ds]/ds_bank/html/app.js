// Bank-Oberfläche: nur textContent, keine HTML-Strings aus Spieldaten.
const resource = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_bank';
const $ = (id) => document.getElementById(id);
const money = (n) => '$ ' + Math.round(Number(n) || 0).toLocaleString('de-DE');

const state = { open: false, atm: false, accounts: [], selected: null, tab: 'deposit', busy: false, shown: 0 };

const TEXT = {
    deposit: { button: 'Einzahlen', hint: 'Bargeld auf das ausgewählte Konto einzahlen.' },
    withdraw: { button: 'Abheben', hint: 'Geld vom ausgewählten Konto als Bargeld auszahlen.' },
    transfer: { button: 'Überweisen', hint: 'An eigene Konten per Klick, an andere Personen per Bürger-ID (steht im Personalausweis). Vor dem Senden prüfst du Betrag und Empfänger noch einmal.' },
};

function post(name, data) {
    return fetch(`https://${resource}/${name}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(data || {}),
    }).then((r) => r.json()).catch(() => null);
}

function el(tag, cls, text) {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined) e.textContent = text;
    return e;
}

function toast(text, kind) {
    const bad = kind === 'bad';
    const t = el('div', 'toast ' + (kind || ''), text);
    t.setAttribute('role', bad ? 'alert' : 'status');
    // Fehler bleiben länger stehen und lassen sich wegklicken
    if (bad) t.addEventListener('click', () => t.remove());
    $('toasts').appendChild(t);
    setTimeout(() => t.remove(), bad ? 12000 : 3600);
}

// Bestätigung vor Überweisungen: nennt Betrag und Empfänger
let bestaetigung = null;
function bestaetigen(amount, rows, titel, knopf) {
    return new Promise((resolve) => {
        $('confirm-title').textContent = titel || 'Überweisung prüfen';
        $('confirm-sum').textContent = money(amount);
        $('confirm-rows').replaceChildren(...rows.flatMap(([k, v]) => [el('dt', null, k), el('dd', null, v)]));
        $('confirm-yes').textContent = knopf || `${money(amount)} überweisen`;
        $('confirm').classList.remove('hidden');
        bestaetigung = resolve;
        $('confirm-yes').focus();
    });
}
function bestaetigungZu(ja) {
    $('confirm').classList.add('hidden');
    if (bestaetigung) { const r = bestaetigung; bestaetigung = null; r(ja); }
}

function current() {
    return state.accounts.find((a) => a.id === state.selected) || state.accounts[0];
}

function personal() {
    return state.accounts[0];
}

// Kontostand hochzählen
function animateBalance(target) {
    const from = state.shown, start = performance.now(), dur = 600;
    state.shown = target;
    const step = (now) => {
        const p = Math.min(1, (now - start) / dur);
        const eased = 1 - Math.pow(1 - p, 3);
        $('balance').textContent = money(from + (target - from) * eased);
        if (p < 1 && state.shown === target) requestAnimationFrame(step);
    };
    requestAnimationFrame(step);
}

function renderAccounts() {
    const box = $('accounts');
    box.replaceChildren();
    state.accounts.forEach((acc, i) => {
        const b = el('button', 'acc' + (acc.id === state.selected ? ' active' : ''));
        b.setAttribute('aria-pressed', String(acc.id === state.selected));
        b.append(el('div', 't', i === 0 ? 'Privatkonto' : (acc.type || 'Firmenkonto')));
        b.append(el('div', 'n', acc.name || acc.id));
        b.append(el('div', 'a', money(acc.amount)));
        if (acc.frozen) b.append(el('span', 'tag bad lock', 'Gesperrt'));
        b.addEventListener('click', () => select(acc.id));
        box.append(b);
    });
    $('cash').textContent = money(personal() ? personal().cash : 0);
}

function txRow(tx, i) {
    const incoming = tx.trans_type === 'deposit';
    const row = el('div', 'tx ' + (incoming ? 'in' : 'out'));
    const ic = el('div', 'ic');
    ic.setAttribute('aria-hidden', 'true');
    row.append(ic);
    const mid = el('div');
    mid.append(el('div', 'ti', tx.title || (incoming ? 'Gutschrift' : 'Belastung')));
    const who = incoming ? tx.issuer : tx.receiver;
    mid.append(el('div', 'me', [tx.message, who].filter(Boolean).join(' · ')));
    row.append(mid);
    const right = el('div', 'am', (incoming ? '+ ' : '− ') + money(tx.amount));
    const d = tx.time ? new Date(tx.time * 1000) : null;
    right.append(el('div', 'da', d ? d.toLocaleString('de-DE', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' }) : ''));
    row.append(right);
    return row;
}

function renderTx(target, list, limit) {
    target.replaceChildren();
    const items = (list || []).slice(0, limit);
    if (!items.length) {
        target.append(el('div', 'empty', 'Keine Buchungen vorhanden.'));
        return;
    }
    items.forEach((tx, i) => target.append(txRow(tx, i)));
}

function renderHistory() {
    const acc = current();
    const q = $('in-search').value.trim().toLowerCase();
    let list = (acc && acc.transactions) || [];
    if (q) {
        list = list.filter((t) => [t.title, t.message, t.issuer, t.receiver, String(t.amount)]
            .some((v) => v && String(v).toLowerCase().includes(q)));
    }
    renderTx($('tx-full'), list, 200);
}

// Eigene Konten als Empfänger (Privat und Firma): Klick setzt die Kontonummer
function renderOwnAccounts() {
    const box = $('own-accounts');
    box.replaceChildren();
    const acc = current();
    state.accounts.filter((a) => a !== acc).forEach((a) => {
        const b = el('button', $('in-recipient').value === a.id ? 'sel' : '', a === personal() ? 'Privatkonto' : (a.name || a.id));
        b.type = 'button';
        b.title = a.id;
        b.addEventListener('click', () => { $('in-recipient').value = a.id; renderOwnAccounts(); });
        box.append(b);
    });
    box.classList.toggle('hidden', !box.children.length);
}

function renderAccount() {
    const acc = current();
    if (!acc) return;
    const isPersonal = acc === personal();
    $('acc-type').textContent = isPersonal ? 'Privatkonto' : (acc.type || 'Firmenkonto');
    $('acc-name').textContent = acc.name || acc.id;
    $('acc-id').textContent = isPersonal ? 'Bürger-ID ' + acc.id : 'Konto ' + acc.id;
    $('frozen').classList.toggle('hidden', !acc.frozen);
    animateBalance(Number(acc.amount) || 0);
    renderTx($('tx-recent'), acc.transactions, 8);
    if (state.tab === 'history') renderHistory();
    $('btn-submit').disabled = !!acc.frozen;
    renderOwnAccounts();
}

function select(id) {
    state.selected = id;
    renderAccounts();
    renderAccount();
}

function moveInk() {
    const active = document.querySelector('.tab.active');
    if (!active) return;
    $('tab-ink').style.left = active.offsetLeft + 'px';
    $('tab-ink').style.width = active.offsetWidth + 'px';
}

function setTab(tab) {
    if (state.atm && (tab === 'transfer' || tab === 'kredit')) tab = 'deposit';
    state.tab = tab;
    document.querySelectorAll('.tab').forEach((b) => b.classList.toggle('active', b.dataset.tab === tab));
    moveInk();
    const kredit = tab === 'kredit';
    $('kredit-view').classList.toggle('hidden', !kredit);
    if (kredit) {
        $('form').classList.add('hidden');
        $('recent').classList.add('hidden');
        $('history-full').classList.add('hidden');
        document.querySelector('.content').classList.add('wide');
        kreditLaden();
        return;
    }
    const history = tab === 'history';
    $('form').classList.toggle('hidden', history);
    $('recent').classList.toggle('hidden', history);
    $('history-full').classList.toggle('hidden', !history);
    document.querySelector('.content').classList.toggle('wide', history);
    if (history) {
        $('in-search').value = '';
        renderHistory();
        return;
    }
    $('btn-submit').textContent = TEXT[tab].button;
    $('form-hint').textContent = TEXT[tab].hint;
    $('field-recipient').classList.toggle('hidden', tab !== 'transfer');
    renderOwnAccounts();
    $('in-amount').value = '';
    $('in-amount').focus();
}

function maxFor(tab) {
    const acc = current();
    if (tab === 'deposit') return personal() ? personal().cash || 0 : 0;
    return acc ? acc.amount || 0 : 0;
}

async function submit(e) {
    e.preventDefault();
    if (state.busy) return;
    const acc = current();
    const amount = parseInt($('in-amount').value.replace(/\D/g, ''), 10) || 0;
    if (amount < 1) return toast('Bitte einen Betrag eingeben.', 'bad');
    if (amount > maxFor(state.tab)) {
        return toast(state.tab === 'deposit' ? 'So viel Bargeld hast du nicht dabei.' : 'Der Kontostand reicht nicht aus.', 'bad');
    }
    let recipient = $('in-recipient').value.trim();
    // Kontoname eines eigenen Kontos (z. B. "Mechaniker") in die Kontonummer übersetzen
    const named = state.accounts.find((a) => a.name && a.name.toLowerCase() === recipient.toLowerCase());
    if (named) recipient = named.id;
    if (state.tab === 'transfer' && recipient === acc.id) return toast('Das ist dasselbe Konto.', 'bad');
    if (state.tab === 'transfer' && !recipient) return toast('Bitte einen Empfänger angeben.', 'bad');
    if (state.tab === 'transfer') {
        const own = state.accounts.find((a) => a.id === recipient);
        const an = own ? (own === personal() ? 'Dein Privatkonto' : `Firmenkonto ${own.name || own.id}`) : `Bürger-ID ${recipient.toUpperCase()}`;
        const rows = [['An', an], ['Von', acc === personal() ? 'Privatkonto' : (acc.name || acc.id)]];
        const zweck = $('in-comment').value.trim();
        if (zweck) rows.push(['Verwendungszweck', zweck]);
        if (!(await bestaetigen(amount, rows))) return;
    }

    state.busy = true;
    $('btn-submit').classList.add('busy');
    const res = await post('action', {
        type: state.tab,
        fromAccount: acc.id,
        amount,
        comment: $('in-comment').value.trim(),
        stateid: recipient,
    });
    state.busy = false;
    $('btn-submit').classList.remove('busy');

    if (!res) return toast('Die Bank antwortet gerade nicht. Versuch es gleich noch einmal.', 'bad');
    if (!res.ok) {
        // Ohne eigene Meldung schickt Renewed-Banking den Grund als 'notify'
        if (res.message) toast(res.message, 'bad');
        return;
    }
    state.accounts = res.accounts || state.accounts;
    const done = { deposit: 'eingezahlt', withdraw: 'abgehoben', transfer: 'überwiesen' }[state.tab];
    toast(`${money(amount)} ${done}.`, 'good');
    $('in-amount').value = '';
    $('in-comment').value = '';
    $('in-recipient').value = '';
    renderAccounts();
    renderAccount();
}

// ---------------------------------------------------------------- Privatkredit (Staatsbank, ds_firmen)
const kr = { daten: null };
const KR_STATUS = { pruefung: 'in Prüfung', aktiv: 'läuft', inkasso: 'Inkasso', getilgt: 'getilgt', abgelehnt: 'abgelehnt', abgeschrieben: 'ausgefallen' };

function krBetrag() { return parseInt($('kr-betrag').value.replace(/\D/g, ''), 10) || 0; }

function krRechnung() {
    const b = kr.daten && kr.daten.bedingungen;
    if (!b) return;
    const betrag = krBetrag(), wochen = Number($('kr-wochen').value) || b.laufzeit[0];
    const zins = Math.floor(betrag * b.zinsProWoche * wochen + 0.5);
    const rows = [['Zinsen', money(zins)], ['Zurück gesamt', money(betrag + zins)], ['Wochenrate', money(Math.ceil((betrag + zins) / wochen))]];
    $('kr-rechnung').replaceChildren(...rows.flatMap(([k, v]) => [el('dt', null, k), el('dd', null, v)]));
}

async function kreditLaden() {
    const res = await post('kredit', { aktion: 'daten' });
    if (!res || !res.ok) {
        kr.daten = null;
        $('kr-hint').textContent = (res && res.meldung) || 'Kredite sind gerade nicht verfügbar.';
        $('kr-form').classList.add('hidden');
        $('kr-liste').replaceChildren();
        return;
    }
    kr.daten = res;
    const b = res.bedingungen;
    $('kr-form').classList.toggle('hidden', !(res.rahmen > 0));
    $('kr-hint').textContent = res.rahmen > 0
        ? `Die Staatsbank leiht dir bis ${money(res.rahmen)}. Zins ${String(b.zinsProWoche * 100).replace('.', ',')} % je Woche Laufzeit, die Rate wird wöchentlich vom Privatkonto eingezogen. Bei Verzug: Mahnung mit Verzugszins, ab Stufe ${b.inkassoAb} Pfändung des Kontos. Über ${money(b.freigabeAb)} prüft die Bank persönlich.`
        : (res.grund || 'Zurzeit kein Kredit möglich.');
    const sel = $('kr-wochen');
    if (!sel.children.length) {
        for (let w = b.laufzeit[0]; w <= b.laufzeit[1]; w++) { const o = el('option', null, `${w} Wochen`); o.value = String(w); sel.append(o); }
        sel.value = String(Math.min(b.laufzeit[1], 6));
    }
    krRechnung();
    const box = $('kr-liste');
    box.replaceChildren();
    if (!res.kredite || !res.kredite.length) box.append(el('div', 'empty', 'Noch keine Kredite.'));
    (res.kredite || []).forEach((k) => {
        const row = el('div', 'tx out');
        const ic = el('div', 'ic');
        ic.setAttribute('aria-hidden', 'true');
        row.append(ic);
        const mid = el('div');
        mid.append(el('div', 'ti', `Kredit #${k.id} · ${money(k.betrag)} · ${KR_STATUS[k.status] || k.status}`));
        const laeuft = k.status === 'aktiv' || k.status === 'inkasso';
        mid.append(el('div', 'me', laeuft ? `Rate ${money(k.rate)} · nächste am ${new Date(k.faellig * 1000).toLocaleDateString('de-DE')}${k.mahnstufe ? ` · Mahnstufe ${k.mahnstufe}` : ''}` : `${k.wochen} Wochen${k.zweck ? ' · ' + k.zweck : ''}`));
        row.append(mid);
        const right = el('div', 'am', laeuft ? `Rest ${money(k.rest)}` : '');
        if (laeuft) {
            const b2 = el('button', 'ghost', 'Komplett tilgen');
            b2.type = 'button';
            b2.addEventListener('click', async () => {
                if (!(await bestaetigen(k.rest, [['Kredit', `#${k.id}`], ['Von', 'Privatkonto']], 'Kredit tilgen', `${money(k.rest)} tilgen`))) return;
                const r = await post('kredit', { aktion: 'tilgen', id: k.id });
                toast((r && r.meldung) || 'Nicht möglich.', r && r.ok ? 'good' : 'bad');
                kreditLaden();
            });
            right.append(b2);
        }
        row.append(right);
        box.append(row);
    });
}

$('kr-betrag').addEventListener('input', (e) => {
    const digits = e.target.value.replace(/\D/g, '').slice(0, 9);
    e.target.value = digits ? Number(digits).toLocaleString('de-DE') : '';
    krRechnung();
});
$('kr-wochen').addEventListener('change', krRechnung);
$('kr-beantragen').addEventListener('click', async () => {
    if (!kr.daten || state.busy) return;
    const betrag = krBetrag(), wochen = Number($('kr-wochen').value);
    if (betrag < kr.daten.bedingungen.minBetrag) return toast(`Mindestens ${money(kr.daten.bedingungen.minBetrag)}.`, 'bad');
    if (betrag > kr.daten.rahmen) return toast(`Höchstens ${money(kr.daten.rahmen)}.`, 'bad');
    const zins = Math.floor(betrag * kr.daten.bedingungen.zinsProWoche * wochen + 0.5);
    if (!(await bestaetigen(betrag, [['Laufzeit', `${wochen} Wochen`], ['Wochenrate', money(Math.ceil((betrag + zins) / wochen))], ['Zurück gesamt', money(betrag + zins)]],
        'Kredit beantragen', 'Verbindlich beantragen'))) return;
    state.busy = true;
    const r = await post('kredit', { aktion: 'beantragen', betrag, wochen, zweck: $('kr-zweck').value.trim() });
    state.busy = false;
    toast((r && r.meldung) || 'Die Bank antwortet gerade nicht.', r && r.ok ? 'good' : 'bad');
    if (r && r.ok) { $('kr-betrag').value = ''; $('kr-zweck').value = ''; }
    kreditLaden();
});

function open(data) {
    state.open = true;
    state.atm = !!data.atm;
    state.accounts = Array.isArray(data.accounts) ? data.accounts : [];
    state.selected = state.accounts[0] ? state.accounts[0].id : null;
    state.shown = 0;
    // Eingaben vom letzten Besuch nicht stehen lassen (Empfänger nie vorauswählen)
    $('in-recipient').value = '';
    $('in-comment').value = '';

    const app = $('app');
    app.classList.remove('hidden');
    app.classList.toggle('atm', state.atm);
    $('brand-eyebrow').textContent = 'Fleeca Bank';
    $('brand-title').textContent = state.atm ? 'Geldautomat' : 'Bankschalter';
    $('tab-transfer').classList.toggle('hidden', state.atm);
    $('tab-kredit').classList.toggle('hidden', state.atm);
    $('btn-manage').classList.toggle('hidden', state.atm);
    $('panel').classList.remove('out');

    const show = () => {
        $('card-reader').classList.add('hidden');
        $('panel').classList.remove('hidden');
        renderAccounts();
        renderAccount();
        setTab('deposit');
    };
    if (state.atm) {
        $('panel').classList.add('hidden');
        $('card-reader').classList.remove('hidden');
        setTimeout(() => { if (state.open) show(); }, 1500);
    } else {
        show();
    }
}

function close(notify) {
    if (!state.open) return;
    state.open = false;
    bestaetigungZu(false);
    $('panel').classList.add('out');
    setTimeout(() => {
        if (!state.open) $('app').classList.add('hidden');
    }, 250);
    if (notify) post('close');
}

window.addEventListener('message', (e) => {
    const d = e.data || {};
    if (d.action === 'open') open(d);
    else if (d.action === 'close') close(false);
    else if (d.action === 'notify' && d.text) toast(d.text, 'bad');
});

document.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape' || !state.open) return;
    if (!$('confirm').classList.contains('hidden')) return bestaetigungZu(false);
    close(true);
});

$('form').addEventListener('submit', submit);
$('confirm-yes').addEventListener('click', () => bestaetigungZu(true));
$('confirm-no').addEventListener('click', () => bestaetigungZu(false));
$('btn-close').addEventListener('click', () => close(true));
$('btn-manage').addEventListener('click', () => { state.open = false; $('app').classList.add('hidden'); post('manage'); });
$('in-search').addEventListener('input', renderHistory);
$('in-amount').addEventListener('input', (e) => {
    const digits = e.target.value.replace(/\D/g, '').slice(0, 9);
    e.target.value = digits ? Number(digits).toLocaleString('de-DE') : '';
});
document.querySelectorAll('.tab').forEach((b) => b.addEventListener('click', () => setTab(b.dataset.tab)));
document.querySelectorAll('#chips button').forEach((b) => b.addEventListener('click', () => {
    const v = b.dataset.v === 'all' ? Math.floor(maxFor(state.tab)) : Number(b.dataset.v);
    $('in-amount').value = v > 0 ? v.toLocaleString('de-DE') : '';
}));
window.addEventListener('resize', moveInk);
