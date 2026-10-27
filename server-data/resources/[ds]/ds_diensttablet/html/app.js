// Dienst-Tablet: Module je Job (Rettungsdienst, Taxi, Autohaus, Immobilien) + Rechnungen und Team
'use strict';

const $ = (s, r = document) => r.querySelector(s);
const esc = (t) => String(t ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_diensttablet';
const post = (name, data = {}) => fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data) })
    .then((r) => r.json()).catch(() => null);
const call = async (name, ...args) => (await post('call', { name, args })) || [false];
const liste = (x) => (Array.isArray(x) ? x : []);
const geld = (v) => `$ ${Math.floor(Number(v) || 0).toLocaleString('de-DE')}`;
const datum = (z) => new Date(Number(z) * 1000).toLocaleString('de-DE', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' });

const ICON = {
    start: '<rect x="3" y="3" width="7" height="7" rx="2"/><rect x="14" y="3" width="7" height="7" rx="2"/><rect x="3" y="14" width="7" height="7" rx="2"/><rect x="14" y="14" width="7" height="7" rx="2"/>',
    einsaetze: '<path d="M12 3l9 16H3z"/><path d="M12 10v4M12 17v.5"/>',
    patienten: '<rect x="5" y="3" width="14" height="18" rx="2"/><path d="M12 8v6M9 11h6"/>',
    untersuchung: '<path d="M3 12h4l3-8 4 16 3-8h4"/>',
    fahrten: '<circle cx="12" cy="10" r="3"/><path d="M12 21s-7-6-7-11a7 7 0 0 1 14 0c0 5-7 11-7 11z"/>',
    taxameter: '<circle cx="12" cy="13" r="8"/><path d="M12 13l4-3M9 2h6"/>',
    fahrtenbuch: '<path d="M5 4h11l3 3v13H5z"/><path d="M9 10h6M9 14h6M9 18h3"/>',
    katalog: '<path d="M5 11l1.5-4.5A2 2 0 0 1 8.4 5h7.2a2 2 0 0 1 1.9 1.5L19 11v6H5z"/><circle cx="8" cy="15" r="1"/><circle cx="16" cy="15" r="1"/>',
    verkaeufe: '<path d="M4 19V9M10 19V5M16 19v-7M22 19H2"/>',
    objekte: '<path d="M3 11l9-7 9 7v9H3z"/><path d="M9 20v-6h6v6"/>',
    rechnungen: '<path d="M6 3h12v18l-3-2-3 2-3-2-3 2z"/><path d="M9 8h6M9 12h6M9 16h3"/>',
    team: '<circle cx="9" cy="8" r="3.2"/><path d="M3 20c.6-3.4 3.1-5.5 6-5.5s5.4 2.1 6 5.5"/><circle cx="17" cy="9" r="2.4"/><path d="M15.5 14.6c2.6-.4 4.8 1.4 5.5 4.4"/>',
};
// Abteilungsfarbe und Marken-Icon je Modul (Design System: dept-*)
const MODUL_DEPT = { rettung: 'medical', taxi: 'taxi', autohaus: 'dealer', immobilien: 'realestate' };
const MODUL_LOGO = {
    rettung: '<path d="M9 3h6v6h6v6h-6v6H9v-6H3V9h6z"/>',
    taxi: '<path d="M5 13l1.6-4.6A2 2 0 0 1 8.5 7h7a2 2 0 0 1 1.9 1.4L19 13v5H5z"/><path d="M9 7l.5-3h5l.5 3"/><circle cx="8.5" cy="15.5" r="1"/><circle cx="15.5" cy="15.5" r="1"/>',
    autohaus: ICON_AUTO(),
    immobilien: '<path d="M3 11l9-7 9 7v9H3z"/><path d="M9 20v-6h6v6"/>',
};
function ICON_AUTO() { return '<path d="M5 11l1.5-4.5A2 2 0 0 1 8.4 5h7.2a2 2 0 0 1 1.9 1.5L19 11v6H5z"/><circle cx="8" cy="15" r="1"/><circle cx="16" cy="15" r="1"/>'; }
const ZURUECK = '<svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M15 6l-6 6 6 6"/></svg>';
const MODUL_TABS = {
    rettung: [['einsaetze', 'Einsätze'], ['patienten', 'Patientenakten'], ['untersuchung', 'Untersuchung']],
    taxi: [['fahrten', 'Fahrtanfragen'], ['taxameter', 'Taxameter'], ['fahrtenbuch', 'Fahrtenbuch']],
    autohaus: [['katalog', 'Katalog & Verkauf'], ['verkaeufe', 'Verkaufsbuch']],
    immobilien: [['objekte', 'Objekte']],
};

const S = { d: null, tab: 'start', daten: {}, akte: null, meter: { an: false, betrag: 0, km: 0, warten: 0 } };

function toast(text, art = '') {
    const el = document.createElement('div'); el.className = `toast ${art}`; el.textContent = text;
    el.setAttribute('role', art === 'bad' ? 'alert' : 'status');
    // Fehler bleiben länger stehen und lassen sich wegklicken
    if (art === 'bad') el.addEventListener('click', () => el.remove());
    $('#toasts').appendChild(el); setTimeout(() => el.remove(), art === 'bad' ? 12000 : 3500);
}
function sheet(html) { $('#sheet-card').innerHTML = html; $('#sheet-card').classList.remove('confirm-card'); $('#sheet').classList.remove('hidden'); }
function sheetZu() { $('#sheet').classList.add('hidden'); if (S.bestaetigung) { const r = S.bestaetigung; S.bestaetigung = null; r(false); } }

// Bestätigung für Geld-Aktionen (Rechnung) im Sheet: nennt Betrag und Empfänger
function bestaetigen(titel, text, knopf) {
    return new Promise((resolve) => {
        sheet(`<h2>${esc(titel)}</h2><p class="confirm-text">${esc(text)}</p>
            <div class="sheet-actions"><button class="ghost" data-act="sheetZu">Abbrechen</button><button class="primary small" data-act="bestaetigt">${esc(knopf)}</button></div>`);
        $('#sheet-card').classList.add('confirm-card');
        S.bestaetigung = resolve;
    });
}

// ------------------------------------------------------------------ Gerüst
function tabs() { return [['start', 'Übersicht'], ...(MODUL_TABS[S.d.modul] || []), ['rechnungen', 'Rechnungen'], ['team', 'Team & Brett']]; }

function navRendern() {
    $('#nav').innerHTML = tabs().map(([k, l]) => `<button class="nav ${S.tab === k ? 'active' : ''}" data-tab="${k}"><svg viewBox="0 0 24 24">${ICON[k] || ICON.start}</svg><span>${esc(l)}</span></button>`).join('');
    // Spielerfirma (ds_firmen): Wechsel zum Firmen-Tablet
    if (S.firma) $('#nav').insertAdjacentHTML('beforeend', `<button class="nav" data-firma-tablet="1"><svg viewBox="0 0 24 24"><path d="M4 20V8l8-4 8 4v12"/><path d="M9 20v-5h6v5"/></svg><span>Meine Firma</span></button>`);
    const i = S.d.ich;
    $('#modul').textContent = S.d.modulLabel || 'Dienst-Tablet';
    $('#firm').textContent = S.d.firma;
    document.body.dataset.dept = MODUL_DEPT[S.d.modul] || '';
    $('#logo-icon').innerHTML = MODUL_LOGO[S.d.modul] || ICON.start;
    $('#me-name').textContent = i.name; $('#me-rang').textContent = i.rang + (i.chef ? ' · Leitung' : '');
    $('#me-dienst').textContent = i.dienst ? 'Im Dienst · beenden' : 'Außer Dienst · melden'; $('#me-dienst').className = `chip klickbar ${i.dienst ? 'ok' : 'no'}`;
}

async function zeigen(tab) {
    S.tab = tab;
    navRendern();
    const t = tabs().find((x) => x[0] === tab) || ['start', 'Übersicht'];
    $('#tab-title').textContent = t[1];
    $('#view').innerHTML = '<div class="empty">Lädt …</div>';
    const fn = VIEWS[tab];
    const html = fn ? await fn() : '';
    if (S.tab !== tab) return;
    $('#view').innerHTML = html;
    if (NACHHER[tab]) NACHHER[tab]();
}

// ------------------------------------------------------------------ Ansichten
const VIEWS = {};
const NACHHER = {};

VIEWS.start = async () => {
    const d = S.d;
    const stats = [...liste(d.statistik)];
    if (d.konto !== undefined && d.konto !== null) stats.push({ label: 'Firmenkonto', wert: geld(d.konto) });
    stats.push({ label: 'Kollegen im Dienst', wert: liste(d.kollegen).filter((k) => k.dienst).length });
    const fms = liste(d.fms);
    return `<div class="card dienst-karte ${d.ich.dienst ? 'an' : ''}"><div><b>${d.ich.dienst ? 'Du bist im Dienst' : 'Du bist außer Dienst'}</b>
            <p class="hint">${d.ich.dienst ? 'Einsätze, Status und Rechnungen sind aktiv. Gehalt läuft nur im Dienst.' : 'Melde dich zum Dienst, um Einsätze zu übernehmen und Rechnungen zu stellen.'}</p></div>
            <button class="${d.ich.dienst ? 'ghost' : 'primary'}" data-act="dienst" ${d.ich.dienst ? 'data-confirm="Dienst wirklich beenden?"' : ''}>${d.ich.dienst ? 'Dienst beenden' : 'Zum Dienst melden'}</button></div>
        <div class="stats">${stats.slice(0, 4).map((s) => `<div class="stat"><span>${esc(s.label)}</span><b>${esc(s.wert)}</b></div>`).join('')}</div>
        <div class="card"><div class="sec-head"><b>Status</b><span class="hint">Für Kollegen und Leitstelle sichtbar</span></div>
            <div class="fms">${fms.map((f, i) => `<button class="${d.ich.status === i + 1 ? 'on' : ''}" data-act="status" data-arg="${i + 1}" ${d.ich.dienst ? '' : 'disabled'}><b>${i + 1}</b><span>${esc(f)}</span></button>`).join('')}</div>
            ${d.ich.dienst ? '' : '<p class="hint">Status, Einsätze und Rechnungen gibt es nur im Dienst.</p>'}</div>
        <div class="card"><div class="sec-head"><b>Schwarzes Brett</b><button class="ghost" data-tab="team">Alle anzeigen</button></div>
            <div class="list">${liste(d.brett).slice(0, 3).map((b) => `<div class="eintrag"><div class="kopf"><b>${esc(b.autor_name)}</b><span>${datum(b.zeit)}</span></div><p>${esc(b.text)}</p></div>`).join('') || '<div class="empty">Keine Aushänge.</div>'}</div></div>`;
};

// ---------- Rettungsdienst
VIEWS.einsaetze = async () => {
    const [ok, l] = await call('einsaetze');
    if (!ok) return `<div class="empty">${esc(l || 'Keine Verbindung.')}</div>`;
    return `<div class="list big">${liste(l).map((e) => `<div class="row"><div><div class="t">${esc(e.titel)} <span class="hint">· ${esc(e.zeit)}</span></div>
            <div class="s">${esc(e.strasse)}${e.text ? ` · ${esc(e.text)}` : ''}</div>${e.uebernommen ? `<div class="tags"><span class="tag">Übernommen: ${esc(e.uebernommen)}</span></div>` : ''}</div>
        <div class="acts">${e.uebernommen ? '' : `<button class="ghost" data-act="einsatzUebernehmen" data-arg="${e.id}">Übernehmen</button>`}
            ${e.x ? `<button class="ghost" data-act="navi" data-arg="${e.x}|${e.y}">Navi</button>` : ''}
            ${e.uebernommen ? `<button class="ghost" data-act="einsatzErledigt" data-arg="${e.id}" data-confirm="Wirklich erledigt?">Erledigt</button>` : ''}</div></div>`).join('')
        || '<div class="empty">Keine Einsätze in der letzten Stunde.</div>'}</div>`;
};

VIEWS.patienten = async () => {
    if (S.akte) return akteHtml(S.akte);
    return `<div class="toolbar"><label class="field"><span>Patient suchen</span><input id="pt-suche" placeholder="Name oder Bürger-ID" value="${esc(S.daten.suche || '')}"></label>
            <button class="primary small" data-act="patientSuchen" style="align-self:flex-end">Suchen</button></div>
        <div class="list" id="pt-liste">${(S.daten.treffer || []).map((p) => `<div class="row klick" data-act="akteOeffnen" data-arg="${esc(p.citizenid)}">
            <div><div class="t">${esc(p.name)}</div><div class="s"><span class="mono">${esc(p.citizenid)}</span> · geb. ${esc(p.geburt || '–')}</div></div><span class="status">${p.eintraege} ${p.eintraege === 1 ? 'Eintrag' : 'Einträge'}</span></div>`).join('')
            || '<div class="empty">Name eingeben und suchen.</div>'}</div>`;
};
NACHHER.patienten = () => { const i = $('#pt-suche'); if (i) { i.focus(); i.addEventListener('keydown', (e) => { if (e.key === 'Enter') AKT.patientSuchen(); }); } };

function akteHtml(a) {
    return `<div class="sec-head"><button class="ghost" data-act="akteZu">${ZURUECK} Zurück zur Suche</button><span class="hint mono">${esc(a.citizenid)}</span></div>
        <div class="stats"><div class="stat"><span>Patient</span><b style="font-size:20px">${esc(a.name)}</b></div><div class="stat"><span>Geboren</span><b style="font-size:20px">${esc(a.geburt || '–')}</b></div>
            <div class="stat"><span>Geschlecht</span><b style="font-size:20px">${esc(a.geschlecht)}</b></div><div class="stat"><span>Blutgruppe</span><b style="font-size:20px">${esc(a.blutgruppe || '–')}</b></div></div>
        <div class="card"><b>Neuer Eintrag</b>
            <div class="form-grid"><label class="field"><span>Art</span><select id="ak-art">${liste(S.d.akteArten).map((x) => `<option>${esc(x)}</option>`).join('')}</select></label><span></span></div>
            <label class="field"><span>Text</span><textarea id="ak-text" rows="3" maxlength="2000" placeholder="Befund, Maßnahmen, Medikamente, Übergabe …"></textarea></label>
            <div class="sheet-actions"><button class="primary small" data-act="akteSpeichern" data-arg="${esc(a.citizenid)}" ${S.d.ich.dienst ? '' : 'disabled'}>Eintragen</button></div></div>
        <div class="list">${liste(a.eintraege).map((e) => `<div class="eintrag"><div class="kopf"><b>${esc(e.art)}</b><span>${datum(e.zeit)} · ${esc(e.autor_name)}${e.bearbeitbar && S.d.ich.dienst ? ` · <a class="link" data-act="akteBearbeiten" data-arg="${e.id}">bearbeiten</a>` : ''}</span></div><p>${esc(e.text)}</p>
            ${e.geaendert ? `<div class="geaendert">Geändert ${datum(e.geaendert)} von ${esc(e.geaendert_von)}${e.fassungen ? ` · <a class="link" data-act="akteVerlauf" data-arg="${e.id}">${e.fassungen} frühere Fassung${e.fassungen === 1 ? '' : 'en'}</a>` : ''}</div>` : ''}</div>`).join('')
            || '<div class="empty">Noch keine Einträge.</div>'}</div>`;
}

VIEWS.untersuchung = async () => {
    const u = S.daten.untersuchung;
    if (!u) {
        return `<div class="empty-state"><div class="pulse"></div><h2>Patient untersuchen</h2><p class="hint">Stell dich direkt neben den Patienten. Das Tablet zeigt Vitalwerte und alle Verletzungen nach Körperzone.</p>
            <button class="primary" data-act="untersuchen" ${S.d.ich.dienst ? '' : 'disabled'}>Untersuchen</button></div>`;
    }
    const befunde = liste(u.befunde);
    return `<div class="sec-head"><b style="font-size:20px">${esc(u.name)}</b><span class="toolbar"><button class="ghost" data-act="untersuchen">Erneut untersuchen</button><button class="primary small" data-act="befundAkte">In Akte übernehmen</button></span></div>
        <div class="vital">
            <div class="stat"><span>Bewusstsein</span><b class="wert-s ${u.bewusstlos ? 'schlecht' : 'gut'}">${u.bewusstlos ? 'Bewusstlos' : 'Wach'}</b></div>
            <div class="stat"><span>Puls</span><b>${u.puls}</b></div>
            <div class="stat"><span>Blutvolumen</span><b class="${u.blut < 60 ? 'schlecht' : u.blut < 85 ? 'mittel' : 'gut'}">${u.blut} %</b></div>
            <div class="stat"><span>Allgemeinzustand</span><b>${u.leben} %</b></div></div>
        <div class="card"><b>Befunde (${befunde.length})</b><div class="list">${befunde.map((b) => `<div class="befund ${b.blutet || b.stufe === 'schwer' ? 'schlecht' : b.stufe === 'mittel' ? 'warnung' : 'leicht'}">
            <b>${esc(b.zone)}:</b> ${esc(b.art)} (${esc(b.stufe)})${b.blutet ? ' · <span class="blutet">blutet</span>' : ''}${b.versorgt ? ' · versorgt' : ''}${b.gips ? ` · ${esc(b.gips)}` : ''}</div>`).join('')
            || '<div class="empty">Keine Verletzungen festgestellt.</div>'}</div></div>`;
};

// ---------- Taxi
VIEWS.fahrten = async () => {
    const [ok, d] = await call('fahrten');
    if (!ok) return `<div class="empty">${esc(d || 'Keine Verbindung.')}</div>`;
    S.daten.buch = liste(d.buch);
    return `<p class="hint">Bestellungen aus der Taxi-App im Handy. Wer übernimmt, bekommt einen Wegpunkt; der Kunde sieht deinen Namen und deine Nummer.</p>
        <div class="list big">${liste(d.anfragen).map((a) => `<div class="row"><div><div class="t">${esc(a.name)} <span class="hint">· vor ${a.minuten} Min.</span></div>
            <div class="s">${esc(a.strasse)}${a.text ? ` · ${esc(a.text)}` : ''} · Tel. ${esc(a.nummer)}</div>${a.fahrer ? `<div class="tags"><span class="tag">Fahrer: ${esc(a.fahrer)}</span></div>` : ''}</div>
            <div class="acts">${a.fahrer ? '' : `<button class="ghost" data-act="fahrtAnnehmen" data-arg="${a.id}">Annehmen</button>`}
                <button class="ghost" data-act="navi" data-arg="${a.x}|${a.y}">Navi</button>${a.fahrer ? `<button class="ghost" data-act="fahrtErledigt" data-arg="${a.id}" data-confirm="Wirklich erledigt?">Erledigt</button>` : ''}</div></div>`).join('')
            || '<div class="empty">Keine offenen Fahrtanfragen.</div>'}</div>`;
};

VIEWS.taxameter = async () => {
    const t = S.d.taxameter || {}; const m = S.meter;
    return `<div class="meter-gross"><span class="zustand ${m.an ? 'an' : ''}">${m.an ? 'Fahrt läuft' : 'Bereit'}</span><b id="tm-betrag" data-an="${m.an}">${geld(m.betrag)}</b>
            <span id="tm-info">${m.km.toFixed(1).replace('.', ',')} km · ${Math.floor(m.warten)} Min. Wartezeit</span></div>
        <div class="toolbar" style="justify-content:center">${m.an
            ? '<button class="primary" data-act="taxameterStopp">Fahrt beenden</button><button class="ghost" data-act="taxameterAbbruch">Abbrechen</button>'
            : `<button class="primary" data-act="taxameterStart" ${S.d.ich.dienst ? '' : 'disabled'}>Fahrt starten</button>`}</div>
        <div class="card"><b>Tarif</b><p class="hint">Grundpreis ${geld(t.grund)} · ${geld(t.proKm)} je km · ${geld(t.proMinWarten)} je Minute Wartezeit (unter 10 km/h).
            Das Taxameter läuft auch bei geschlossenem Tablet und wird rechts am Bildschirm angezeigt. Bezahlt wird bar oder per Rechnung an den Fahrgast im Taxi.</p></div>`;
};

VIEWS.fahrtenbuch = async () => {
    if (!S.daten.buch) { const [ok, d] = await call('fahrten'); S.daten.buch = ok ? liste(d.buch) : []; }
    return `<div class="list">${S.daten.buch.map((f) => `<div class="row"><div><div class="t">${geld(f.betrag)} <span class="hint">· ${f.zahlung === 'rechnung' ? 'Rechnung' : 'bar'}</span></div>
        <div class="s">${datum(f.zeit)} · ${String(f.km).replace('.', ',')} km · ${f.minuten} Min.${f.fahrgast_name ? ` · ${esc(f.fahrgast_name)}` : ''}</div></div></div>`).join('')
        || '<div class="empty">Noch keine Fahrten.</div>'}</div>`;
};

// ---------- Autohaus
VIEWS.katalog = async () => {
    if (!S.daten.katalog) {
        const [ok, l] = await call('katalog');
        if (!ok) return `<div class="empty">${esc(l || 'Keine Verbindung.')}</div>`;
        S.daten.katalog = liste(l);
    }
    const kats = [...new Set(S.daten.katalog.map((a) => a.kategorie))].sort();
    return `<div class="toolbar"><label class="field"><span>Suche</span><input id="kt-suche" placeholder="Modell oder Marke"></label>
            <label class="field" style="max-width:240px"><span>Kategorie</span><select id="kt-kat"><option value="">Alle</option>${kats.map((k) => `<option>${esc(k)}</option>`).join('')}</select></label></div>
        <div class="katalog-grid" id="kt-liste"></div>`;
};
function katalogFiltern() {
    const q = ($('#kt-suche').value || '').toLowerCase(); const k = $('#kt-kat').value;
    const l = S.daten.katalog.filter((a) => (!k || a.kategorie === k) && (!q || a.name.toLowerCase().includes(q) || a.model.includes(q))).slice(0, 90);
    $('#kt-liste').innerHTML = l.map((a) => `<div class="auto" data-act="verkaufen" data-arg="${esc(a.model)}"><span class="k">${esc(a.kategorie)}</span><span class="n">${esc(a.name)}</span><span class="p">${geld(a.preis)}</span></div>`).join('')
        || '<div class="empty">Nichts gefunden.</div>';
}
NACHHER.katalog = () => { if (!$('#kt-suche')) return; $('#kt-suche').addEventListener('input', katalogFiltern); $('#kt-kat').addEventListener('change', katalogFiltern); katalogFiltern(); };

VIEWS.verkaeufe = async () => {
    const [ok, l] = await call('verkaeufe');
    if (!ok) return '<div class="empty">Keine Verbindung.</div>';
    return `<div class="list">${liste(l).map((v) => `<div class="row"><div><div class="t">${esc(v.fahrzeug)} <span class="hint">· ${esc(v.kennzeichen || '')}</span></div>
        <div class="s">${datum(v.zeit)} · an ${esc(v.kunde_name)} · Verkäufer ${esc(v.haendler_name)}${v.rabatt ? ` · ${v.rabatt} % Rabatt` : ''}</div></div>
        <div class="acts"><b>${geld(v.preis)}</b><span class="status">Provision ${geld(v.provision)}</span></div></div>`).join('') || '<div class="empty">Noch keine Verkäufe.</div>'}</div>`;
};

// ---------- Immobilien
VIEWS.objekte = async () => {
    const r = await post('immobilien');
    if (!r || !r.ok) return '<div class="empty">Objektliste nur für Makler im Dienst.</div>';
    const l = liste(r.liste);
    const frei = l.filter((o) => o.frei).length;
    return `<div class="stats"><div class="stat"><span>Objekte</span><b>${l.length}</b></div><div class="stat"><span>Frei</span><b>${frei}</b></div>
            <div class="stat"><span>Verkauft</span><b>${l.filter((o) => !o.frei && o.art === 'kauf').length}</b></div><div class="stat"><span>Vermietet</span><b>${l.filter((o) => !o.frei && o.art === 'miete').length}</b></div></div>
        <div class="list">${l.map((o) => `<div class="row"><div><div class="t">#${o.id} ${esc(o.name)}</div>
            <div class="s">${esc(o.adresse || '')}${o.preis ? ` · Kauf ${geld(o.preis)}` : ''}${o.miete ? ` · Miete ${geld(o.miete)}/Woche` : ''}${o.besitzer ? ` · ${esc(o.besitzer)}` : ''}${o.garage ? ' · Garage' : ''}${o.garten ? ' · Grundstück' : ''}</div></div>
            <div class="acts"><span class="status ${o.frei ? 'frei' : 'belegt'}">${o.frei ? 'Frei' : o.art === 'miete' ? 'Vermietet' : 'Verkauft'}</span>${o.tuer ? `<button class="ghost" data-act="navi" data-arg="${o.tuer.x}|${o.tuer.y}">Navi</button>` : ''}</div></div>`).join('')
            || '<div class="empty">Keine Objekte angelegt.</div>'}</div>`;
};

// ---------- Rechnungen
VIEWS.rechnungen = async () => {
    const r = await post('rechnung', {});
    const l = r && r.ok ? liste(r.liste) : [];
    return `<div class="card"><div class="sec-head"><b>Neue Rechnung</b><button class="ghost" data-act="personenLaden">Personen in der Nähe</button></div>
            <div class="form-grid"><label class="field"><span>Empfänger</span><select id="re-an"><option value="">Erst „Personen in der Nähe“ laden</option></select></label>
                <label class="field"><span>Betrag ($)</span><input id="re-betrag" type="number" min="1" step="1"></label></div>
            <div class="vorlagen">${liste(S.d.vorlagen).map((v, i) => `<button class="check" data-act="vorlage" data-arg="${i}">${esc(v.label)} · ${geld(v.betrag)}</button>`).join('')}</div>
            <label class="field"><span>Grund</span><input id="re-grund" maxlength="200" placeholder="Leistung"></label>
            <div class="sheet-actions"><button class="primary small" data-act="rechnungSenden" ${S.d.ich.dienst ? '' : 'disabled'}>Rechnung stellen</button></div></div>
        <div class="card"><b>Offene Rechnungen der Firma (${l.length})</b><div class="list">${l.map((b) => `<div class="row"><div><div class="t">#${b.id} · ${geld(b.betrag)} an ${esc(b.empfaenger_name)}</div>
            <div class="s">${esc(b.datum)} · ${esc(b.grund)} · ${esc(b.aussteller_name)}</div></div>${b.aussteller === r.ich || r.chef ? `<div class="acts"><button class="ghost" data-act="storno" data-arg="${b.id}" data-confirm="Wirklich stornieren?">Stornieren</button></div>` : ''}</div>`).join('')
            || '<div class="empty">Keine offenen Rechnungen.</div>'}</div></div>`;
};

// ---------- Team
VIEWS.team = async () => {
    const d = S.d;
    return `<div class="two"><div class="card"><b>Schwarzes Brett</b>
            <label class="field"><textarea id="br-text" rows="2" maxlength="500" placeholder="Aushang für alle Kollegen (Dienstplan, Hinweise, Übergabe …)"></textarea></label>
            <div class="sheet-actions"><button class="primary small" data-act="brettNeu">Aushängen</button></div>
            <div class="list">${liste(d.brett).map((b) => `<div class="eintrag"><div class="kopf"><b>${esc(b.autor_name)}</b><span>${datum(b.zeit)}${b.eigen ? ` · <a class="link loeschen" data-act="brettLoeschen" data-arg="${b.id}" data-confirm="Wirklich löschen?">löschen</a>` : ''}</span></div><p>${esc(b.text)}</p></div>`).join('') || '<div class="empty">Keine Aushänge.</div>'}</div></div>
        <div class="card"><b>Mitarbeiter online</b><div class="list">${liste(d.kollegen).map((k) => `<div class="row"><div><div class="t">${esc(k.name)}</div><div class="s">${esc(k.rang)}${k.status ? ` · ${esc(k.status)}` : ''}</div></div>
            <span class="status ${k.dienst ? 'geliefert' : ''}">${k.dienst ? 'Im Dienst' : 'Frei'}</span></div>`).join('') || '<div class="empty">Niemand online.</div>'}</div></div></div>`;
};

// ------------------------------------------------------------------ Aktionen
async function neuLaden() { const [ok, d] = await call('start'); if (ok) S.d = d; return ok; }
async function personen(mitfahrer) { return liste(await post('naehe', { mitfahrer: !!mitfahrer })); }

const AKT = {
    async dienst() {
        if (S.d.ich.dienst && S.meter.an) return toast('Erst das Taxameter beenden.');
        const [ok] = await call('dienst');
        if (!ok) return toast('Dienststatus konnte nicht geändert werden.', 'bad');
        await neuLaden(); zeigen(S.tab);
    },
    async status(n) { const [ok] = await call('status', Number(n)); if (ok) { S.d.ich.status = Number(n); zeigen('start'); } },
    navi(arg) { const [x, y] = String(arg).split('|').map(Number); post('wegpunkt', { x, y }); },
    async einsatzUebernehmen(id) { const [ok, z] = await call('einsatz', 'uebernehmen', Number(id)); if (!ok) return toast(z || 'Einsatz konnte nicht übernommen werden.', 'bad'); if (z) post('wegpunkt', z); toast('Einsatz übernommen, Status 3.', 'good'); zeigen('einsaetze'); },
    async einsatzErledigt(id) { await call('einsatz', 'erledigt', Number(id)); zeigen('einsaetze'); },
    async patientSuchen() {
        const q = $('#pt-suche').value.trim(); S.daten.suche = q;
        const [ok, l] = await call('patientSuche', q); S.daten.treffer = ok ? liste(l) : [];
        zeigen('patienten');
    },
    async akteOeffnen(cid) { const [ok, a] = await call('akte', cid); if (!ok) return toast(a || 'Akte nicht gefunden.', 'bad'); S.akte = a; zeigen('patienten'); },
    akteZu() { S.akte = null; zeigen('patienten'); },
    akteBearbeiten(id) {
        const e = liste(S.akte && S.akte.eintraege).find((x) => String(x.id) === String(id)); if (!e) return;
        sheet(`<h2>Eintrag bearbeiten</h2><p class="hint">Die bisherige Fassung bleibt im Verlauf der Akte erhalten.</p>
            <label class="field"><span>Art</span><select id="akb-art">${liste(S.d.akteArten).map((x) => `<option ${x === e.art ? 'selected' : ''}>${esc(x)}</option>`).join('')}</select></label>
            <label class="field"><span>Text</span><textarea id="akb-text" rows="6" maxlength="2000">${esc(e.text)}</textarea></label>
            <div class="sheet-actions"><button class="ghost" data-act="sheetZu">Abbrechen</button><button class="primary small" data-act="akteAenderungSpeichern" data-arg="${e.id}">Speichern</button></div>`);
    },
    async akteAenderungSpeichern(id) {
        const [ok, msg] = await call('akteBearbeiten', Number(id), $('#akb-art').value, $('#akb-text').value);
        if (!ok) return toast(msg || 'Änderung nicht gespeichert.', 'bad');
        sheetZu(); toast('Eintrag geändert.', 'good'); AKT.akteOeffnen(S.akte.citizenid);
    },
    async akteVerlauf(id) {
        const [ok, l] = await call('akteVerlauf', Number(id));
        if (!ok) return toast('Verlauf nicht verfügbar.');
        sheet(`<h2>Frühere Fassungen</h2><div class="list" style="max-height:55vh;overflow:auto">${liste(l).map((v) => `<div class="eintrag"><div class="kopf"><b>${esc(v.art)}</b><span>${datum(v.zeit)} · ${esc(v.von)}</span></div><p>${esc(v.text)}</p></div>`).join('') || '<div class="empty">Keine früheren Fassungen.</div>'}</div>
            <div class="sheet-actions"><button class="ghost" data-act="sheetZu">Schließen</button></div>`);
    },
    async akteSpeichern(cid) {
        const [ok, msg] = await call('akteEintrag', cid, $('#ak-art').value, $('#ak-text').value);
        if (!ok) return toast(msg || 'Eintrag nicht gespeichert.', 'bad');
        toast('Eingetragen.', 'good'); AKT.akteOeffnen(cid);
    },
    async untersuchen() {
        const r = await post('untersuchen');
        const [ok, u] = r || [false];
        if (!ok) return toast(u || 'Kein Patient neben dir.', 'bad');
        S.daten.untersuchung = u; zeigen('untersuchung');
    },
    async befundAkte() {
        const u = S.daten.untersuchung; if (!u) return;
        const text = [`Vitalwerte: ${u.bewusstlos ? 'bewusstlos' : 'wach'}, Puls ${u.puls}, Blutvolumen ${u.blut} %`,
            ...liste(u.befunde).map((b) => `${b.zone}: ${b.art} (${b.stufe})${b.blutet ? ', blutet' : ''}${b.versorgt ? ', versorgt' : ''}`)].join('\n');
        const [ok, msg] = await call('akteEintrag', u.citizenid, 'Diagnose', text);
        toast(ok ? 'Befund in die Patientenakte übernommen.' : msg || 'Befund nicht gespeichert.', ok ? 'good' : 'bad');
    },
    async fahrtAnnehmen(id) { const [ok, z] = await call('fahrtAktion', 'annehmen', Number(id)); if (!ok) return toast(z || 'Fahrt konnte nicht angenommen werden.', 'bad'); if (z) post('wegpunkt', z); zeigen('fahrten'); },
    async fahrtErledigt(id) { await call('fahrtAktion', 'erledigt', Number(id)); zeigen('fahrten'); },
    async taxameterStart() { const r = await post('taxameter', { art: 'start' }); if (!r || !r.ok) return toast((r && r.msg) || 'Taxameter konnte nicht gestartet werden.', 'bad'); },
    async taxameterAbbruch() { await post('taxameter', { art: 'abbrechen' }); },
    async taxameterStopp() {
        const gaeste = await personen(true);
        sheet(`<h2>Fahrt beenden · ${geld(S.meter.betrag)}</h2><p class="hint">${S.meter.km.toFixed(1).replace('.', ',')} km. Der Endpreis wird vom Server nach Tarif berechnet.</p>
            <label class="field"><span>Fahrgast</span><select id="tx-gast">${gaeste.map((g) => `<option value="${g.id}">${esc(g.name)}</option>`).join('')}<option value="">– ohne / unbekannt –</option></select></label>
            <div class="sheet-actions"><button class="ghost" data-act="sheetZu">Weiterfahren</button><button class="ghost" data-act="taxameterBezahlt" data-arg="bar">Bar kassiert</button>
                <button class="primary small" data-act="taxameterBezahlt" data-arg="rechnung" ${gaeste.length ? '' : 'disabled'}>Rechnung an Fahrgast</button></div>`);
    },
    async taxameterBezahlt(zahlung) {
        const r = await post('taxameter', { art: 'stopp', zahlung, fahrgast: Number($('#tx-gast').value) || null });
        if (!r || !r.ok) return toast((r && r.msg) || 'Fahrt konnte nicht abgeschlossen werden.', 'bad');
        sheetZu(); S.daten.buch = null;
        toast(`Fahrt abgeschlossen: ${geld(r.ergebnis.betrag)} (${zahlung === 'rechnung' ? 'Rechnung gestellt' : 'bar'}).`, 'good');
        await neuLaden(); zeigen('taxameter');
    },
    async verkaufen(model) {
        const a = S.daten.katalog.find((x) => x.model === model); if (!a) return;
        const leute = await personen(false);
        sheet(`<h2>${esc(a.name)}</h2><p class="hint">Listenpreis ${geld(a.preis)}. Der Kunde bekommt ein Angebot und bezahlt vom Bankkonto; beide müssen im Autohaus sein.</p>
            <div class="form-grid"><label class="field"><span>Kunde</span><select id="vk-an">${leute.map((g) => `<option value="${g.id}">${esc(g.name)} (${g.abstand} m)</option>`).join('') || '<option value="">Niemand in der Nähe</option>'}</select></label>
                <label class="field"><span>Rabatt (%)</span><input id="vk-rabatt" type="number" min="0" max="15" value="0"></label></div>
            <div class="sheet-actions"><button class="ghost" data-act="sheetZu">Abbrechen</button><button class="primary small" data-act="verkaufSenden" data-arg="${esc(model)}" ${leute.length && S.d.ich.dienst ? '' : 'disabled'}>Angebot senden</button></div>`);
    },
    async verkaufSenden(model) {
        toast('Angebot gesendet – warte auf den Kunden …');
        const r = await post('verkaufen', { an: Number($('#vk-an').value), model, rabatt: Number($('#vk-rabatt').value) || 0 });
        sheetZu();
        toast((r && r.msg) || 'Angebot konnte nicht gesendet werden.', r && r.ok ? 'good' : 'bad');
        if (r && r.ok) await neuLaden();
    },
    async personenLaden() {
        const leute = await personen(false);
        // Niemand vorauswählen – der Empfänger wird bewusst gewählt
        $('#re-an').innerHTML = leute.length
            ? '<option value="">Empfänger wählen …</option>' + leute.map((g) => `<option value="${g.id}">${esc(g.name)} (${g.abstand} m)</option>`).join('')
            : '<option value="">Niemand in der Nähe</option>';
    },
    vorlage(i) { const v = liste(S.d.vorlagen)[Number(i)]; if (!v) return; $('#re-betrag').value = v.betrag; $('#re-grund').value = v.label; },
    async rechnungSenden() {
        const an = Number($('#re-an').value);
        if (!an) return toast('Empfänger wählen (Personen in der Nähe).', 'bad');
        const betrag = Number($('#re-betrag').value);
        if (!(betrag > 0)) return toast('Bitte einen Betrag eingeben.', 'bad');
        const name = $('#re-an').selectedOptions[0].textContent.replace(/ \(\d+ m\)$/, '');
        const grund = $('#re-grund').value.trim();
        if (!(await bestaetigen('Rechnung senden?', `${geld(betrag)} an ${name}${grund ? ` für „${grund}“` : ''}.`, 'Rechnung senden'))) return;
        const r = await post('rechnung', { art: 'neu', an, betrag, grund: $('#re-grund').value });
        toast(r && r.ok ? 'Rechnung gestellt.' : (r && r.msg) || 'Rechnung konnte nicht gestellt werden.', r && r.ok ? 'good' : 'bad');
        if (r && r.ok) zeigen('rechnungen');
    },
    async storno(id) { const r = await post('rechnung', { art: 'storno', id: Number(id) }); toast(r && r.ok ? 'Storniert.' : 'Rechnung konnte nicht storniert werden.', r && r.ok ? 'good' : 'bad'); zeigen('rechnungen'); },
    async brettNeu() { const [ok, msg] = await call('brett', 'neu', $('#br-text').value); if (!ok) return toast(msg || 'Aushang konnte nicht gespeichert werden.', 'bad'); await neuLaden(); zeigen('team'); },
    async brettLoeschen(id) { await call('brett', 'loeschen', Number(id)); await neuLaden(); zeigen('team'); },
    sheetZu,
    bestaetigt() { const r = S.bestaetigung; S.bestaetigung = null; $('#sheet').classList.add('hidden'); if (r) r(true); },
};

// Zweiter Klick bestätigt (data-confirm="Frage"): Knopf zeigt 3 s lang die Frage in danger
let scharf = null;
function zweiterKlick(el) {
    if (scharf && scharf.el === el) { clearTimeout(scharf.t); scharf = null; return true; }
    if (scharf) { scharf.el.textContent = scharf.text; scharf.el.classList.remove('armed'); clearTimeout(scharf.t); }
    const text = el.textContent;
    el.textContent = el.dataset.confirm; el.classList.add('armed');
    scharf = { el, text, t: setTimeout(() => { el.textContent = text; el.classList.remove('armed'); scharf = null; }, 3000) };
    return false;
}

document.addEventListener('click', (e) => {
    const chip = e.target.closest('#me-dienst');
    if (chip) {
        if (S.d && S.d.ich.dienst) { chip.dataset.confirm = 'Dienst wirklich beenden?'; if (!zweiterKlick(chip)) return; }
        return AKT.dienst();
    }
    if (e.target.closest('[data-firma-tablet]')) return post('firma');
    const t = e.target.closest('[data-tab]');
    if (t && !e.target.closest('[data-act]')) { S.akte = t.dataset.tab === 'patienten' ? S.akte : null; return zeigen(t.dataset.tab); }
    const a = e.target.closest('[data-act]');
    if (a && AKT[a.dataset.act] && !a.disabled) {
        if (a.dataset.confirm && !zweiterKlick(a)) return;
        AKT[a.dataset.act](a.dataset.arg);
    }
});
$('#close').addEventListener('click', () => post('schliessen'));
document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !$('#app').classList.contains('hidden')) { if (!$('#sheet').classList.contains('hidden')) sheetZu(); else post('schliessen'); } });
const uhr = () => { const d = new Date(); $('#clock').textContent = `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`; };
uhr(); setInterval(uhr, 1000);

function meterAnzeigen() {
    const m = S.meter;
    const box = $('#taxameter');
    box.classList.toggle('hidden', !m.an);
    $('#tx-betrag').textContent = geld(m.betrag);
    $('#tx-info').textContent = `${m.km.toFixed(1).replace('.', ',')} km · ${Math.floor(m.warten)} Min. Warten`;
    if (S.tab === 'taxameter' && !$('#app').classList.contains('hidden')) {
        const b = $('#tm-betrag');
        if (b && (b.dataset.an === String(m.an))) { b.textContent = geld(m.betrag); $('#tm-info').textContent = `${m.km.toFixed(1).replace('.', ',')} km · ${Math.floor(m.warten)} Min. Wartezeit`; }
        else if (b) { zeigen('taxameter').then(() => { const n = $('#tm-betrag'); if (n) n.dataset.an = String(m.an); }); }
    }
}

window.addEventListener('message', async (e) => {
    const d = e.data || {};
    if (d.aktion === 'oeffnen') {
        S.firma = !!d.firma;
        if (!(await neuLaden())) return post('schliessen');
        $('#app').classList.remove('hidden');
        sheetZu();
        zeigen(tabs().some((x) => x[0] === S.tab) ? S.tab : 'start');
    } else if (d.aktion === 'schliessen') {
        $('#app').classList.add('hidden');
    } else if (d.aktion === 'taxameter') {
        S.meter = { an: !!d.an, betrag: d.betrag || 0, km: d.km || 0, warten: d.warten || 0 };
        meterAnzeigen();
    }
});
