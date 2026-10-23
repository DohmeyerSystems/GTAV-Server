'use strict';

// Sicherheit: Daten von Spielern (Namen, Gründe, Berichte) nur per textContent einsetzen, nie per innerHTML.

const RESOURCE = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_mdt';
const $ = (id) => document.getElementById(id);
const asArray = (v) => (Array.isArray(v) ? v : Object.values(v || {}));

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
    for (const c of children) if (c) parent.appendChild(c);
    return parent;
}

function button(label, cls, onClick) {
    const b = el('button', 'btn ' + (cls || ''), label);
    b.addEventListener('click', onClick);
    return b;
}

function tag(text, color) { return el('span', 'tag ' + (color || ''), text); }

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

let toastTimer = null;
function toast(text, ok = true) {
    const t = $('toast');
    t.textContent = text;
    t.className = 'toast ' + (ok ? 'ok' : 'err');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => t.classList.add('hidden'), 3500);
}

function money(v) { return '$' + Number(v || 0).toLocaleString('de-DE'); }

function details(rows) {
    const dl = el('dl', 'details');
    for (const [k, v] of rows) append(dl, el('dt', null, k), el('dd', null, v ?? '–'));
    return dl;
}

function card(title, ...children) {
    const c = el('div', 'card');
    if (title) c.appendChild(el('h2', null, title));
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

function openModal(title, body) {
    $('modal-title').textContent = title;
    $('modal-body').replaceChildren(body);
    $('modal').classList.remove('hidden');
}

function closeModal() { $('modal').classList.add('hidden'); }

function setContent(...nodes) {
    $('content').replaceChildren(...nodes.filter(Boolean));
    $('content').scrollTop = 0;
}

// ---------------------------------------------------------------------------
// Leitstelle (Dashboard)
// ---------------------------------------------------------------------------

async function loadDashboard(silent) {
    const [data] = await req('getDashboard');
    if (!data) return;
    dash = normalizeDash(data);
    $('me-label').textContent = `${dash.me.name} · ${dash.me.grade}`;
    $('mdt-title').textContent = dash.title;
    if (currentTab === 'dashboard') renderDashboard(silent);
}

function normalizeDash(d) {
    d.officers = asArray(d.officers);
    d.dispatches = asArray(d.dispatches);
    d.warrants = asArray(d.warrants);
    d.penalCode = asArray(d.penalCode);
    d.statusList = Object.entries(d.statuses || {}).map(([k, v]) => ({ n: Number(k), label: v })).sort((a, b) => a.n - b.n);
    return d;
}

function renderDashboard() {
    const me = dash.officers.find((o) => o.source === dash.me.source);

    // Eigene Einheit
    const statusBtns = el('div', 'status-btns');
    for (const s of dash.statusList) {
        const b = el('button', 'status-btn status-' + s.n + (me && me.status === s.n ? ' active' : ''), s.n);
        b.title = s.label;
        b.addEventListener('click', async () => {
            const [ok] = await req('setStatus', s.n);
            if (ok) { toast(`Status ${s.n}: ${s.label}`); loadDashboard(); }
        });
        statusBtns.appendChild(b);
    }
    const callsign = input('text', 'z. B. 1-ADAM-12', dash.me.callsign);
    callsign.maxLength = 10;
    const unit = card('Meine Einheit',
        details([['Name', dash.me.name], ['Dienstgrad', `${dash.me.job} · ${dash.me.grade}`], ['Status', me ? `${me.status} – ${me.statusLabel}` : '–']]),
        el('div', 'subtitle'),
        append(el('div', 'row'), callsign, button('Rufname speichern', 'small', async () => {
            const [ok] = await req('setCallsign', callsign.value);
            toast(ok ? 'Rufname gespeichert.' : 'Ungültiger Rufname.', ok);
            if (ok) loadDashboard();
        })),
        el('div', 'subtitle'),
        statusBtns,
    );

    // Beamte im Dienst
    const table = el('table');
    append(table, append(el('tr'), el('th', null, 'Rufname'), el('th', null, 'Name'), el('th', null, 'Rang'), el('th', null, 'Status'), el('th', null, 'Funk')));
    for (const o of dash.officers) {
        const st = el('td', 'status-' + o.status, `${o.status} ${o.statusLabel}`);
        append(table, append(el('tr'), el('td', null, o.callsign || '–'), el('td', null, o.name), el('td', null, `${o.job} · ${o.grade}`), st, el('td', null, o.radio ? `${o.radio} MHz` : '–')));
    }
    const officers = card(`Im Dienst (${dash.officers.length})`, dash.officers.length ? table : emptyText('Niemand im Dienst.'));

    // Notrufe
    const calls = el('div', 'list');
    for (const d of dash.dispatches) {
        const item = el('div', 'item');
        const main = el('div', 'main');
        const title = append(el('div', 'title', `#${d.id} · ${d.time} · ${d.title}`),
            d.type === 'panik' ? tag('PANIK', 'red') : null,
            d.assigned ? tag('übernommen: ' + d.assigned, 'yellow') : tag('offen', 'blue'));
        append(main, title,
            el('div', 'meta', [d.caller, d.phone ? '☎ ' + d.phone : null, d.street ? '📍 ' + d.street : null].filter(Boolean).join(' · ')),
            el('div', 'body', d.text));
        append(item, main,
            button('Wegpunkt', 'small', () => post('waypoint', d.coords)),
            button('Übernehmen', 'small primary', async () => {
                const [ok] = await req('assignDispatch', d.id);
                if (ok) { post('waypoint', d.coords); toast('Einsatz übernommen (Status 3).'); loadDashboard(); }
            }));
        calls.appendChild(item);
    }
    const dispatchCard = card('Notrufe & Meldungen', dash.dispatches.length ? calls : emptyText('Keine Notrufe.'));

    // Aktive Fahndungen
    const wl = el('div', 'list');
    for (const w of dash.warrants) {
        const item = el('div', 'item clickable');
        append(item, append(el('div', 'main'),
            append(el('div', 'title', w.ziel_label), tag(w.typ === 'person' ? 'Person' : 'Fahrzeug', 'red')),
            el('div', 'meta', `#${w.id} · ${w.datum}`), el('div', 'body', w.grund)));
        item.addEventListener('click', () => (w.typ === 'person' ? openPerson(w.ziel) : openVehicleSearch(w.ziel)));
        wl.appendChild(item);
    }
    const warrantsCard = card('Aktive Fahndungen', dash.warrants.length ? wl : emptyText('Keine aktiven Fahndungen.'));

    setContent(
        el('h1', null, 'Leitstelle'),
        el('p', 'subtitle', 'Aktualisiert sich automatisch alle 10 Sekunden.'),
        append(el('div', 'grid-2'), append(el('div', 'stack'), unit, warrantsCard), append(el('div', 'stack'), officers, dispatchCard)),
    );
}

// ---------------------------------------------------------------------------
// Personen
// ---------------------------------------------------------------------------

function renderPersonSearch(initial) {
    const q = input('text', 'Name, Bürger-ID oder Telefonnummer', initial || '');
    const results = el('div', 'list');
    const search = async () => {
        const [list] = await req('searchPersons', q.value);
        results.replaceChildren();
        const arr = asArray(list);
        if (!arr.length) return results.appendChild(emptyText('Keine Treffer.'));
        for (const p of arr) {
            const item = el('div', 'item clickable');
            append(item, append(el('div', 'main'),
                append(el('div', 'title', p.name), p.warrant ? tag('FAHNDUNG', 'red') : null),
                el('div', 'meta', `${p.citizenid} · geb. ${p.birthdate || '–'}`)));
            item.addEventListener('click', () => openPerson(p.citizenid));
            results.appendChild(item);
        }
    };
    q.addEventListener('keydown', (e) => { if (e.key === 'Enter') search(); });
    setContent(el('h1', null, 'Personen'), el('p', 'subtitle', 'Suche in allen Einwohnern von Los Santos.'),
        append(el('div', 'row'), q, button('Suchen', 'primary', search)), el('div', 'subtitle'), results);
    q.focus();
    if (initial) search();
}

async function openPerson(citizenid) {
    switchTab('personen', true);
    const [p] = await req('getPerson', citizenid);
    if (!p) return toast('Person nicht gefunden.', false);
    const lic = p.licences || {};

    const header = append(el('div', 'row between'),
        append(el('div'), el('h1', null, p.name), el('p', 'subtitle', `${p.citizenid} · ${p.online ? 'in der Stadt' : 'nicht in der Stadt'}`)),
        append(el('div', 'row'),
            button('Strafe verhängen', 'danger', () => chargeModal(p)),
            button('Fahndung', '', () => warrantModal('person', p.citizenid, p.name)),
            button('Bericht', '', () => reportModal([p.citizenid])),
            button('← Suche', '', () => renderPersonSearch())));

    const banner = p.warrant ? el('div', 'banner red', `⚠ FAHNDUNG #${p.warrant.id}: ${p.warrant.grund} (${p.warrant.autor}, ${p.warrant.datum})`) : null;

    const licChips = append(el('div', 'row'),
        tag((lic.driver ? '✓' : '✕') + ' Führerschein' + (lic.driver && p.klassen ? ` (${p.klassen})` : ''), lic.driver ? 'green' : ''),
        tag((lic.weapon ? '✓' : '✕') + ' Waffenschein', lic.weapon ? 'green' : ''));

    const vehicles = el('div', 'list');
    for (const v of asArray(p.vehicles)) {
        const item = el('div', 'item clickable');
        append(item, append(el('div', 'main'), append(el('div', 'title', v.plate), v.impounded ? tag('Abschlepphof', 'yellow') : null), el('div', 'meta', v.label)));
        item.addEventListener('click', () => openVehicleSearch(v.plate));
        vehicles.appendChild(item);
    }

    const bills = el('div', 'list');
    for (const b of asArray(p.bills)) {
        append(bills, append(el('div', 'item'), append(el('div', 'main'),
            append(el('div', 'title', money(b.betrag)), tag(b.typ === 'bussgeld' ? 'Bußgeld' : 'Rechnung', b.typ === 'bussgeld' ? 'red' : '')),
            el('div', 'meta', b.job), el('div', 'body', b.grund))));
    }

    const records = el('div', 'list');
    for (const r of asArray(p.records)) {
        let charges = [];
        try { charges = asArray(JSON.parse(r.delikte)); } catch (e) { charges = []; }
        append(records, append(el('div', 'item'), append(el('div', 'main'),
            append(el('div', 'title', charges.map((c) => c.label).join(', ') || 'Eintrag'),
                r.bussgeld ? tag(money(r.bussgeld), 'yellow') : null,
                r.haft ? tag(`${r.haft} Min. Haft (${r.haft_status})`, r.haft_status === 'ausstehend' ? 'red' : '') : null),
            el('div', 'meta', `#${r.id} · ${r.datum} · ${r.beamter}`),
            r.notiz ? el('div', 'body', r.notiz) : null)));
    }

    const notes = el('div', 'list');
    for (const n of asArray(p.notes)) {
        append(notes, append(el('div', 'item'), append(el('div', 'main'), el('div', 'meta', `${n.autor} · ${n.datum}`), el('div', 'body', n.text)),
            button('✕', 'small', async () => {
                const [ok] = await req('deleteNote', n.id);
                toast(ok ? 'Notiz gelöscht.' : 'Keine Berechtigung.', ok);
                if (ok) openPerson(p.citizenid);
            })));
    }
    const noteInput = input('textarea', 'Neue Notiz …');
    noteInput.rows = 2;
    const noteAdd = button('Notiz speichern', 'small primary', async () => {
        const [ok] = await req('addNote', p.citizenid, noteInput.value);
        toast(ok ? 'Notiz gespeichert.' : 'Notiz zu kurz.', ok);
        if (ok) openPerson(p.citizenid);
    });

    setContent(header, banner,
        append(el('div', 'grid-3'),
            card('Stammdaten', details([['Geburtsdatum', p.birthdate], ['Geschlecht', p.gender], ['Nationalität', p.nationality], ['Telefon', p.phone], ['Beruf', p.job]])),
            card('Lizenzen', licChips),
            card(`Fahrzeuge (${asArray(p.vehicles).length})`, asArray(p.vehicles).length ? vehicles : emptyText('Keine Fahrzeuge.'))),
        el('div', 'subtitle'),
        append(el('div', 'grid-2'),
            card(`Strafregister (${asArray(p.records).length})`, asArray(p.records).length ? records : emptyText('Keine Einträge.')),
            append(el('div', 'stack'),
                card(`Offene Rechnungen/Bußgelder (${asArray(p.bills).length})`, asArray(p.bills).length ? bills : emptyText('Nichts offen.')),
                card('Notizen', noteInput, el('div', 'subtitle'), noteAdd, el('div', 'subtitle'), asArray(p.notes).length ? notes : emptyText('Keine Notizen.')))));
}

// ---------------------------------------------------------------------------
// Strafen verhängen
// ---------------------------------------------------------------------------

function chargeModal(person) {
    const selected = new Set();
    const sum = el('div', 'sum');
    const list = el('div', 'charges');
    const maxJail = dash.maxJail || 120;

    const update = () => {
        let fine = 0; let jail = 0;
        for (const c of dash.penalCode) if (selected.has(c.id)) { fine += c.fine; jail += c.jail; }
        sum.textContent = `Summe: ${money(fine)} Bußgeld · ${Math.min(jail, maxJail)} Min. Haft${jail > maxJail ? ' (gedeckelt)' : ''}`;
    };

    let lastCat = null;
    for (const c of dash.penalCode) {
        if (c.category !== lastCat) { list.appendChild(el('div', 'charge-cat', c.category)); lastCat = c.category; }
        const row = el('label', 'charge');
        const cb = el('input');
        cb.type = 'checkbox';
        cb.addEventListener('change', () => { if (cb.checked) selected.add(c.id); else selected.delete(c.id); update(); });
        append(row, cb, el('span', 'lbl', `${c.id} · ${c.label}`), el('span', 'val', `${money(c.fine)}${c.jail ? ` · ${c.jail} Min.` : ''}`));
        list.appendChild(row);
    }

    const note = input('textarea', 'Sachverhalt / Notiz (optional)');
    note.rows = 3;
    const reportId = input('number', 'Bericht-Nr. (optional)');
    const jailNow = el('input');
    jailNow.type = 'checkbox';
    jailNow.checked = true;

    const submit = button('Strafe verhängen', 'danger', async () => {
        if (!selected.size) return toast('Bitte mindestens ein Delikt auswählen.', false);
        submit.disabled = true;
        const [ok, result] = await req('applyCharges', {
            citizenid: person.citizenid, charges: [...selected], note: note.value,
            reportId: reportId.value ? Number(reportId.value) : null, jailNow: jailNow.checked,
        });
        submit.disabled = false;
        if (!ok) return toast(typeof result === 'string' ? result : 'Fehlgeschlagen.', false);
        closeModal();
        const haft = result.jail ? ` · Haft: ${result.jail} Min. (${result.jailStatus})` : '';
        toast(`Eintrag #${result.recordId}: ${money(result.fine)} Bußgeld${haft}`);
        openPerson(person.citizenid);
    });

    update();
    openModal(`Strafe verhängen – ${person.name}`, append(el('div'),
        list, sum,
        append(el('label', 'check'), jailNow, el('span', null, `Haft sofort vollstrecken (Person muss in der Nähe sein, sonst „ausstehend“)`)),
        el('div', 'subtitle'),
        field('Sachverhalt', note), field('Zugehöriger Bericht', reportId),
        append(el('div', 'row'), el('span', 'spacer'), button('Abbrechen', '', closeModal), submit)));
}

// ---------------------------------------------------------------------------
// Fahrzeuge
// ---------------------------------------------------------------------------

function renderVehicleSearch(initial) {
    const q = input('text', 'Kennzeichen', initial || '');
    q.maxLength = 8;
    const result = el('div');
    const search = async () => {
        const [v] = await req('searchVehicle', q.value);
        result.replaceChildren();
        if (!v) return result.appendChild(emptyText('Ungültiges Kennzeichen.'));
        const banner = v.warrant ? el('div', 'banner red', `⚠ FAHNDUNG #${v.warrant.id}: ${v.warrant.grund}`) : null;
        const pap = v.owner && v.owner.papiere;
        const ownerRows = v.owner ? [['Fahrzeug', v.owner.vehicle], ['Halter', v.owner.name], ['Bürger-ID', v.owner.citizenid]] : [['Halter', 'Nicht im Register (NPC/gestohlen?)']];
        if (pap) {
            ownerRows.push(['Zulassung', pap.zugelassen ? 'zugelassen' : (pap.kurzzeit ? `Kurzzeitkennzeichen bis ${pap.kurzzeit}` : '⚠ NICHT ZUGELASSEN')]);
            ownerRows.push(['Versicherung', pap.versicherung || '⚠ KEINE']);
            ownerRows.push(['HU', pap.huGueltig ? `gültig bis ${pap.hu}` : `⚠ abgelaufen (${pap.hu})`]);
        }
        const history = el('div', 'list');
        for (const h of asArray(v.history)) append(history, append(el('div', 'item'), append(el('div', 'main'), el('div', 'title', `${h.von} → ${h.an}`), el('div', 'meta', h.datum))));
        append(result, banner,
            append(el('div', 'grid-2'),
                card(`Kennzeichen ${v.plate}`, details(ownerRows), el('div', 'subtitle'),
                    append(el('div', 'row'),
                        v.owner ? button('Akte des Halters', 'primary', () => openPerson(v.owner.citizenid)) : null,
                        button('Fahndung ausschreiben', 'danger', () => warrantModal('fahrzeug', v.plate, v.plate)))),
                card('Halterwechsel', asArray(v.history).length ? history : emptyText('Keine Halterwechsel.'))));
    };
    q.addEventListener('keydown', (e) => { if (e.key === 'Enter') search(); });
    setContent(el('h1', null, 'Fahrzeuge'), el('p', 'subtitle', 'Halterabfrage über die Zulassungsstelle.'),
        append(el('div', 'row'), q, button('Abfragen', 'primary', search)), el('div', 'subtitle'), result);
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

function warrantModal(typ, ziel, label) {
    const reason = input('textarea', 'Grund, Beschreibung, Gefährlichkeit …');
    reason.rows = 4;
    openModal(`Fahndung: ${label}`, append(el('div'),
        el('p', 'subtitle', typ === 'person' ? 'Personenfahndung / Haftbefehl' : 'Fahrzeugfahndung'),
        field('Grund', reason),
        append(el('div', 'row'), el('span', 'spacer'), button('Abbrechen', '', closeModal), button('Ausschreiben', 'danger', async () => {
            const [ok, err] = await req('createWarrant', typ, ziel, reason.value);
            if (!ok) return toast(err || 'Fehlgeschlagen.', false);
            closeModal();
            toast('Fahndung ausgeschrieben – alle Streifen wurden informiert.');
            if (currentTab === 'fahndungen') renderWarrants(true);
        }))));
}

async function renderWarrants(onlyActive = true) {
    const [list] = await req('getWarrants', onlyActive);
    const arr = asArray(list);
    const items = el('div', 'list');
    for (const w of arr) {
        const item = el('div', 'item');
        append(item, append(el('div', 'main'),
            append(el('div', 'title', w.ziel_label), tag(w.typ === 'person' ? 'Person' : 'Fahrzeug', 'blue'), w.aktiv ? tag('aktiv', 'red') : tag('erledigt', 'green')),
            el('div', 'meta', `#${w.id} · ${w.datum} · ${w.autor}${w.erledigt_von ? ' · erledigt von ' + w.erledigt_von : ''}`),
            el('div', 'body', w.grund)),
            button('Öffnen', 'small', () => (w.typ === 'person' ? openPerson(w.ziel) : openVehicleSearch(w.ziel))),
            w.aktiv ? button('Erledigt', 'small primary', async () => {
                const [ok] = await req('closeWarrant', w.id);
                toast(ok ? 'Fahndung erledigt.' : 'Keine Berechtigung.', ok);
                renderWarrants(onlyActive);
            }) : null);
        items.appendChild(item);
    }

    const typ = el('select');
    append(typ, Object.assign(el('option', null, 'Fahrzeug (Kennzeichen)'), { value: 'fahrzeug' }), Object.assign(el('option', null, 'Person (Bürger-ID)'), { value: 'person' }));
    const ziel = input('text', 'Kennzeichen oder Bürger-ID');
    const newCard = card('Neue Fahndung', append(el('div', 'row'), typ, ziel,
        button('Weiter', 'danger', () => { if (ziel.value.trim()) warrantModal(typ.value, ziel.value.trim().toUpperCase(), ziel.value.trim().toUpperCase()); })));

    setContent(
        append(el('div', 'row between'), el('h1', null, 'Fahndungen'),
            append(el('div', 'row'), button('Nur aktive', onlyActive ? 'primary' : '', () => renderWarrants(true)), button('Alle', onlyActive ? '' : 'primary', () => renderWarrants(false)))),
        el('p', 'subtitle', 'Personen- und Fahrzeugfahndungen. Neue Fahndungen gehen sofort an alle Streifen.'),
        newCard, el('div', 'subtitle'),
        arr.length ? items : emptyText('Keine Fahndungen.'));
}

// ---------------------------------------------------------------------------
// Berichte
// ---------------------------------------------------------------------------

function reportModal(involved = []) {
    const title = input('text', 'z. B. Verkehrskontrolle Vespucci Blvd.');
    const content = input('textarea', 'Sachverhalt, Beteiligte, Maßnahmen, Beweise …');
    content.rows = 10;
    const people = input('text', 'Bürger-IDs, mit Komma getrennt', involved.join(', '));
    openModal('Neuer Einsatzbericht', append(el('div'),
        field('Titel', title), field('Bericht', content), field('Beteiligte (Bürger-IDs)', people),
        append(el('div', 'row'), el('span', 'spacer'), button('Abbrechen', '', closeModal), button('Speichern', 'primary', async () => {
            const ids = people.value.split(',').map((s) => s.trim().toUpperCase()).filter(Boolean);
            const [ok, result] = await req('createReport', { titel: title.value, inhalt: content.value, beteiligte: ids });
            if (!ok) return toast(typeof result === 'string' ? result : 'Fehlgeschlagen.', false);
            closeModal();
            toast(`Bericht #${result} gespeichert.`);
            if (currentTab === 'berichte') renderReports();
        }))));
}

async function viewReport(id) {
    const [r] = await req('getReport', id);
    if (!r) return;
    let involved = [];
    try { involved = asArray(JSON.parse(r.beteiligte)); } catch (e) { involved = []; }
    const people = el('div', 'row');
    for (const p of involved) people.appendChild(button(p.name, 'small', () => { closeModal(); openPerson(p.citizenid); }));
    const body = el('div', 'body', r.inhalt);
    body.style.cssText = 'white-space: pre-line; font-size: 14px; line-height: 1.5';
    openModal(`Bericht #${r.id}: ${r.titel}`, append(el('div'),
        el('p', 'subtitle', `${r.autor} · ${r.datum}`), people, el('div', 'subtitle'), body));
}

async function renderReports(query = '') {
    const [list] = await req('getReports', query);
    const arr = asArray(list);
    const q = input('text', 'Suche nach Titel, Name oder Nummer', query);
    q.addEventListener('keydown', (e) => { if (e.key === 'Enter') renderReports(q.value); });
    const items = el('div', 'list');
    for (const r of arr) {
        let involved = [];
        try { involved = asArray(JSON.parse(r.beteiligte)); } catch (e) { involved = []; }
        const item = el('div', 'item clickable');
        append(item, append(el('div', 'main'), el('div', 'title', `#${r.id} · ${r.titel}`),
            el('div', 'meta', `${r.autor} · ${r.datum}${involved.length ? ' · ' + involved.map((p) => p.name).join(', ') : ''}`)));
        item.addEventListener('click', () => viewReport(r.id));
        items.appendChild(item);
    }
    setContent(
        append(el('div', 'row between'), el('h1', null, 'Einsatzberichte'), button('+ Neuer Bericht', 'primary', () => reportModal())),
        el('p', 'subtitle', 'Die letzten 50 Berichte.'),
        append(el('div', 'row'), q, button('Suchen', '', () => renderReports(q.value))), el('div', 'subtitle'),
        arr.length ? items : emptyText('Keine Berichte gefunden.'));
}

// ---------------------------------------------------------------------------
// Strafkatalog
// ---------------------------------------------------------------------------

function renderPenalCode() {
    const table = el('table');
    append(table, append(el('tr'), el('th', null, 'Nr.'), el('th', null, 'Kategorie'), el('th', null, 'Delikt'), el('th', null, 'Bußgeld'), el('th', null, 'Haft')));
    for (const c of dash.penalCode) {
        append(table, append(el('tr'), el('td', null, c.id), el('td', null, c.category), el('td', null, c.label), el('td', null, money(c.fine)), el('td', null, c.jail ? `${c.jail} Min.` : '–')));
    }
    setContent(el('h1', null, 'Strafkatalog'), el('p', 'subtitle', 'Strafen verhängst du in der Akte einer Person („Strafe verhängen“).'), card(null, table));
}

// ---------------------------------------------------------------------------
// Navigation
// ---------------------------------------------------------------------------

function switchTab(name, keepContent) {
    currentTab = name;
    document.querySelectorAll('.nav-item').forEach((b) => b.classList.toggle('active', b.dataset.tab === name));
    if (keepContent) return;
    if (name === 'dashboard') renderDashboard();
    else if (name === 'personen') renderPersonSearch();
    else if (name === 'fahrzeuge') renderVehicleSearch();
    else if (name === 'fahndungen') renderWarrants(true);
    else if (name === 'berichte') renderReports();
    else if (name === 'strafkatalog') renderPenalCode();
}

document.querySelectorAll('.nav-item').forEach((b) => b.addEventListener('click', () => switchTab(b.dataset.tab)));
$('btn-close').addEventListener('click', () => post('close'));
$('btn-dienst').addEventListener('click', () => post('dienstEnde'));
$('modal-close').addEventListener('click', closeModal);

document.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape' || $('mdt').classList.contains('hidden')) return;
    if (!$('modal').classList.contains('hidden')) return closeModal();
    post('close');
});

function fit() {
    const scale = Math.min(1, window.innerWidth / 1320, window.innerHeight / 800);
    document.documentElement.style.setProperty('--scale', scale);
}
window.addEventListener('resize', fit);

setInterval(() => {
    $('clock').textContent = new Date().toLocaleTimeString('de-DE', { hour: '2-digit', minute: '2-digit' });
}, 10000);

window.addEventListener('message', (event) => {
    const msg = event.data;
    if (!msg || !msg.action) return;
    if (msg.action === 'open') {
        dash = normalizeDash(msg.data);
        $('me-label').textContent = `${dash.me.name} · ${dash.me.grade}`;
        $('mdt-title').textContent = dash.title;
        $('clock').textContent = new Date().toLocaleTimeString('de-DE', { hour: '2-digit', minute: '2-digit' });
        fit();
        $('mdt').classList.remove('hidden');
        switchTab('dashboard');
        clearInterval(refreshTimer);
        refreshTimer = setInterval(() => {
            const typing = ['INPUT', 'TEXTAREA', 'SELECT'].includes(document.activeElement && document.activeElement.tagName);
            if (currentTab === 'dashboard' && $('modal').classList.contains('hidden') && !typing) loadDashboard(true);
        }, 10000);
    } else if (msg.action === 'close') {
        closeModal();
        clearInterval(refreshTimer);
        $('mdt').classList.add('hidden');
    }
});
