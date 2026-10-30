// Dienst-Apps im Tablet: Rettungsdienst/Klinik, Taxi, Autohaus, Immobilien. Daten und Rechte kommen vom Server
// aus ds_diensttablet (Callbacks ds_dt:server:*); der Client von ds_tablet reicht sie durch (client/dienst.lua).
'use strict';

const DT = { d: null, tab: 'start', daten: {}, akte: null, meter: { an: false, betrag: 0, km: 0, warten: 0 }, fehler: null };
const dtCall = async (name, ...args) => (await post('dtCall', { name, args })) || [false];
const dtDatum = (z) => new Date(Number(z) * 1000).toLocaleString('de-DE', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' });
const dtKm = (v) => Number(v || 0).toFixed(1).replace('.', ',');

const DT_ICON = {
    start: ['#8e8e93', '<path d="M4 4h7v7H4zm9 0h7v7h-7zM4 13h7v7H4zm9 0h7v7h-7z"/>'],
    einsaetze: ['#ff3b30', '<path d="M12 2 1 21h22zm-1 7h2v6h-2zm0 8h2v2h-2z"/>'],
    patienten: ['#34c759', '<path d="M6 2h12a2 2 0 0 1 2 2v16a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2zm5 5v3H8v2h3v3h2v-3h3v-2h-3V7z"/>'],
    untersuchung: ['#ff2d55', '<path d="M3 11h4l2.5-6 4 13 2.5-7H21v2h-3.6l-3.9 10.5-4-13L8.4 13H3z"/>'],
    fahrten: ['#ffcc00', '<path d="M12 2a7 7 0 0 0-7 7c0 5 7 13 7 13s7-8 7-13a7 7 0 0 0-7-7zm0 9.5A2.5 2.5 0 1 1 12 6.5a2.5 2.5 0 0 1 0 5z"/>'],
    taxameter: ['#ff9500', '<path d="M9 1h6v2H9zm3 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zm1 9.4V8h-2v6.6l4.2 2.5 1-1.7z"/>'],
    fahrtenbuch: ['#5856d6', '<path d="M5 3h11l4 4v14H5zm3 7v2h8v-2zm0 4v2h8v-2zm0-8v2h5V6z"/>'],
    katalog: ['#007aff', '<path d="M4 15l1.6-5A2 2 0 0 1 7.5 8.6h9a2 2 0 0 1 1.9 1.4L20 15v4h-2.5v-2h-11v2H4zm3-.5a1 1 0 1 0 0 2 1 1 0 0 0 0-2zm10 0a1 1 0 1 0 0 2 1 1 0 0 0 0-2z"/>'],
    verkaeufe: ['#30b0c7', '<path d="M3 20h18v2H3zm2-9h3v8H5zm5-6h3v14h-3zm5 3h3v11h-3z"/>'],
    objekte: ['#af52de', '<path d="M12 3l9 7.5-1.3 1.5L18 10.6V20h-4.5v-5h-3v5H6v-9.4L4.3 12 3 10.5z"/>'],
    rechnungen: ['#ff9500', '<path d="M6 2h12v20l-3-2-3 2-3-2-3 2zm3 5v2h6V7zm0 4v2h6v-2zm0 4v2h4v-2z"/>'],
    team: ['#5ac8fa', '<path d="M9 4a3.5 3.5 0 1 1 0 7 3.5 3.5 0 0 1 0-7zm-7 16c.6-4 3.4-6 7-6s6.4 2 7 6zm15-9a3 3 0 1 1 0-6 3 3 0 0 1 0 6zm1.5 2.2c2.3.4 3.9 2.3 4.4 5.8h-4.7c-.3-2.2-1.1-4.2-2.4-5.6z"/>'],
};
const DT_TABS = {
    rettung: [['einsaetze', 'Einsätze'], ['patienten', 'Patientenakten'], ['untersuchung', 'Untersuchung']],
    taxi: [['fahrten', 'Fahrtanfragen'], ['taxameter', 'Taxameter'], ['fahrtenbuch', 'Fahrtenbuch']],
    autohaus: [['katalog', 'Katalog & Verkauf'], ['verkaeufe', 'Verkaufsbuch']],
    immobilien: [['objekte', 'Objekte']],
};
const dtTabs = () => [['start', 'Übersicht'], ...(DT_TABS[DT.d && DT.d.modul] || []), ['rechnungen', 'Rechnungen'], ['team', 'Team & Brett']];
const dtDienst = () => !!(DT.d && DT.d.ich.dienst);

async function dtNeuLaden() {
    const [ok, d] = await dtCall('start');
    if (ok) { DT.d = d; DT.fehler = null; } else DT.fehler = d || 'Keine Verbindung zum Dienst-Server.';
    return ok;
}

// Tab wechseln: Daten laden, dann zeichnen (Ansichten sind synchron)
async function dtZeigen(tab, neu = true) {
    DT.tab = tab;
    if (neu) DT.daten[tab] = undefined;
    neuZeichnen();
    const lader = DT_LADEN[tab];
    if (lader && DT.daten[tab] === undefined) {
        const r = await lader();
        DT.daten[tab] = r === undefined ? null : r;
        if (DT.tab === tab) neuZeichnen();
    }
}

const DT_LADEN = {
    async einsaetze() { const [ok, l] = await dtCall('einsaetze'); return ok ? liste(l) : { fehler: l }; },
    async fahrten() { const [ok, d] = await dtCall('fahrten'); if (!ok) return { fehler: d }; DT.daten.fahrtenbuch = liste(d.buch); return liste(d.anfragen); },
    async fahrtenbuch() { const [ok, d] = await dtCall('fahrten'); return ok ? liste(d.buch) : []; },
    async katalog() { const [ok, l] = await dtCall('katalog'); return ok ? liste(l) : { fehler: l }; },
    async verkaeufe() { const [ok, l] = await dtCall('verkaeufe'); return ok ? liste(l) : []; },
    async objekte() { const r = await post('dtImmobilien'); return r && r.ok ? liste(r.liste) : { fehler: 'Die Objektliste gibt es nur für Makler im Dienst.' }; },
    async rechnungen() { const r = await post('dtRechnung', {}); return r && r.ok ? r : { liste: [] }; },
};

// ------------------------------------------------------------------ Gerüst
function dtAnsicht() {
    if (DT.fehler || !DT.d) {
        return { html: `<div class="inhalt"><div class="leer"><b>Dienst-App nicht verfügbar</b>${esc(DT.fehler || 'Lädt …')}</div></div>` };
    }
    const d = DT.d; const i = d.ich;
    const nav = dtTabs().map(([k, l]) => {
        const [farbe, pfad] = DT_ICON[k] || DT_ICON.start;
        return `<button class="nav ${DT.tab === k ? 'an' : ''}" data-act="dtTab" data-arg="${k}"><span class="ico-k" style="background:${farbe}">${SVG(pfad)}</span>${esc(l)}</button>`;
    }).join('');
    const fn = DT_VIEWS[DT.tab] || DT_VIEWS.start;
    const titel = (dtTabs().find((t) => t[0] === DT.tab) || ['', 'Übersicht'])[1];
    return {
        html: `<div class="seitenleiste"><h1>${esc(d.modulLabel || 'Dienst')}</h1>
            <div class="dt-ich"><div class="avatar klein">${initialen(i.name)}</div><div><b>${esc(i.name)}</b><small>${esc(i.rang)}${i.chef ? ' · Leitung' : ''} · ${esc(d.firma)}</small></div></div>
            <button class="dt-dienst ${i.dienst ? 'an' : ''}" data-act="dtDienst"><i></i>${i.dienst ? 'Im Dienst' : 'Außer Dienst'}<span>${i.dienst ? 'beenden' : 'melden'}</span></button>
            ${DT.meter.an ? `<button class="nav" data-act="dtTab" data-arg="taxameter"><span class="ico-k" style="background:#ff9500">${SVG(DT_ICON.taxameter[1])}</span>Fahrt läuft<span class="zahl">${geld(DT.meter.betrag)}</span></button>` : ''}
            <div style="margin-top:0.6em">${nav}</div></div>
        <div class="inhalt"><div class="kopf"><h1>${esc(titel)}</h1></div>${fn()}</div>`,
        nachher: DT_NACHHER[DT.tab],
    };
}
const laedt = () => '<div class="leer">Lädt …</div>';
const dtFehler = (x) => (x && x.fehler !== undefined ? `<div class="leer"><b>Nicht verfügbar</b>${esc(x.fehler || 'Keine Verbindung.')}</div>` : null);
const nurDienst = () => (dtDienst() ? '' : '<div class="gruppe-fuss">Aktionen gibt es nur im Dienst. Melde dich links zum Dienst.</div>');

// ------------------------------------------------------------------ Ansichten
const DT_VIEWS = {};
const DT_NACHHER = {};

DT_VIEWS.start = () => {
    const d = DT.d;
    const stats = [...liste(d.statistik)];
    if (d.konto !== undefined && d.konto !== null) stats.push({ label: 'Firmenkonto', wert: geld(d.konto) });
    stats.push({ label: 'Kollegen im Dienst', wert: liste(d.kollegen).filter((k) => k.dienst).length });
    return `<div class="gruppe"><div class="reihe"><div class="label"><b>${d.ich.dienst ? 'Du bist im Dienst' : 'Du bist außer Dienst'}</b>
            <small>${d.ich.dienst ? 'Einsätze, Status und Rechnungen sind aktiv. Gehalt läuft nur im Dienst.' : 'Melde dich zum Dienst, um Einsätze zu übernehmen und Rechnungen zu stellen.'}</small></div>
            <button class="knopf ${d.ich.dienst ? 'grau' : 'gruen'}" data-act="dtDienst">${d.ich.dienst ? 'Dienst beenden' : 'Zum Dienst melden'}</button></div></div>
        <div class="kacheln vier">${stats.slice(0, 4).map((s) => `<div class="kachel"><small>${esc(s.label)}</small><b>${esc(s.wert)}</b></div>`).join('')}</div>
        <div class="gruppe-titel">Status · für Kollegen und Leitstelle sichtbar</div>
        <div class="dt-fms">${liste(d.fms).map((f, n) => `<button class="${d.ich.status === n + 1 ? 'an' : ''}" data-act="dtStatus" data-arg="${n + 1}" ${d.ich.dienst ? '' : 'disabled'}><b>${n + 1}</b><span>${esc(f)}</span></button>`).join('')}</div>
        ${nurDienst()}
        <div class="gruppe-titel">Schwarzes Brett</div>
        <div class="gruppe">${liste(d.brett).slice(0, 3).map((b) => `<div class="reihe"><div class="label">${esc(b.text)}<small>${esc(b.autor_name)} · ${dtDatum(b.zeit)}</small></div></div>`).join('')
            || '<div class="reihe"><div class="label" style="color:var(--text2)">Keine Aushänge.</div></div>'}
            <div class="reihe klick blau" data-act="dtTab" data-arg="team"><div class="label">Alle Aushänge und Team</div><span class="pfeil">›</span></div></div>`;
};

// ---------- Rettungsdienst
DT_VIEWS.einsaetze = () => {
    const l = DT.daten.einsaetze;
    if (l === undefined) return laedt();
    return dtFehler(l) || `<div class="gruppe">${l.map((e) => `<div class="reihe"><div class="label"><b>${esc(e.titel)}</b> <span class="chip">${esc(e.zeit)}</span>
            <small>${esc(e.strasse)}${e.text ? ` · ${esc(e.text)}` : ''}${e.uebernommen ? ` · übernommen von ${esc(e.uebernommen)}` : ''}</small></div>
            ${e.x ? `<button class="link" data-act="dtNavi" data-arg="${e.x}|${e.y}">Navi</button>` : ''}
            ${e.uebernommen ? `<button class="knopf grau" data-act="dtEinsatzErledigt" data-arg="${e.id}">Erledigt</button>` : `<button class="knopf" data-act="dtEinsatzUebernehmen" data-arg="${e.id}" ${dtDienst() ? '' : 'disabled'}>Übernehmen</button>`}</div>`).join('')
        || '<div class="leer"><b>Keine Einsätze</b>In der letzten Stunde gab es keine Notrufe.</div>'}</div>
        <div class="gruppe-fuss">Notrufe 112 und Notrufe bewusstloser Personen der letzten Stunde. Übernehmen setzt Status 3 und einen Wegpunkt.</div>`;
};

DT_VIEWS.patienten = () => {
    if (DT.akte) return dtAkteHtml(DT.akte);
    const t = DT.daten.treffer;
    return `<div class="gruppe"><div class="reihe"><input class="feld" id="dt-suche" placeholder="Patient suchen: Name oder Bürger-ID" value="${esc(DT.daten.suche || '')}"><button class="knopf" data-act="dtPatientSuchen">Suchen</button></div></div>
        ${t ? `<div class="gruppe-titel">${t.length} Treffer</div><div class="gruppe">${t.map((p) => `<div class="reihe klick" data-act="dtAkteOeffnen" data-arg="${esc(p.citizenid)}">
            <div class="label">${esc(p.name)}<small>${verdeckt(p.citizenid)} · geb. ${esc(p.geburt || '–')}</small></div><span class="wert">${p.eintraege} ${p.eintraege === 1 ? 'Eintrag' : 'Einträge'}</span><span class="pfeil">›</span></div>`).join('')
            || '<div class="leer">Niemand gefunden.</div>'}</div>` : '<div class="leer"><b>Patientenakten</b>Name oder Bürger-ID eingeben und suchen.</div>'}`;
};
DT_NACHHER.patienten = (f) => { const i = f.querySelector('#dt-suche'); if (i) { i.focus(); i.addEventListener('keydown', (e) => { if (e.key === 'Enter') aktionen.dtPatientSuchen(); }); } };

function dtAkteHtml(a) {
    return `<div class="dt-zurueck"><button class="link" data-act="dtAkteZu">‹ Suche</button><span class="chip">${verdeckt(a.citizenid)}</span></div>
        <div class="kacheln vier"><div class="kachel"><small>Patient</small><b class="dt-mittel">${esc(a.name)}</b></div><div class="kachel"><small>Geboren</small><b class="dt-mittel">${esc(a.geburt || '–')}</b></div>
            <div class="kachel"><small>Geschlecht</small><b class="dt-mittel">${esc(a.geschlecht)}</b></div><div class="kachel"><small>Blutgruppe</small><b class="dt-mittel">${esc(a.blutgruppe || '–')}</b></div></div>
        <div class="gruppe-titel">Neuer Eintrag</div>
        <div class="gruppe"><div class="reihe"><div class="label">Art</div><select class="feld" id="dt-ak-art" style="width:auto;text-align:right">${liste(DT.d.akteArten).map((x) => `<option>${esc(x)}</option>`).join('')}</select></div>
            <div class="reihe"><textarea class="feld" id="dt-ak-text" maxlength="2000" placeholder="Befund, Maßnahmen, Medikamente, Übergabe …"></textarea></div>
            <div class="reihe"><div class="label"></div><button class="knopf" data-act="dtAkteSpeichern" data-arg="${esc(a.citizenid)}" ${dtDienst() ? '' : 'disabled'}>Eintragen</button></div></div>
        <div class="gruppe-titel">Verlauf</div>
        <div class="gruppe">${liste(a.eintraege).map((e) => `<div class="reihe"><div class="label"><b>${esc(e.art)}</b><div class="dt-text">${esc(e.text)}</div>
            <small>${dtDatum(e.zeit)} · ${esc(e.autor_name)}${e.geaendert ? ` · geändert ${dtDatum(e.geaendert)} von ${esc(e.geaendert_von)}` : ''}</small></div>
            ${e.fassungen ? `<button class="link" data-act="dtAkteVerlauf" data-arg="${e.id}">${e.fassungen} frühere</button>` : ''}
            ${e.bearbeitbar && dtDienst() ? `<button class="link" data-act="dtAkteBearbeiten" data-arg="${e.id}">Bearbeiten</button>` : ''}</div>`).join('')
            || '<div class="leer">Noch keine Einträge.</div>'}</div>`;
}

DT_VIEWS.untersuchung = () => {
    const u = DT.daten.untersuchung;
    if (!u) {
        return `<div class="leer"><div class="dt-puls"></div><b>Patient untersuchen</b>Stell dich direkt neben den Patienten. Das Tablet zeigt Vitalwerte und alle Verletzungen nach Körperzone.
            <div style="margin-top:1.2em"><button class="knopf" data-act="dtUntersuchen" ${dtDienst() ? '' : 'disabled'}>Untersuchen</button></div></div>`;
    }
    const befunde = liste(u.befunde);
    const farbe = (b) => (b.blutet || b.stufe === 'schwer' ? 'rot' : b.stufe === 'mittel' ? 'gelb' : 'gruen');
    return `<div class="kopf" style="min-height:0"><b style="font-size:1.3em">${esc(u.name)}</b><div class="rechts"><button class="knopf grau" data-act="dtUntersuchen">Erneut untersuchen</button><button class="knopf" data-act="dtBefundAkte">In Akte übernehmen</button></div></div>
        <div class="kacheln vier"><div class="kachel"><small>Bewusstsein</small><b class="dt-mittel ${u.bewusstlos ? 'dt-rot' : 'dt-gruen'}">${u.bewusstlos ? 'Bewusstlos' : 'Wach'}</b></div>
            <div class="kachel"><small>Puls</small><b>${esc(u.puls)}</b></div>
            <div class="kachel"><small>Blutvolumen</small><b class="${u.blut < 60 ? 'dt-rot' : u.blut < 85 ? 'dt-gelb' : 'dt-gruen'}">${u.blut} %</b></div>
            <div class="kachel"><small>Allgemeinzustand</small><b>${u.leben} %</b></div></div>
        <div class="gruppe-titel">Befunde (${befunde.length})</div>
        <div class="gruppe">${befunde.map((b) => `<div class="reihe"><span class="dt-punkt dt-${farbe(b)}"></span><div class="label"><b>${esc(b.zone)}</b>: ${esc(b.art)} (${esc(b.stufe)})
            <small>${[b.blutet ? 'blutet' : '', b.versorgt ? 'versorgt' : '', b.gips || ''].filter(Boolean).map(esc).join(' · ')}</small></div></div>`).join('')
            || '<div class="leer">Keine Verletzungen festgestellt.</div>'}</div>`;
};

// ---------- Taxi
DT_VIEWS.fahrten = () => {
    const l = DT.daten.fahrten;
    if (l === undefined) return laedt();
    return dtFehler(l) || `<div class="gruppe">${l.map((a) => `<div class="reihe"><div class="label"><b>${esc(a.name)}</b> <span class="chip">vor ${a.minuten} Min.</span>
            <small>${esc(a.strasse)}${a.text ? ` · ${esc(a.text)}` : ''} · Tel. ${verdeckt(a.nummer)}${a.fahrer ? ` · Fahrer: ${esc(a.fahrer)}` : ''}</small></div>
            <button class="link" data-act="dtNavi" data-arg="${a.x}|${a.y}">Navi</button>
            ${a.fahrer ? `<button class="knopf grau" data-act="dtFahrtErledigt" data-arg="${a.id}">Erledigt</button>` : `<button class="knopf" data-act="dtFahrtAnnehmen" data-arg="${a.id}" ${dtDienst() ? '' : 'disabled'}>Annehmen</button>`}</div>`).join('')
        || '<div class="leer"><b>Keine Anfragen</b>Bestellungen aus der Taxi-App im Handy erscheinen hier.</div>'}</div>
        <div class="gruppe-fuss">Wer annimmt, bekommt einen Wegpunkt; der Kunde sieht deinen Namen und deine Nummer.</div>`;
};

DT_VIEWS.taxameter = () => {
    const t = DT.d.taxameter || {}; const m = DT.meter;
    return `<div class="dt-meter ${m.an ? 'an' : ''}"><span>${m.an ? 'Fahrt läuft' : 'Bereit'}</span><b id="dt-tm-betrag">${geld(m.betrag)}</b>
            <small id="dt-tm-info">${dtKm(m.km)} km · ${Math.floor(m.warten)} Min. Wartezeit</small>
            <div class="dt-meter-knoepfe">${m.an
                ? '<button class="knopf grau" data-act="dtTaxameterAbbruch">Abbrechen</button><button class="knopf" data-act="dtTaxameterStopp">Fahrt beenden</button>'
                : `<button class="knopf gruen" data-act="dtTaxameterStart" ${dtDienst() ? '' : 'disabled'}>Fahrt starten</button>`}</div></div>
        <div class="gruppe-titel">Tarif</div>
        <div class="gruppe"><div class="reihe"><div class="label">Grundpreis</div><span class="wert">${geld(t.grund)}</span></div>
            <div class="reihe"><div class="label">Je Kilometer</div><span class="wert">${geld(t.proKm)}</span></div>
            <div class="reihe"><div class="label">Je Minute Wartezeit<small>unter 10 km/h</small></div><span class="wert">${geld(t.proMinWarten)}</span></div></div>
        <div class="gruppe-fuss">Das Taxameter läuft auch bei weggelegtem Tablet und wird rechts am Bildschirm angezeigt. Bezahlt wird bar oder per Rechnung an den Fahrgast im Taxi; den Endpreis rechnet der Server nach Tarif.</div>`;
};

DT_VIEWS.fahrtenbuch = () => {
    const l = DT.daten.fahrtenbuch;
    if (l === undefined) return laedt();
    return `<div class="gruppe">${l.map((f) => `<div class="reihe"><div class="label"><b class="betrag">${geld(f.betrag)}</b> <span class="chip">${f.zahlung === 'rechnung' ? 'Rechnung' : 'bar'}</span>
        <small>${dtDatum(f.zeit)} · ${dtKm(f.km)} km · ${f.minuten} Min.${f.fahrgast_name ? ` · ${esc(f.fahrgast_name)}` : ''}</small></div></div>`).join('')
        || '<div class="leer">Noch keine Fahrten.</div>'}</div>`;
};

// ---------- Autohaus
DT_VIEWS.katalog = () => {
    const l = DT.daten.katalog;
    if (l === undefined) return laedt();
    if (dtFehler(l)) return dtFehler(l);
    const kats = [...new Set(l.map((a) => a.kategorie))].sort();
    return `<div class="gruppe"><div class="reihe"><input class="feld" id="dt-kt-suche" placeholder="Modell oder Marke" value="${esc(DT.daten.ktSuche || '')}">
            <select class="feld" id="dt-kt-kat" style="width:12em;text-align:right"><option value="">Alle Kategorien</option>${kats.map((k) => `<option ${DT.daten.ktKat === k ? 'selected' : ''}>${esc(k)}</option>`).join('')}</select></div></div>
        <div class="dt-autos" id="dt-kt-liste"></div>
        <div class="gruppe-fuss">Antippen, um einem Kunden in der Nähe ein Angebot zu machen. Der Kunde bezahlt vom Bankkonto; beide müssen im Autohaus sein.</div>`;
};
function dtKatalogFiltern() {
    const q = ($('#dt-kt-suche').value || '').toLowerCase(); const k = $('#dt-kt-kat').value;
    DT.daten.ktSuche = $('#dt-kt-suche').value; DT.daten.ktKat = k;
    const l = DT.daten.katalog.filter((a) => (!k || a.kategorie === k) && (!q || a.name.toLowerCase().includes(q) || a.model.includes(q))).slice(0, 90);
    $('#dt-kt-liste').innerHTML = l.map((a) => `<button class="dt-auto" data-act="dtVerkaufen" data-arg="${esc(a.model)}"><small>${esc(a.kategorie)}</small><b>${esc(a.name)}</b><span class="betrag">${geld(a.preis)}</span></button>`).join('')
        || '<div class="leer">Nichts gefunden.</div>';
}
DT_NACHHER.katalog = (f) => { const s = f.querySelector('#dt-kt-suche'); if (!s) return; s.addEventListener('input', dtKatalogFiltern); f.querySelector('#dt-kt-kat').addEventListener('change', dtKatalogFiltern); dtKatalogFiltern(); };

DT_VIEWS.verkaeufe = () => {
    const l = DT.daten.verkaeufe;
    if (l === undefined) return laedt();
    return `<div class="gruppe">${l.map((v) => `<div class="reihe"><div class="label"><b>${esc(v.fahrzeug)}</b> <span class="chip">${esc(v.kennzeichen || '')}</span>
        <small>${dtDatum(v.zeit)} · an ${esc(v.kunde_name)} · Verkäufer ${esc(v.haendler_name)}${v.rabatt ? ` · ${v.rabatt} % Rabatt` : ''}</small></div>
        <div class="wert"><b class="betrag" style="color:var(--text)">${geld(v.preis)}</b><br><small>Provision ${geld(v.provision)}</small></div></div>`).join('') || '<div class="leer">Noch keine Verkäufe.</div>'}</div>`;
};

// ---------- Immobilien
DT_VIEWS.objekte = () => {
    const l = DT.daten.objekte;
    if (l === undefined) return laedt();
    if (dtFehler(l)) return dtFehler(l);
    const frei = l.filter((o) => o.frei).length;
    return `<div class="kacheln vier"><div class="kachel"><small>Objekte</small><b>${l.length}</b></div><div class="kachel"><small>Frei</small><b>${frei}</b></div>
            <div class="kachel"><small>Verkauft</small><b>${l.filter((o) => !o.frei && o.art === 'kauf').length}</b></div><div class="kachel"><small>Vermietet</small><b>${l.filter((o) => !o.frei && o.art === 'miete').length}</b></div></div>
        <div class="gruppe-titel">Bestand</div>
        <div class="gruppe">${l.map((o) => `<div class="reihe"><div class="label"><b>#${o.id} ${esc(o.name)}</b>
            <small>${esc(o.adresse || '')}${o.preis ? ` · Kauf ${geld(o.preis)}` : ''}${o.miete ? ` · Miete ${geld(o.miete)}/Woche` : ''}${o.besitzer ? ` · ${esc(o.besitzer)}` : ''}${o.garage ? ' · Garage' : ''}${o.garten ? ' · Grundstück' : ''}</small></div>
            <span class="chip ${o.frei ? 'gruen' : ''}">${o.frei ? 'Frei' : o.art === 'miete' ? 'Vermietet' : 'Verkauft'}</span>
            ${o.tuer ? `<button class="link" data-act="dtNavi" data-arg="${o.tuer.x}|${o.tuer.y}">Navi</button>` : ''}</div>`).join('')
            || '<div class="leer">Keine Objekte angelegt.</div>'}</div>`;
};

// ---------- Rechnungen
DT_VIEWS.rechnungen = () => {
    const r = DT.daten.rechnungen;
    const leute = DT.daten.leute;
    const l = r ? liste(r.liste) : [];
    return `<div class="gruppe-titel" style="margin-top:0.4em">Neue Rechnung</div>
        <div class="gruppe">
            <div class="reihe"><div class="label">Empfänger</div><select class="feld" id="dt-re-an" style="width:auto;max-width:60%;text-align:right">${leute
                ? (leute.length ? `<option value="">Empfänger wählen …</option>${leute.map((g) => `<option value="${g.id}">${esc(g.name)} (${g.abstand} m)</option>`).join('')}` : '<option value="">Niemand in der Nähe</option>')
                : '<option value="">Erst „Personen in der Nähe“</option>'}</select><button class="link" data-act="dtPersonen">Personen in der Nähe</button></div>
            <div class="reihe"><div class="label">Betrag</div><input class="feld" id="dt-re-betrag" type="number" min="1" step="1" placeholder="$" style="width:8em;text-align:right"></div>
            <div class="reihe"><input class="feld" id="dt-re-grund" maxlength="200" placeholder="Grund / Leistung"></div>
            <div class="reihe dt-vorlagen">${liste(DT.d.vorlagen).map((v, n) => `<button class="chip" data-act="dtVorlage" data-arg="${n}">${esc(v.label)} · ${geld(v.betrag)}</button>`).join('')}</div>
            <div class="reihe"><div class="label"></div><button class="knopf" data-act="dtRechnungSenden" ${dtDienst() ? '' : 'disabled'}>Rechnung stellen</button></div></div>
        ${nurDienst()}
        <div class="gruppe-titel">Offene Rechnungen der Firma (${l.length})</div>
        <div class="gruppe">${r === undefined ? laedt() : l.map((b) => `<div class="reihe"><div class="label"><b class="betrag">${geld(b.betrag)}</b> an ${esc(b.empfaenger_name)}
            <small>#${b.id} · ${esc(b.datum)} · ${esc(b.grund)} · ${esc(b.aussteller_name)}</small></div>
            ${b.aussteller === r.ich || r.chef ? `<button class="link" style="color:var(--rot)" data-act="dtStorno" data-arg="${b.id}">Stornieren</button>` : ''}</div>`).join('')
            || '<div class="leer">Keine offenen Rechnungen.</div>'}</div>`;
};

// ---------- Team
DT_VIEWS.team = () => {
    const d = DT.d;
    return `<div class="gruppe-titel" style="margin-top:0.4em">Neuer Aushang</div>
        <div class="gruppe"><div class="reihe"><textarea class="feld" id="dt-br-text" maxlength="500" placeholder="Aushang für alle Kollegen (Dienstplan, Hinweise, Übergabe …)" style="min-height:4em"></textarea></div>
            <div class="reihe"><div class="label"></div><button class="knopf" data-act="dtBrettNeu">Aushängen</button></div></div>
        <div class="gruppe-titel">Schwarzes Brett</div>
        <div class="gruppe">${liste(d.brett).map((b) => `<div class="reihe"><div class="label"><div class="dt-text">${esc(b.text)}</div><small>${esc(b.autor_name)} · ${dtDatum(b.zeit)}</small></div>
            ${b.eigen ? `<button class="link" style="color:var(--rot)" data-act="dtBrettLoeschen" data-arg="${b.id}">Löschen</button>` : ''}</div>`).join('') || '<div class="leer">Keine Aushänge.</div>'}</div>
        <div class="gruppe-titel">Mitarbeiter online</div>
        <div class="gruppe">${liste(d.kollegen).map((k) => `<div class="reihe"><div class="avatar klein">${initialen(k.name)}</div><div class="label">${esc(k.name)}<small>${esc(k.rang)}${k.status ? ` · ${esc(k.status)}` : ''}</small></div>
            <span class="chip ${k.dienst ? 'gruen' : ''}">${k.dienst ? 'Im Dienst' : 'Frei'}</span></div>`).join('') || '<div class="leer">Niemand online.</div>'}</div>`;
};

// ------------------------------------------------------------------ Formblatt (Sheet) für Bearbeiten, Taxameter-Abschluss, Verkauf
function blatt(titel, inhalt, knoepfe) {
    const b = document.createElement('div');
    b.className = $('#appfenster').classList.contains('hell') ? 'blatt hell' : 'blatt';
    b.innerHTML = `<div class="blatt-kasten"><div class="blatt-kopf"><button class="link" data-blatt="zu">Abbrechen</button><b>${esc(titel)}</b><span></span></div><div class="blatt-inhalt">${inhalt}</div>
        <div class="blatt-fuss">${knoepfe.map((k, n) => `<button class="knopf ${k.grau ? 'grau' : ''}" data-blatt="${n}" ${k.aus ? 'disabled' : ''}>${esc(k.label)}</button>`).join('')}</div></div>`;
    $('#schirm').appendChild(b);
    return new Promise((ok) => {
        b.addEventListener('click', (e) => {
            const k = e.target.closest('[data-blatt]');
            if (!k && e.target !== b) return;
            const wahl = !k || k.dataset.blatt === 'zu' ? -1 : Number(k.dataset.blatt);
            const werte = {};
            b.querySelectorAll('[data-feld]').forEach((x) => { werte[x.dataset.feld] = x.value; });
            b.remove();
            ok({ wahl, werte });
        });
    });
}

// ------------------------------------------------------------------ Aktionen
const dtPersonen = async (mitfahrer) => liste(await post('dtNaehe', { mitfahrer: !!mitfahrer }));
const dtFrage = async (titel, text, knopf, rot) => (await dialog({ titel, text: esc(text), knoepfe: [{ label: 'Abbrechen' }, { label: knopf, rot }] })) === 1;

Object.assign(aktionen, {
    dtTab(t) { if (t !== 'patienten') DT.akte = null; dtZeigen(t); },
    async dtDienst() {
        if (DT.d.ich.dienst) {
            if (DT.meter.an) return hinweis('Taxameter läuft', 'Beende zuerst die Fahrt.');
            if (!(await dtFrage('Dienst beenden?', 'Status, Einsätze und Rechnungen sind danach gesperrt.', 'Beenden', true))) return;
        }
        const [ok] = await dtCall('dienst');
        if (!ok) return hinweis('Nicht möglich', 'Dienststatus konnte nicht geändert werden.');
        await dtNeuLaden(); neuZeichnen();
    },
    async dtStatus(n) { const [ok] = await dtCall('status', Number(n)); if (ok) { DT.d.ich.status = Number(n); neuZeichnen(); } },
    dtNavi(arg) { const [x, y] = String(arg).split('|').map(Number); post('dtWegpunkt', { x, y }); banner(S.app, 'Wegpunkt gesetzt', 'Navigation im GPS'); },
    async dtEinsatzUebernehmen(id) {
        const [ok, z] = await dtCall('einsatz', 'uebernehmen', Number(id));
        if (!ok) return hinweis('Nicht übernommen', z || 'Einsatz konnte nicht übernommen werden.');
        if (z) post('dtWegpunkt', z);
        banner(S.app, 'Einsatz übernommen', 'Status 3, Wegpunkt gesetzt'); await dtNeuLaden(); dtZeigen('einsaetze');
    },
    async dtEinsatzErledigt(id) { if (!(await dtFrage('Einsatz erledigt?', 'Der Einsatz verschwindet aus der Liste.', 'Erledigt'))) return; await dtCall('einsatz', 'erledigt', Number(id)); dtZeigen('einsaetze'); },
    async dtPatientSuchen() {
        const q = $('#dt-suche').value.trim(); DT.daten.suche = q;
        if (q.length < 2) return;
        const [ok, l] = await dtCall('patientSuche', q); DT.daten.treffer = ok ? liste(l) : [];
        neuZeichnen();
    },
    async dtAkteOeffnen(cid) { const [ok, a] = await dtCall('akte', cid); if (!ok) return hinweis('Akte', a || 'Akte nicht gefunden.'); DT.akte = a; neuZeichnen(); },
    dtAkteZu() { DT.akte = null; neuZeichnen(); },
    async dtAkteSpeichern(cid) {
        const [ok, msg] = await dtCall('akteEintrag', cid, $('#dt-ak-art').value, $('#dt-ak-text').value);
        if (!ok) return hinweis('Nicht gespeichert', msg || 'Eintrag nicht gespeichert.');
        aktionen.dtAkteOeffnen(cid);
    },
    async dtAkteBearbeiten(id) {
        const e = liste(DT.akte && DT.akte.eintraege).find((x) => String(x.id) === String(id)); if (!e) return;
        const r = await blatt('Eintrag bearbeiten', `<div class="gruppe"><div class="reihe"><div class="label">Art</div><select class="feld" data-feld="art" style="width:auto;text-align:right">${liste(DT.d.akteArten).map((x) => `<option ${x === e.art ? 'selected' : ''}>${esc(x)}</option>`).join('')}</select></div>
            <div class="reihe"><textarea class="feld" data-feld="text" maxlength="2000" style="min-height:10em">${esc(e.text)}</textarea></div></div>
            <div class="gruppe-fuss">Die bisherige Fassung bleibt im Verlauf der Akte erhalten.</div>`, [{ label: 'Speichern' }]);
        if (r.wahl !== 0) return;
        const [ok, msg] = await dtCall('akteBearbeiten', Number(id), r.werte.art, r.werte.text);
        if (!ok) return hinweis('Nicht gespeichert', msg || 'Änderung nicht gespeichert.');
        aktionen.dtAkteOeffnen(DT.akte.citizenid);
    },
    async dtAkteVerlauf(id) {
        const [ok, l] = await dtCall('akteVerlauf', Number(id));
        if (!ok) return;
        await blatt('Frühere Fassungen', `<div class="gruppe">${liste(l).map((v) => `<div class="reihe"><div class="label"><b>${esc(v.art)}</b><div class="dt-text">${esc(v.text)}</div><small>${dtDatum(v.zeit)} · ${esc(v.von)}</small></div></div>`).join('') || '<div class="leer">Keine früheren Fassungen.</div>'}</div>`, [{ label: 'Schließen', grau: true }]);
    },
    async dtUntersuchen() {
        const r = await post('dtUntersuchen');
        const [ok, u] = r || [false];
        if (!ok) return hinweis('Untersuchung', u || 'Kein Patient neben dir.');
        DT.daten.untersuchung = u; neuZeichnen();
    },
    async dtBefundAkte() {
        const u = DT.daten.untersuchung; if (!u) return;
        const text = [`Vitalwerte: ${u.bewusstlos ? 'bewusstlos' : 'wach'}, Puls ${u.puls}, Blutvolumen ${u.blut} %`,
            ...liste(u.befunde).map((b) => `${b.zone}: ${b.art} (${b.stufe})${b.blutet ? ', blutet' : ''}${b.versorgt ? ', versorgt' : ''}`)].join('\n');
        const [ok, msg] = await dtCall('akteEintrag', u.citizenid, 'Diagnose', text);
        if (ok) banner(S.app, 'Befund gespeichert', `In der Akte von ${u.name}`); else hinweis('Nicht gespeichert', msg || '');
    },
    async dtFahrtAnnehmen(id) {
        const [ok, z] = await dtCall('fahrtAktion', 'annehmen', Number(id));
        if (!ok) return hinweis('Nicht angenommen', z || 'Fahrt konnte nicht angenommen werden.');
        if (z) post('dtWegpunkt', z);
        dtZeigen('fahrten');
    },
    async dtFahrtErledigt(id) { await dtCall('fahrtAktion', 'erledigt', Number(id)); dtZeigen('fahrten'); },
    async dtTaxameterStart() { const r = await post('dtTaxameter', { art: 'start', tarif: DT.d.taxameter }); if (!r || !r.ok) hinweis('Taxameter', (r && r.msg) || 'Taxameter konnte nicht gestartet werden.'); },
    async dtTaxameterAbbruch() { if (await dtFrage('Fahrt abbrechen?', 'Die Fahrt wird nicht berechnet.', 'Abbrechen', true)) await post('dtTaxameter', { art: 'abbrechen' }); },
    async dtTaxameterStopp() {
        const gaeste = await dtPersonen(true);
        const r = await blatt(`Fahrt beenden · ${geld(DT.meter.betrag)}`, `<div class="gruppe"><div class="reihe"><div class="label">Fahrgast</div><select class="feld" data-feld="gast" style="width:auto;text-align:right">${gaeste.map((g) => `<option value="${g.id}">${esc(g.name)}</option>`).join('')}<option value="">ohne / unbekannt</option></select></div></div>
            <div class="gruppe-fuss">${dtKm(DT.meter.km)} km, ${Math.floor(DT.meter.warten)} Min. Wartezeit. Den Endpreis berechnet der Server nach Tarif.</div>`,
            [{ label: 'Bar kassiert', grau: true }, { label: 'Rechnung an Fahrgast', aus: !gaeste.length }]);
        if (r.wahl < 0) return;
        const zahlung = r.wahl === 1 ? 'rechnung' : 'bar';
        const e = await post('dtTaxameter', { art: 'stopp', zahlung, fahrgast: Number(r.werte.gast) || null });
        if (!e || !e.ok) return hinweis('Nicht abgeschlossen', (e && e.msg) || 'Fahrt konnte nicht abgeschlossen werden.');
        banner(S.app, `Fahrt abgeschlossen: ${geld(e.ergebnis.betrag)}`, zahlung === 'rechnung' ? 'Rechnung gestellt' : 'bar kassiert');
        DT.daten.fahrtenbuch = undefined;
        await dtNeuLaden(); neuZeichnen();
    },
    async dtVerkaufen(model) {
        const a = liste(DT.daten.katalog).find((x) => x.model === model); if (!a) return;
        const leute = await dtPersonen(false);
        const r = await blatt(a.name, `<div class="gruppe"><div class="reihe"><div class="label">Listenpreis</div><span class="wert betrag">${geld(a.preis)}</span></div>
            <div class="reihe"><div class="label">Kunde</div><select class="feld" data-feld="an" style="width:auto;text-align:right">${leute.map((g) => `<option value="${g.id}">${esc(g.name)} (${g.abstand} m)</option>`).join('') || '<option value="">Niemand in der Nähe</option>'}</select></div>
            <div class="reihe"><div class="label">Rabatt<small>höchstens 15 %</small></div><input class="feld" data-feld="rabatt" type="number" min="0" max="15" value="0" style="width:5em;text-align:right"></div></div>
            <div class="gruppe-fuss">Der Kunde bekommt ein Angebot und bezahlt vom Bankkonto.</div>`, [{ label: 'Angebot senden', aus: !leute.length || !dtDienst() }]);
        if (r.wahl !== 0) return;
        banner(S.app, 'Angebot gesendet', 'Warte auf den Kunden …');
        const e = await post('dtVerkaufen', { an: Number(r.werte.an), model, rabatt: Math.min(15, Math.max(0, Number(r.werte.rabatt) || 0)) });
        if (e && e.ok) { banner(S.app, 'Verkauft', e.msg || ''); await dtNeuLaden(); } else hinweis('Kein Verkauf', (e && e.msg) || 'Angebot konnte nicht gesendet werden.');
    },
    async dtPersonen() { DT.daten.leute = await dtPersonen(false); neuZeichnen(); },
    dtVorlage(n) { const v = liste(DT.d.vorlagen)[Number(n)]; if (!v) return; $('#dt-re-betrag').value = v.betrag; $('#dt-re-grund').value = v.label; },
    async dtRechnungSenden() {
        const an = Number($('#dt-re-an').value);
        if (!an) return hinweis('Empfänger fehlt', 'Lade „Personen in der Nähe“ und wähle den Empfänger.');
        const betrag = Math.floor(Number($('#dt-re-betrag').value));
        if (!(betrag > 0)) return hinweis('Betrag fehlt', 'Bitte einen Betrag eingeben.');
        const name = $('#dt-re-an').selectedOptions[0].textContent.replace(/ \(\d+ m\)$/, '');
        const grund = $('#dt-re-grund').value.trim();
        if (!(await dtFrage('Rechnung senden?', `${geld(betrag)} an ${name}${grund ? ` für „${grund}“` : ''}.`, 'Senden'))) return;
        const r = await post('dtRechnung', { art: 'neu', an, betrag, grund });
        if (!r || !r.ok) return hinweis('Nicht gestellt', (r && r.msg) || 'Rechnung konnte nicht gestellt werden.');
        banner(S.app, 'Rechnung gestellt', `${geld(betrag)} an ${name}`);
        dtZeigen('rechnungen');
    },
    async dtStorno(id) {
        if (!(await dtFrage('Rechnung stornieren?', `Rechnung #${id} wird zurückgenommen.`, 'Stornieren', true))) return;
        const r = await post('dtRechnung', { art: 'storno', id: Number(id) });
        if (!r || !r.ok) hinweis('Nicht storniert', 'Rechnung konnte nicht storniert werden.');
        dtZeigen('rechnungen');
    },
    async dtBrettNeu() {
        const [ok, msg] = await dtCall('brett', 'neu', $('#dt-br-text').value);
        if (!ok) return hinweis('Nicht ausgehängt', msg || 'Aushang konnte nicht gespeichert werden.');
        await dtNeuLaden(); neuZeichnen();
    },
    async dtBrettLoeschen(id) {
        if (!(await dtFrage('Aushang löschen?', 'Der Aushang wird für alle entfernt.', 'Löschen', true))) return;
        await dtCall('brett', 'loeschen', Number(id)); await dtNeuLaden(); neuZeichnen();
    },
});

// ------------------------------------------------------------------ App-Definition, Taxameter-Anzeige
function dienstApp(a) {
    return {
        name: a.name, klasse: `t-${a.icon}`, icon: JOB_ICON[a.icon] || JOB_ICON.firma,
        async start() {
            DT.d = null; DT.fehler = null; DT.akte = null; DT.daten = {};
            await dtNeuLaden();
            const tabs = dtTabs().map((t) => t[0]);
            DT.tab = tabs.includes(DT.tab) ? DT.tab : 'start';
            if (DT.meter.an && DT.d && DT.d.modul === 'taxi') DT.tab = 'taxameter';
            if (DT_LADEN[DT.tab]) dtZeigen(DT.tab);
        },
        ansicht: dtAnsicht,
    };
}

function dtMeter(m) {
    DT.meter = { an: !!m.an, betrag: m.betrag || 0, km: m.km || 0, warten: m.warten || 0 };
    const box = $('#taxameter');
    box.classList.toggle('aus', !DT.meter.an);
    box.innerHTML = `<small>Taxameter</small><b>${geld(DT.meter.betrag)}</b><span>${dtKm(DT.meter.km)} km · ${Math.floor(DT.meter.warten)} Min.</span>`;
    const betrag = $('#dt-tm-betrag');
    if (S.app && APPS[S.app] && APPS[S.app].ansicht === dtAnsicht && DT.tab === 'taxameter') {
        const lief = !!document.querySelector('.dt-meter.an');
        if (betrag && lief === DT.meter.an) { betrag.textContent = geld(DT.meter.betrag); $('#dt-tm-info').textContent = `${dtKm(DT.meter.km)} km · ${Math.floor(DT.meter.warten)} Min. Wartezeit`; }
        else neuZeichnen();
    }
}
window.addEventListener('message', (e) => { if (e.data && e.data.action === 'taxameter') dtMeter(e.data); });
