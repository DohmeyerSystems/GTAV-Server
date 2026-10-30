// Fleeca Bank – Oberfläche: Schaltermenü, Karte wählen + PIN, Online-Banking, Geldautomat, PIN-Brief.
// Alle Daten und Prüfungen kommen vom Server (ds_bank/server.lua); hier wird nur angezeigt.
'use strict';

const $ = (s, r = document) => r.querySelector(s);
const esc = (t) => String(t ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_bank';
const post = (name, data = {}) => fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data) })
    .then((r) => r.json()).catch(() => null);
const srv = async (name, ...args) => (await post('srv', { name, args })) || [];

const geld = (v, vorzeichen = false) => {
    const n = Number(v) || 0;
    const s = Math.abs(n).toLocaleString('de-DE', { minimumFractionDigits: 0, maximumFractionDigits: 2 });
    return `${n < 0 ? '−' : vorzeichen && n > 0 ? '+' : ''}$${s}`;
};
const datum = (t, mitJahr = true) => new Date(t * 1000).toLocaleDateString('de-DE', mitJahr ? { day: '2-digit', month: '2-digit', year: 'numeric' } : { day: '2-digit', month: '2-digit' });
const nrFormat = (v) => String(v || '').replace(/\D/g, '').slice(0, 12).replace(/(\d{4})(?=\d)/g, '$1 ');

const P = (d) => `<svg class="i" viewBox="0 0 24 24">${d}</svg>`;
const ICON = {
    uebersicht: P('<rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><rect x="14" y="14" width="7" height="7" rx="1"/>'),
    zahlungen: P('<path d="M6 3h9l4 4v14H6z"/><path d="M9 11h7M9 15h7M9 7h3"/>'),
    ueberweisen: P('<path d="M21 3 10 14M21 3l-7 18-4-7-7-4z"/>'),
    offen: P('<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4M16 3v4"/>'),
    finanzen: P('<circle cx="8" cy="8" r="3"/><path d="M3 21v-1a5 5 0 0 1 10 0v1M15 11h6M18 8v6"/>'),
    bonitaet: P('<path d="M3 3v18h18"/><path d="m7 15 4-4 3 3 6-7"/>'),
    konten: P('<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M3 10h18"/>'),
    wechseln: P('<path d="M17 3l4 4-4 4M21 7H9M7 21l-4-4 4-4M3 17h12"/>'),
    x: P('<path d="M6 6l12 12M18 6 6 18"/>'),
    uhr: P('<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>'),
    schild: P('<path d="M12 3 4 6v6c0 5 3.5 8 8 9 4.5-1 8-4 8-9V6z"/><path d="m9 12 2 2 4-4"/>'),
    schloss: P('<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/>'),
    suche: P('<circle cx="11" cy="11" r="7"/><path d="m21 21-5-5"/>'),
    pruefen: P('<path d="M12 3 4 6v6c0 5 3.5 8 8 9 4.5-1 8-4 8-9V6z"/>'),
};
const KAT = {
    Gehalt: P('<ellipse cx="12" cy="8" rx="8" ry="3"/><path d="M4 8v4c0 1.7 3.6 3 8 3s8-1.3 8-3V8"/>'),
    Tanken: P('<path d="M4 21V5a2 2 0 0 1 2-2h6a2 2 0 0 1 2 2v16M3 21h12M14 9h2a2 2 0 0 1 2 2v5a1.5 1.5 0 0 0 3 0V8l-3-3"/><path d="M7 7h4"/>'),
    Einkauf: P('<path d="M6 7h12l-1 14H7z"/><path d="M9 10V6a3 3 0 0 1 6 0v4"/>'),
    Überweisung: P('<circle cx="12" cy="12" r="8"/><path d="m9 12 2 2 4-4"/>'),
    Wohnen: P('<path d="m3 11 9-7 9 7v10H3z"/><path d="M10 21v-6h4v6"/>'),
    Finanzierung: P('<path d="M3 21h18M5 21V10M10 21V10M14 21V10M19 21V10M12 3l9 5H3z"/>'),
    Fahrdienst: P('<path d="M5 17h14v-5l-2-5H7l-2 5z"/><circle cx="8" cy="17" r="2"/><circle cx="16" cy="17" r="2"/>'),
    Fahrzeug: P('<path d="M5 17h14v-5l-2-5H7l-2 5z"/><circle cx="8" cy="17" r="2"/><circle cx="16" cy="17" r="2"/>'),
    Gebühren: P('<path d="M3 21h18M5 21V10M10 21V10M14 21V10M19 21V10M12 3l9 5H3z"/>'),
    Bargeld: P('<rect x="3" y="6" width="18" height="12" rx="2"/><circle cx="12" cy="12" r="3"/>'),
    Steuern: P('<path d="M6 3h12v18l-3-2-3 2-3-2-3 2z"/><path d="M9 8h6M9 12h6"/>'),
    Rechnung: P('<path d="M6 3h12v18l-3-2-3 2-3-2-3 2z"/><path d="M9 8h6M9 12h6"/>'),
    Sonstiges: P('<circle cx="12" cy="12" r="8"/><path d="M8 12h8"/>'),
};
const katIcon = (k) => KAT[k] || KAT.Sonstiges;

let S = { atm: false, start: null, wahl: null, pin: '', zweck: 'anmelden', pinSchritt: 0, pinAlt: '', pinNeu: '', daten: null, seite: 'uebersicht',
    filter: 'Alle', suche: '', ueb: { nr: '', empf: null, betrag: '', zweck: '', pruefen: false, msg: '', fehler: false }, kredit: null, uhr: 0 };

function toast(text, fehler = false) {
    const t = $('#toast');
    t.textContent = text; t.className = fehler ? 'fehler' : '';
    clearTimeout(toast.t); toast.t = setTimeout(() => t.classList.add('aus'), 3800);
}
function bestaetigen(titel, text, ja = 'Bestätigen') {
    return new Promise((ok) => {
        const d = document.createElement('div'); d.className = 'dialog';
        d.innerHTML = `<div class="panel"><h3 class="titel">${esc(titel)}</h3><p>${text}</p><div class="knoepfe"><button class="knopf" data-n>Abbrechen</button><button class="knopf gruen" data-j>${esc(ja)}</button></div></div>`;
        document.body.appendChild(d);
        d.querySelector('[data-n]').onclick = () => { d.remove(); ok(false); };
        d.querySelector('[data-j]').onclick = () => { d.remove(); ok(true); };
    });
}
function zeige(id) { ['#schalter', '#karten', '#banking', '#atm', '#brief'].forEach((s) => $(s).classList.toggle('aus', s !== id)); }
function schliessen() { clearInterval(S.uhr); zeige(null); post('close'); }

// ------------------------------------------------------------------ Bankkarte als Grafik
function karteHtml(k) {
    return `<div class="karte ${k.status === 'gesperrt' ? 'gesperrt' : ''}"><div class="marke">FLEECA</div>${k.typ === 'firma' ? '<span class="firma">FIRMA</span>' : ''}
        <div class="chipbild"></div><div class="nummer">${esc(k.nummer)}</div>
        <div class="unten"><div><small>KARTENINHABER</small><b>${esc(k.inhaber)}</b></div><div style="text-align:right"><small>GÜLTIG BIS</small><b>${esc(k.gueltig)}</b></div></div>
        ${k.status === 'gesperrt' ? '<div class="gesperrt-band">GESPERRT</div>' : ''}</div>`;
}

// ------------------------------------------------------------------ Schaltermenü
async function startNeu() { const [s] = await srv('start'); if (s) S.start = s; }

function schalterMenu(unter) {
    zeige('#schalter');
    const st = S.start; const el = $('#schalter');
    let eintraege;
    if (unter) {
        eintraege = [
            ['karte', 'Firmenkarte ausstellen', 'Karte mit eigener PIN auf dieses Firmenkonto (Ausweis nötig)'],
            [unter.gefroren ? 'auftauen' : 'einfrieren', unter.gefroren ? 'Konto freigeben' : 'Konto einfrieren', unter.gefroren ? '' : 'Sperrt alle Ein- und Ausgänge'],
            ['zurueck', 'Zurück', ''],
        ];
    } else {
        eintraege = [['uebersicht', 'Kontoübersicht (mit Karte)', ''], ['ersatz', 'Ersatzkarte', `Neue Karte und PIN, ${geld(25)} Gebühr, Ausweis nötig`], ['pin', 'PIN ändern', '']]
            .concat(st.geschaeft.map((g, i) => [`g${i}`, `Geschäftskunden: ${g.name}`, g.gefroren ? 'eingefroren' : '']))
            .concat([['zu', 'Schließen', '']]);
    }
    el.innerHTML = `<div class="menue"><h1 class="titel">${unter ? esc(unter.name) : 'Fleeca Bank'}</h1>
        <div class="sub">${unter ? `Firmenkonto ${esc(unter.nr)}` : `Dein Konto: <span class="mono">${esc(st.privat)}</span>`}</div>
        ${eintraege.map(([id, l, s], i) => `<button class="eintrag ${i === 0 ? 'an' : ''}" data-id="${id}"><span>${esc(l)}</span><small>${esc(s)}</small></button>`).join('')}</div>`;
    el.querySelectorAll('[data-id]').forEach((b) => b.addEventListener('click', () => schalterWahl(b.dataset.id, unter)));
}

async function schalterWahl(id, unter) {
    if (unter) {
        if (id === 'zurueck') return schalterMenu();
        if (id === 'karte') {
            const [ok, msg] = await srv('geschaeftKarte', unter.nr);
            toast(msg || (ok ? 'Karte ausgestellt.' : 'Nicht möglich.'), !ok);
            if (ok) await startNeu();
            return schalterMenu();
        }
        const an = id === 'einfrieren';
        if (an && !(await bestaetigen('Konto einfrieren?', `Alle Ein- und Ausgänge von <b>${esc(unter.name)}</b> werden gesperrt, bis ihr es wieder freigebt.`, 'Einfrieren'))) return;
        const [ok, msg] = await srv('orgEinfrieren', unter.nr, an);
        toast(msg || 'Nicht möglich.', !ok);
        await startNeu();
        return schalterMenu();
    }
    if (id === 'zu') return schliessen();
    if (id === 'uebersicht') return kartenZeigen('anmelden');
    if (id === 'pin') return kartenZeigen('pin');
    if (id === 'ersatz') {
        if (!(await bestaetigen('Ersatzkarte', `Deine bisherigen Karten für das Privatkonto werden gesperrt. Du bekommst eine neue Karte und einen Brief mit neuer PIN. Gebühr ${geld(25)}. Bitte Ausweis bereithalten.`, 'Ersatzkarte ausstellen'))) return;
        const [ok, msg] = await srv('ersatzkarte', 'privat');
        toast(msg || 'Nicht möglich.', !ok);
        if (ok) await startNeu();
        return;
    }
    if (id[0] === 'g') schalterMenu(S.start.geschaeft[Number(id.slice(1))]);
}

// ------------------------------------------------------------------ Karte wählen + PIN
function kartenZeigen(zweck) {
    S.zweck = zweck; S.wahl = null; S.pin = ''; S.pinSchritt = 0;
    zeige('#karten');
    zeichneKarten();
}
function pinText() {
    if (!S.wahl) return ['PIN eingeben', 'Wähle zuerst eine Karte'];
    if (S.zweck === 'pin') return [['Alte PIN', 'Neue PIN', 'Neue PIN wiederholen'][S.pinSchritt], 'PIN ändern'];
    return ['PIN eingeben', `Karte ···· ${S.wahl.nummer.slice(-4)}`];
}
function zeichneKarten(meldung, fehler) {
    const karten = S.start.karten || [];
    const [t1, t2] = pinText();
    $('#karten').innerHTML = `<div class="kopf"><div class="logo">FLEECA</div><div><div class="klein">${S.atm ? 'Geldautomat' : 'Schalter'}</div><h1 class="titel">Fleeca Bank</h1></div></div>
        <div><h2 class="titel">${S.zweck === 'pin' ? 'PIN ändern' : 'Karte wählen'}</h2>
            <div class="hinweis">${S.atm ? 'Steck eine Karte ein. Jedes Konto hat seine eigene PIN.' : 'Nur deine Karten dieser Bank. Jedes Konto hat seine eigene PIN.'}</div>
            ${karten.length ? `<div class="kartenraster">${karten.map((k, i) => `<button class="kartenwahl ${S.wahl === k ? 'an' : ''}" data-k="${i}" ${k.status === 'gesperrt' ? 'disabled' : ''}>${karteHtml(k)}
                <div class="fuss">${k.typ === 'firma' ? 'Firmenkonto' : 'Privatkonto'}<span>Konto ···· ${esc(k.kontoKurz)}</span></div></button>`).join('')}</div>`
            : `<div class="leer">Keine Bankkarte dabei. ${S.atm ? '' : 'Am Schalter gibt es eine Ersatzkarte (mit Ausweis).'}</div>`}
            ${S.atm ? '' : '<button class="knopf" style="margin-top:1.4em" data-zurueck>Zurück</button>'}</div>
        <div class="pinfeld ${S.wahl ? '' : 'inaktiv'}"><div class="klein">${esc(t1)}</div><div class="status ${fehler ? 'fehler' : ''}">${esc(meldung || t2)}</div>
            <div class="pinboxen">${[0, 1, 2, 3].map((i) => `<i class="${i === S.pin.length ? 'an' : ''}">${i < S.pin.length ? '•' : ''}</i>`).join('')}</div>
            <div class="tipp">Tippe die vierstellige PIN</div>
            <div class="tasten">${['1', '2', '3', '4', '5', '6', '7', '8', '9', '⌫', '0', 'OK'].map((z) => `<button data-z="${z}" class="${z === 'OK' ? 'ok' : ''}">${z}</button>`).join('')}</div></div>`;
    $('#karten').querySelectorAll('[data-k]').forEach((b) => b.addEventListener('click', () => { S.wahl = karten[Number(b.dataset.k)]; S.pin = ''; S.pinSchritt = 0; zeichneKarten(); }));
    $('#karten').querySelectorAll('[data-z]').forEach((b) => b.addEventListener('click', () => pinTaste(b.dataset.z)));
    const z = $('#karten [data-zurueck]'); if (z) z.onclick = () => schalterMenu();
}
async function pinTaste(z) {
    if (!S.wahl) return;
    if (z === '⌫') { S.pin = S.pin.slice(0, -1); return zeichneKarten(); }
    if (z !== 'OK') { if (S.pin.length < 4) S.pin += z; zeichneKarten(); if (S.pin.length < 4) return; }
    if (S.pin.length !== 4) return;
    if (S.zweck === 'pin') {
        if (S.pinSchritt === 0) { S.pinAlt = S.pin; S.pin = ''; S.pinSchritt = 1; return zeichneKarten(); }
        if (S.pinSchritt === 1) { S.pinNeu = S.pin; S.pin = ''; S.pinSchritt = 2; return zeichneKarten(); }
        if (S.pin !== S.pinNeu) { S.pin = ''; S.pinSchritt = 1; return zeichneKarten('Die PINs stimmen nicht überein.', true); }
        const [ok, msg] = await srv('pinAendern', S.wahl.slot, S.pinAlt, S.pinNeu);
        S.pin = ''; S.pinSchritt = 0;
        if (!ok) { await startNeu(); S.wahl = null; return zeichneKarten(msg, true); }
        toast(msg || 'PIN geändert.');
        return schalterMenu();
    }
    const [ok, msg] = await srv('anmelden', S.wahl.slot, S.pin);
    S.pin = '';
    if (!ok) { await startNeu(); if (S.wahl) S.wahl = S.start.karten.find((k) => k.id === S.wahl.id && k.status !== 'gesperrt') || null; return zeichneKarten(msg, true); }
    if (S.atm) return atmZeigen();
    S.seite = 'uebersicht';
    bankingLaden();
}

// ------------------------------------------------------------------ Online-Banking
async function bankingLaden() {
    const [d, grund] = await srv('daten');
    if (!d) { toast(grund || 'Sitzung beendet.', true); return S.atm ? schliessen() : schalterMenu(); }
    S.daten = d;
    if (S.atm) return atmZeichnen();
    zeige('#banking');
    zeichneBanking();
    clearInterval(S.uhr);
    S.uhr = setInterval(() => {
        const a = S.daten && S.daten.auszahlung; if (!a) return;
        a.naechste = a.naechste > 0 ? a.naechste - 1 : a.intervall;
        const z = $('#ausz-zeit'); if (z) z.textContent = zeitText(a.naechste);
        const b = $('#ausz-balken'); if (b) b.style.width = `${(1 - a.naechste / a.intervall) * 100}%`;
    }, 1000);
}
const zeitText = (s) => `${Math.floor(s / 86400)} T ${String(Math.floor(s % 86400 / 3600)).padStart(2, '0')}:${String(Math.floor(s % 3600 / 60)).padStart(2, '0')}:${String(s % 60).padStart(2, '0')}`;

const SEITEN = {
    uebersicht: ['Übersicht', 'Dein Konto auf einen Blick'], zahlungen: ['Zahlungen', 'Alle Buchungen und dein Zahlungsverlauf'],
    ueberweisen: ['Überweisung', 'Sende jederzeit sicher Geld an andere'], offen: ['Offene Zahlungen', 'Rechnungen, die noch auf dich warten'],
    finanzen: ['Finanzen', 'Kredite und Finanzierungen'], bonitaet: ['Bonität', 'So bewertet die Bank deine Zahlungsfähigkeit'], konten: ['Konten', 'Deine Konten und Karten'],
};

function zeichneBanking() {
    const d = S.daten; const k = d.konto;
    const offen = d.offene ? d.offene.anzahl : 0;
    const nav = (id, gruppe) => `<button class="nav ${S.seite === id ? 'an' : ''}" data-s="${id}">${ICON[id]}${esc(SEITEN[id][0] === 'Überweisung' ? 'Überweisen' : SEITEN[id][0])}${id === 'offen' && offen ? `<span class="zahl">${offen}</span>` : ''}</button>`;
    $('#seitenleiste').innerHTML = `<div class="marke"><div class="logo">FLEECA</div><div><b>FLEECA</b><small>ONLINE-BANKING</small></div></div>
        <div class="klein gruppe">Konto</div>${nav('uebersicht')}${nav('zahlungen')}${d.rechte.ueberweisen || d.eigen ? nav('ueberweisen') : ''}${d.offene ? nav('offen') : ''}
        ${d.kredite || d.bonitaet ? `<div class="klein gruppe">Finanzen</div>${d.kredite ? nav('finanzen') : ''}${d.bonitaet ? nav('bonitaet') : ''}` : ''}
        ${d.konten ? `<div class="klein gruppe">Karten</div>${nav('konten')}` : ''}
        <div class="aktiv"><div class="klein">Aktives Konto</div>${d.karte ? karteHtml(d.karte) : ''}
            <div class="chips">${k.gefroren ? '<span class="chip gelb">Eingefroren</span>' : '<span class="chip gruen">Aktiv</span>'}${d.karte ? `<span class="chip">Gültig bis ${esc(d.karte.gueltig)}</span>` : ''}</div>
            <button class="knopf" data-wechsel>${ICON.wechseln} Karte wechseln</button></div>`;
    $('#seitenleiste').querySelectorAll('[data-s]').forEach((b) => b.addEventListener('click', () => { S.seite = b.dataset.s; zeichneBanking(); }));
    $('#seitenleiste [data-wechsel]').onclick = async () => { await srv('abmelden'); await startNeu(); kartenZeigen('anmelden'); };
    const [t, sub] = SEITEN[S.seite];
    $('#kopf').innerHTML = `<div><h1 class="titel">${esc(t)}</h1><div class="sub">${esc(sub)}</div></div>
        <div class="rechts"><div class="wert"><div class="klein">Kontostand</div><b class="titel">${geld(k.saldo)}</b></div><div class="trenner"></div>
            <div class="wert"><div class="klein">Konto</div><span class="mono">${esc(k.nr)}</span></div>
            ${k.gefroren ? '<span class="chip gelb">Eingefroren</span>' : '<span class="chip gruen">Aktiv</span>'}<button class="x" data-zu>${ICON.x}</button></div>`;
    $('#kopf [data-zu]').onclick = schliessen;
    const banner = k.gefroren ? `<div class="banner">${ICON.schloss}<b>Eingefroren</b> Alle Ein- und Ausgänge dieses Kontos sind gesperrt. Eingefroren wurde es ${k.gefroren.von === 'mdt' ? 'über das MDT (Polizei)' : 'von der Organisation, der es gehört'}${k.gefroren.grund ? ` – ${esc(k.gefroren.grund)}` : ''}.</div>` : '';
    $('#seite').innerHTML = banner + ({ uebersicht, zahlungen, ueberweisen, offen: offenSeite, finanzen, bonitaet, konten })[S.seite]();
    ({ ueberweisen: ueberweisenBinden, zahlungen: zahlungenBinden, offen: offenBinden, finanzen: finanzenBinden, konten: kontenBinden, uebersicht: uebersichtBinden })[S.seite]?.();
}

function zeileHtml(b) {
    return `<div class="zeile"><span class="ico ${b.betrag > 0 ? 'gruen' : ''}">${katIcon(b.kat)}</span><div><b>${esc(b.titel)}</b><small>${datum(b.t)}</small></div>
        <span class="betrag ${b.betrag > 0 ? 'plus' : ''}">${geld(b.betrag, true)}</span></div>`;
}

function diagramm(punkte) {
    if (!punkte || punkte.length < 2) return '<div class="leer">Noch keine Buchungen.</div>';
    const W = 1000; const H = 300; const t0 = punkte[0].t; const t1 = punkte[punkte.length - 1].t || t0 + 1;
    const werte = punkte.map((p) => p.s); const min = Math.min(...werte); const max = Math.max(...werte); const sp = max - min || 1;
    const xy = punkte.map((p) => [((p.t - t0) / (t1 - t0 || 1)) * (W - 20) + 10, H - 20 - ((p.s - min) / sp) * (H - 50)]);
    const linie = xy.map(([x, y], i) => `${i ? 'L' : 'M'}${x.toFixed(1)},${y.toFixed(1)}`).join(' ');
    const achse = Array.from({ length: 8 }, (_, i) => datum(t0 + (t1 - t0) * i / 7, false));
    return `<svg viewBox="0 0 ${W} ${H}" preserveAspectRatio="none"><defs><linearGradient id="fl" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2fbf6b" stop-opacity="0.28"/><stop offset="1" stop-color="#2fbf6b" stop-opacity="0.02"/></linearGradient></defs>
        <path d="${linie} L${xy[xy.length - 1][0]},${H} L${xy[0][0]},${H} Z" fill="url(#fl)"/><path d="${linie}" fill="none" stroke="#2fbf6b" stroke-width="3"/>
        ${xy.map(([x, y]) => `<rect x="${x - 5}" y="${y - 5}" width="10" height="10" transform="rotate(45 ${x} ${y})" fill="#2fbf6b"/>`).join('')}</svg>
        <div class="achse">${achse.map((a) => `<span>${a}</span>`).join('')}</div>`;
}

const prozent = (a, b) => (b > 0 ? `${a >= b ? '+' : '−'}${Math.abs((a - b) / b * 100).toLocaleString('de-DE', { maximumFractionDigits: 1 })} % ggü. davor` : '');

function uebersicht() {
    const d = S.daten; const k = d.konto; const st = d.statistik; const a = d.auszahlung;
    const ein = d.buchungen.filter((b) => b.betrag > 0).slice(0, 3); const aus = d.buchungen.filter((b) => b.betrag < 0).slice(0, 3);
    return `<div class="raster r-oben">
        <div class="panel guthaben"><div class="klein" style="color:#fff">Aktuelles Guthaben</div><div class="betrag titel">${geld(k.saldo)}</div>
            <div class="fluss">${geld(st.ein, true)} rein <span></span> ${geld(-st.aus)} raus <span>letzte 30 Tage</span></div>
            <div class="knoepfe">${d.rechte.ueberweisen ? `<button class="knopf weiss" data-geh="ueberweisen">${ICON.ueberweisen} Überweisen</button>` : ''}<button class="knopf dunkel" data-geh="zahlungen">Zahlungen</button></div></div>
        <div class="panel"><div class="klein">${ICON.uhr} Nächste Auszahlung</div>
            ${a && a.lohn > 0 && a.imDienst && !k.gefroren ? `<div class="zeitwert titel" id="ausz-zeit">${zeitText(a.naechste)}</div><div class="balken"><i id="ausz-balken" style="width:${(1 - a.naechste / a.intervall) * 100}%"></i></div>
                <div class="unterzeile">Heute verdient (${esc(a.job || 'Gehalt')})<b>${geld(a.heute)}</b></div>`
            : `<div class="zeitwert titel">—</div><div class="balken"><i style="width:0"></i></div><div class="unterzeile">${k.gefroren ? 'Konto eingefroren' : a ? (a.imDienst ? 'Keine Auszahlung eingerichtet' : 'Nicht im Dienst') : 'Firmenkonto'}<b>${geld(a ? a.heute : 0)}</b></div>`}</div>
        <div class="panel"><div class="klein">Kontostatus</div>
            <div class="status ${k.gefroren ? 'gelb' : ''}"><div class="schild">${k.gefroren ? ICON.schloss : ICON.schild}</div><div><b class="titel">${k.gefroren ? 'Eingefroren' : 'Aktiv'}</b><span>${k.gefroren ? 'Ein- und Ausgänge gesperrt' : 'Alles in Ordnung'}</span></div></div>
            <div class="paare"><div>Kontoart<b>${k.typ === 'firma' ? 'Firmenkonto' : 'Privatkonto'}</b></div><div>Inhaber<b>${esc(k.name)}</b></div></div></div></div>
    <div class="raster r-mitte" style="margin-top:1.2em">
        <div class="panel diagramm"><div class="klein">Kontostand-Verlauf <span class="rechts" style="text-transform:none;letter-spacing:0">Kontostand nach Buchungen</span></div>${diagramm(d.verlauf)}</div>
        <div class="panel kennzahl"><div class="klein">Einnahmen (30 Tage)</div><div><span class="gross titel">${geld(st.ein)}</span><span class="vgl plus">${prozent(st.ein, st.einVor)}</span></div>
            <div class="klein">Ausgaben (30 Tage)</div><div><span class="gross titel">${geld(st.aus)}</span><span class="vgl plus">${prozent(st.aus, st.ausVor)}</span></div><hr>
            <div class="klein">Statistik</div><div class="paare"><div>Ø Ausgabe<b>${geld(st.avgAus)}</b></div><div>Höchste Ausgabe<b>${geld(st.maxAus)}</b></div><div>Niedrigste Ausgabe<b>${geld(st.minAus)}</b></div>
            <div>Anzahl Ausgaben<b>${st.anzAus}</b></div><div>Anzahl Einnahmen<b>${st.anzEin}</b></div></div></div></div>
    <div class="raster r-unten" style="margin-top:1.2em">
        <div class="panel liste"><div class="klein">Eingänge <button class="link" data-geh="zahlungen">Alle anzeigen</button></div>${ein.map(zeileHtml).join('') || '<div class="leer">Keine Eingänge.</div>'}</div>
        <div class="panel liste"><div class="klein">Letzte Zahlungen <button class="link" data-geh="zahlungen">Alle anzeigen</button></div>${aus.map(zeileHtml).join('') || '<div class="leer">Keine Zahlungen.</div>'}</div>
        <div style="display:grid;gap:1.2em">
            ${d.offene ? `<div class="panel kachel" data-geh="offen"><div class="klein">Offene Zahlungen</div><div class="gross titel">${geld(d.offene.summe)}</div><small class="${d.offene.ueberfaellig ? 'rot' : ''}">${d.offene.ueberfaellig ? `${d.offene.ueberfaellig} überfällig` : 'Nichts überfällig'}</small></div>` : ''}
            ${d.kredite ? `<div class="panel kachel" data-geh="finanzen"><div class="klein">Finanzierungen</div><div class="gross titel">${geld(d.kredite.rest)}</div><small style="color:var(--text2)">${d.kredite.anzahl} laufend · Restschuld</small></div>` : ''}</div></div>`;
}
function uebersichtBinden() { $('#seite').querySelectorAll('[data-geh]').forEach((b) => b.addEventListener('click', () => { S.seite = b.dataset.geh; zeichneBanking(); })); }

function zahlungen() {
    const l = S.daten.buchungen;
    const zahl = {}; l.forEach((b) => { zahl[b.kat] = (zahl[b.kat] || 0) + 1; });
    const kats = ['Alle', ...Object.keys(zahl).sort((a, b) => zahl[b] - zahl[a])];
    const q = S.suche.toLowerCase();
    const sicht = l.filter((b) => (S.filter === 'Alle' || b.kat === S.filter) && (!q || `${b.titel} ${b.zweck || ''} ${b.gegen || ''}`.toLowerCase().includes(q)));
    return `<div class="filter">${kats.map((k) => `<button class="${S.filter === k ? 'an' : ''}" data-f="${esc(k)}">${esc(k)}<span>${k === 'Alle' ? l.length : zahl[k]}</span></button>`).join('')}</div>
        <div class="suche">${ICON.suche}<input id="suche" placeholder="Suchen" value="${esc(S.suche)}"></div>
        <table class="tabelle"><thead><tr><th></th><th>BUCHUNG</th><th>KATEGORIE</th><th>DATUM</th><th>BETRAG</th></tr></thead><tbody>
        ${sicht.map((b) => `<tr><td style="width:3.4em"><span class="ico ${b.betrag > 0 ? 'gruen' : ''}">${katIcon(b.kat)}</span></td><td><b>${esc(b.titel)}</b>${b.zweck ? `<small>${esc(b.zweck)}</small>` : ''}</td>
            <td>${esc(b.kat)}</td><td>${datum(b.t)}</td><td class="${b.betrag > 0 ? 'plus' : ''}">${geld(b.betrag, true)}</td></tr>`).join('') || '<tr><td colspan="5" class="leer" style="text-align:center">Keine Buchungen.</td></tr>'}
        </tbody></table>`;
}
function zahlungenBinden() {
    $('#seite').querySelectorAll('[data-f]').forEach((b) => b.addEventListener('click', () => { S.filter = b.dataset.f; zeichneBanking(); }));
    const i = $('#suche'); i.addEventListener('input', () => { S.suche = i.value; const p = i.selectionStart; zeichneBanking(); const n = $('#suche'); n.focus(); n.setSelectionRange(p, p); });
}

function ueberweisen() {
    const d = S.daten; const u = S.ueb; const k = d.konto;
    const betrag = Math.floor(Number(u.betrag) || 0);
    const bereit = d.rechte.ueberweisen && u.empf && !u.empf.gefroren && betrag > 0 && betrag <= k.saldo;
    const status = !d.rechte.ueberweisen ? (k.gefroren ? 'Konto eingefroren' : 'Hier nicht möglich') : !u.empf ? 'Kontonummer eingeben' : u.empf.gefroren ? 'Empfängerkonto eingefroren' : betrag < 1 ? 'Betrag eingeben' : betrag > k.saldo ? 'Nicht genug Guthaben' : 'Alles bereit';
    return `<div class="raster r-ueb"><div class="panel">
        <div class="feld"><label class="klein">Von Konto</label><div class="vonkonto"><div class="logo">FLEECA</div><div><b>${k.typ === 'firma' ? esc(k.name) : 'Privatkonto'} · Fleeca</b><small class="mono">${esc(k.nr)}</small></div>
            <div class="rechts"><small>Verfügbares Guthaben</small><b class="titel" style="font-size:1.5em">${geld(k.saldo)}</b></div></div></div>
        <div class="feld"><label class="klein">An Konto</label><input class="eingabe mono" id="u-nr" placeholder="0000 0000 0000" value="${esc(u.nr)}" maxlength="14">
            <div class="empfaenger">${u.empf ? `<span class="initialen">${esc((u.empf.name || '?').split(' ').map((w) => w[0]).join('').slice(0, 2).toUpperCase())}</span><b>${esc(u.empf.name)}</b><span class="chip gruen">Fleeca Bank</span>${u.empf.gefroren ? '<span class="chip gelb">eingefroren</span>' : ''}`
                : u.nr.replace(/\D/g, '').length === 12 ? '<span style="color:var(--rot)">Konto nicht gefunden</span>' : ''}</div>
            ${(d.zuletzt || []).length ? `<div class="zuletzt">Zuletzt ${d.zuletzt.map((z) => `<button data-nr="${esc(z.nr)}">${esc(z.name || z.nr)}</button>`).join('')}</div>` : ''}</div>
        <div class="feld"><label class="klein">Betrag</label><div class="betragfeld"><span>$</span><input class="eingabe" id="u-betrag" inputmode="numeric" value="${esc(u.betrag)}" placeholder="0"></div>
            <div class="schnell">${d.schnell.map((v) => `<button data-b="${v}">${geld(v)}</button>`).join('')}</div></div>
        <div class="feld"><label class="klein">Verwendungszweck <span id="u-zahl">${u.zweck.length} / 120</span></label><textarea class="eingabe" id="u-zweck" maxlength="120">${esc(u.zweck)}</textarea></div></div>
    <div class="panel beleg"><div class="klein">Beleg</div><div class="paare"><div>Empfänger<b>${esc(u.empf ? u.empf.name : '–')}</b></div><div>Bank<b>Fleeca Bank</b></div>
        <div>Konto<b class="mono">${esc(u.nr || '–')}</b></div><div>Betrag<b class="plus">${geld(betrag)}</b></div></div>
        <div class="danach"><span>Kontostand danach</span><b class="titel">${geld(k.saldo - betrag)}</b></div>
        <button class="knopf gruen" id="u-los" ${bereit ? '' : 'disabled'}>${ICON.pruefen} ${u.pruefen ? 'Jetzt verbindlich überweisen' : 'Überweisung prüfen'}</button>
        <div class="meldung ${u.fehler || !bereit ? 'fehler' : ''}">${esc(u.msg || status)}</div></div></div>`;
}
let empfTimer = 0;
function ueberweisenBinden() {
    const u = S.ueb;
    const nr = $('#u-nr');
    nr.addEventListener('input', () => {
        u.nr = nrFormat(nr.value); u.empf = null; u.pruefen = false; u.msg = '';
        clearTimeout(empfTimer);
        const roh = u.nr.replace(/\D/g, '');
        if (roh.length === 12) empfTimer = setTimeout(async () => { const [e] = await srv('empfaenger', roh); u.empf = e || null; neuZeichnen('#u-nr'); }, 250);
        neuZeichnen('#u-nr');
    });
    $('#u-betrag').addEventListener('input', (e) => { u.betrag = e.target.value.replace(/\D/g, '').slice(0, 9); u.pruefen = false; u.msg = ''; neuZeichnen('#u-betrag'); });
    $('#u-zweck').addEventListener('input', (e) => { u.zweck = e.target.value.slice(0, 120); $('#u-zahl').textContent = `${u.zweck.length} / 120`; });
    $('#seite').querySelectorAll('[data-b]').forEach((b) => b.addEventListener('click', () => { u.betrag = b.dataset.b; u.pruefen = false; zeichneBanking(); }));
    $('#seite').querySelectorAll('[data-nr]').forEach((b) => b.addEventListener('click', async () => { u.nr = b.dataset.nr; const [e] = await srv('empfaenger', u.nr.replace(/\D/g, '')); u.empf = e || null; zeichneBanking(); }));
    $('#u-los').addEventListener('click', async () => {
        if (!u.pruefen) { u.pruefen = true; u.msg = 'Bitte Angaben prüfen und bestätigen.'; return zeichneBanking(); }
        const [ok, msg] = await srv('ueberweisen', u.nr.replace(/\D/g, ''), Number(u.betrag), u.zweck);
        if (ok) { S.ueb = { nr: '', empf: null, betrag: '', zweck: '', pruefen: false, msg: '' }; toast(msg); return bankingLaden(); }
        u.pruefen = false; u.msg = msg || 'Fehlgeschlagen.'; u.fehler = true; zeichneBanking(); u.fehler = false;
    });
}
function neuZeichnen(fokus) {
    const el = $(fokus); const p = el ? el.selectionStart : 0;
    zeichneBanking();
    const n = $(fokus); if (n) { n.focus(); const pos = Math.min(p + (fokus === '#u-nr' && n.value.length > p && n.value[p - 1] === ' ' ? 1 : 0), n.value.length); n.setSelectionRange(pos, pos); }
}

function offenSeite() {
    const o = S.daten.offene;
    return `<div class="panel liste"><div class="klein">Offene Rechnungen · ${geld(o.summe)}</div>
        ${o.liste.map((r) => `<div class="zeile"><span class="ico">${KAT.Rechnung}</span><div><b>${esc(r.von)} – ${esc(r.grund)}</b><small>${datum(r.t)} · Rechnung #${r.id}${r.alt >= 7 ? ' · <span style="color:var(--rot)">überfällig</span>' : ''}</small></div>
            <span class="betrag">${geld(r.betrag)}</span><button class="knopf gruen" data-r="${r.id}" ${S.daten.konto.gefroren ? 'disabled' : ''}>Bezahlen</button></div>`).join('') || '<div class="leer">Keine offenen Rechnungen.</div>'}</div>`;
}
function offenBinden() {
    $('#seite').querySelectorAll('[data-r]').forEach((b) => b.addEventListener('click', async () => {
        const [ok, msg] = await srv('rechnungZahlen', Number(b.dataset.r));
        toast(msg || (ok ? 'Bezahlt.' : 'Nicht möglich.'), !ok); if (ok) bankingLaden();
    }));
}

const KSTATUS = { aktiv: 'läuft', pruefung: 'in Prüfung', inkasso: 'Inkasso', getilgt: 'getilgt', abgelehnt: 'abgelehnt', storniert: 'storniert', ausgefallen: 'ausgefallen' };
function finanzen() {
    const kr = S.daten.kredite; const r = S.daten.rechte; const kd = S.kredit;
    return `<div class="panel"><div class="klein">Kredite · Restschuld ${geld(kr.rest)}</div>
        ${kr.liste.map((x) => `<div class="kredit"><div><b>${esc(x.zweck || 'Privatkredit')}</b><small>#${x.id} · seit ${datum(x.erstellt)}</small></div>
            <div><small>Betrag</small>${geld(x.betrag)}</div><div><small>Rate / Woche</small>${geld(x.rate)}</div><div><small>Rest</small>${geld(x.rest)}</div>
            <div><small>Status</small><span class="chip ${x.status === 'aktiv' ? 'gruen' : x.status === 'inkasso' ? 'rot' : ''}">${esc(KSTATUS[x.status] || x.status)}</span>${x.faellig && x.status === 'aktiv' ? `<small>nächste Rate ${datum(x.faellig)}</small>` : ''}</div>
            <div>${r.kredit && x.status === 'aktiv' ? `<button class="knopf" data-tilgen="${x.id}">Rest tilgen</button>` : ''}</div></div>`).join('') || '<div class="leer">Keine Kredite.</div>'}</div>
    <div class="panel" style="margin-top:1.2em"><div class="klein">Kredit beantragen</div>
        ${!r.kredit ? '<div class="leer">Kredite beantragst du persönlich am Bankschalter.</div>'
        : !kd ? '<div class="leer">Lade Bedingungen …</div>'
        : !kd.ok ? `<div class="leer">${esc(kd.meldung || 'Nicht verfügbar.')}</div>`
        : kd.rahmen <= 0 ? `<div class="leer">${esc(kd.grund || 'Derzeit kein Kreditrahmen.')}</div>`
        : `<p style="color:var(--text2);margin-bottom:1em">Dein Rahmen: <b style="color:var(--text)">${geld(kd.rahmen)}</b>${kd.bedingungen ? ` · Zins ${(kd.bedingungen.zinsProWoche * 100).toLocaleString('de-DE', { maximumFractionDigits: 2 })} % pro Woche · Laufzeit ${kd.bedingungen.laufzeit[0]}–${kd.bedingungen.laufzeit[1]} Wochen · ab ${geld(kd.bedingungen.minBetrag)}` : ''}</p>
           <div class="formular"><div><label class="klein">Betrag</label><input class="eingabe" id="k-betrag" inputmode="numeric" placeholder="5000"></div>
            <div><label class="klein">Wochen</label><input class="eingabe" id="k-wochen" inputmode="numeric" placeholder="8"></div>
            <div><label class="klein">Zweck</label><input class="eingabe" id="k-zweck" maxlength="120"></div><button class="knopf gruen" id="k-los">Beantragen</button></div>`}</div>`;
}
async function finanzenBinden() {
    const r = S.daten.rechte;
    $('#seite').querySelectorAll('[data-tilgen]').forEach((b) => b.addEventListener('click', async () => {
        if (!(await bestaetigen('Kredit tilgen?', 'Die Restschuld wird sofort vom Privatkonto abgebucht.', 'Tilgen'))) return;
        const res = await post('kredit', { aktion: 'tilgen', id: Number(b.dataset.tilgen) });
        toast(res && res.meldung || 'Fertig.', !(res && res.ok)); bankingLaden();
    }));
    const los = $('#k-los');
    if (los) los.onclick = async () => {
        const res = await post('kredit', { aktion: 'beantragen', betrag: Number($('#k-betrag').value), wochen: Number($('#k-wochen').value), zweck: $('#k-zweck').value });
        toast(res && res.meldung || 'Fertig.', !(res && res.ok)); S.kredit = null; bankingLaden();
    };
    if (r.kredit && !S.kredit) { S.kredit = (await post('kredit', { aktion: 'daten' })) || { ok: false }; if (S.seite === 'finanzen') zeichneBanking(); }
}

function bonitaet() {
    const b = S.daten.bonitaet; const anteil = b.punkte / 1000;
    const farbe = b.punkte >= 650 ? '#2fbf6b' : b.punkte >= 500 ? '#f5b941' : '#ff5b5b';
    const bogen = (a) => { const w = Math.PI * (1 - a); return `${100 + 80 * Math.cos(w)},${100 - 80 * Math.sin(w)}`; };
    return `<div class="raster r-mitte"><div class="panel"><div class="klein">Deine Bonität</div>
        <div class="skala"><svg viewBox="0 0 200 110"><path d="M20,100 A80,80 0 0 1 180,100" fill="none" stroke="#24262b" stroke-width="16" stroke-linecap="round"/>
            <path d="M20,100 A80,80 0 0 1 ${bogen(anteil)}" fill="none" stroke="${farbe}" stroke-width="16" stroke-linecap="round"/></svg>
            <div class="wert"><b class="titel">${b.punkte}</b><span style="color:${farbe};font-weight:700">${esc(b.stufe)}</span></div></div>
        <p style="color:var(--text2);text-align:center">von 1000 Punkten. Grundlage für Kreditrahmen und Konditionen.</p></div>
        <div class="panel"><div class="klein">Faktoren</div>${b.faktoren.map((f) => `<div class="faktor"><span>${esc(f.label)}</span><b class="${f.wert >= 0 ? 'plus' : ''}" style="${f.wert < 0 ? 'color:var(--rot)' : ''}">${f.wert >= 0 ? '+' : '−'}${Math.abs(f.wert)}</b></div>`).join('')}</div></div>`;
}

function konten() {
    const d = S.daten;
    return `<div class="panel">${d.konten.map((k) => `<div class="konto-zeile"><div><b style="font-size:1.2em">${esc(k.typ === 'firma' ? k.name : 'Privatkonto')}</b> ${k.aktiv ? '<span class="chip gruen">geöffnet</span>' : ''} ${k.gefroren ? `<span class="chip gelb">eingefroren${k.gefroren_von === 'mdt' ? ' (MDT)' : ''}</span>` : ''}
            <div class="mono" style="color:var(--text2);margin-top:0.3em">${esc(k.nr)} · ${geld(k.saldo)}</div>
            <div class="karten">${k.karten.map((c) => `<div class="minikarte ${c.status === 'gesperrt' ? 'gesperrt' : ''}"><i></i><div><b class="mono">···· ${esc(c.nummer.slice(-4))}</b><small style="display:block;color:var(--text3)">${esc(c.inhaber)} · ${c.status === 'gesperrt' ? `gesperrt${c.grund ? ` (${esc(c.grund)})` : ''}` : `bis ${esc(c.gueltig)}`}</small></div>
                ${c.status === 'aktiv' ? `<button class="knopf rot" data-sperren="${c.id}">Sperren</button>` : ''}</div>`).join('') || '<span style="color:var(--text3)">Keine Karten.</span>'}</div></div>
            <div style="display:flex;gap:0.5em;align-items:flex-start">${!k.aktiv && S.daten.quelle === 'app' ? `<button class="knopf" data-oeffnen="${esc(k.nr)}">Öffnen</button>` : ''}
                ${k.typ === 'firma' ? `<button class="knopf ${k.gefroren ? 'gruen' : 'rot'}" data-frieren="${esc(k.nr)}" data-an="${k.gefroren ? '' : '1'}" ${k.gefroren && k.gefroren_von === 'mdt' ? 'disabled' : ''}>${k.gefroren ? 'Freigeben' : 'Einfrieren'}</button>` : ''}</div></div>`).join('')}</div>`;
}
function kontenBinden() {
    const s = $('#seite');
    s.querySelectorAll('[data-sperren]').forEach((b) => b.addEventListener('click', async () => {
        if (!(await bestaetigen('Karte sperren?', 'Die Karte funktioniert danach nirgends mehr. Eine neue Karte gibt es am Schalter.', 'Sperren'))) return;
        const [ok, msg] = await srv('karteSperren', Number(b.dataset.sperren)); toast(msg || 'Fertig.', !ok); bankingLaden();
    }));
    s.querySelectorAll('[data-oeffnen]').forEach((b) => b.addEventListener('click', async () => {
        const [ok, msg] = await srv('kontoWechseln', b.dataset.oeffnen); if (!ok) return toast(msg || 'Nicht möglich.', true); S.seite = 'uebersicht'; bankingLaden();
    }));
    s.querySelectorAll('[data-frieren]').forEach((b) => b.addEventListener('click', async () => {
        const an = b.dataset.an === '1';
        if (an && !(await bestaetigen('Konto einfrieren?', 'Alle Ein- und Ausgänge werden gesperrt, bis ihr es wieder freigebt.', 'Einfrieren'))) return;
        const [ok, msg] = await srv('orgEinfrieren', b.dataset.frieren, an); toast(msg || 'Fertig.', !ok); bankingLaden();
    }));
}

// ------------------------------------------------------------------ Geldautomat
async function atmZeigen() { zeige('#atm'); await bankingLaden(); }
function atmZeichnen(meldung, fehler) {
    const d = S.daten; const k = d.konto;
    $('#atm').innerHTML = `<div class="automat"><div class="bildschirm">
        <div class="oben"><div style="display:flex;gap:0.8em;align-items:center"><div class="logo">FLEECA</div><div><b class="titel" style="font-size:1.6em">Geldautomat</b><div class="mono" style="color:var(--text2)">Konto ${esc(k.nr)}</div></div></div>
            <div class="saldo" style="text-align:right"><div class="klein">Verfügbar</div><b class="titel">${geld(k.saldo)}</b></div></div>
        ${k.gefroren ? `<div class="banner">${ICON.schloss}<b>Eingefroren</b> Auszahlung nicht möglich.</div>` : ''}
        <div class="klein">Auszahlung · Tageslimit noch ${geld(d.limit ? d.limit.rest : 0)}</div>
        <div class="betraege">${d.betraege.map((v) => `<button data-ab="${v}" ${d.rechte.bargeld ? '' : 'disabled'}>${geld(v)}</button>`).join('')}</div>
        <div class="reihe"><input class="eingabe" id="a-betrag" inputmode="numeric" placeholder="Anderer Betrag"><button class="knopf gruen" data-art="abheben">Abheben</button><button class="knopf" data-art="einzahlen">Einzahlen</button></div>
        <div class="auszug"><div class="klein" style="margin-bottom:0.4em">Letzte Buchungen</div>${d.buchungen.map((b) => `<div><span>${datum(b.t, false)} ${esc(b.titel.slice(0, 34))}</span><span>${geld(b.betrag, true)}</span></div>`).join('') || '<div>—</div>'}</div>
        <div style="margin-top:auto;padding-top:1em;min-height:1.6em;font-weight:600;color:${fehler ? 'var(--rot)' : 'var(--gruen)'}">${esc(meldung || '')}</div></div>
        <div class="fussleiste"><span style="color:var(--text3)">Fleeca · Karte ···· ${esc(d.karte ? d.karte.nummer.slice(-4) : '')}</span><button class="knopf" data-zu>Karte entnehmen</button></div><div class="schlitz"></div></div>`;
    const a = $('#atm');
    a.querySelectorAll('[data-ab]').forEach((b) => b.addEventListener('click', () => atmBuchen('abheben', Number(b.dataset.ab))));
    a.querySelectorAll('[data-art]').forEach((b) => b.addEventListener('click', () => atmBuchen(b.dataset.art, Number($('#a-betrag').value))));
    a.querySelector('[data-zu]').onclick = schliessen;
}
async function atmBuchen(art, betrag) {
    if (!(betrag > 0)) return atmZeichnen('Bitte einen Betrag eingeben.', true);
    const [ok, msg] = await srv('bargeld', art, betrag);
    if (!ok) return atmZeichnen(msg || 'Nicht möglich.', true);
    await bankingLaden();
    atmZeichnen(art === 'abheben' ? `${geld(betrag)} ausgezahlt – bitte Geld entnehmen.` : `${geld(betrag)} eingezahlt.`);
}

// ------------------------------------------------------------------ PIN-Brief
function brief(b) {
    zeige('#brief');
    $('#brief').innerHTML = `<div class="zettel"><h1>Fleeca Bank</h1><p><span>Inhaber:</span> ${esc(b.inhaber || '')}</p><p><span>Konto:</span> ${esc(b.konto || '')}</p><p><span>PIN:</span> ${esc(b.pin || '')}</p>
        <p class="wichtig">Karte liegt bei. PIN bitte am Bankschalter ändern!</p><div class="zu">Esc oder Klick: weglegen</div></div>`;
    $('#brief').onclick = schliessen;
}

// ------------------------------------------------------------------ Nachrichten und Tastatur
window.addEventListener('message', (e) => {
    const d = e.data || {};
    if (d.aktion === 'open') {
        S = { ...S, atm: d.atm, start: d.start, daten: null, seite: 'uebersicht', filter: 'Alle', suche: '', kredit: null, ueb: { nr: '', empf: null, betrag: '', zweck: '', pruefen: false, msg: '' } };
        if (d.atm) kartenZeigen('anmelden'); else schalterMenu();
    } else if (d.aktion === 'brief') brief(d.brief || {});
    else if (d.aktion === 'close') { clearInterval(S.uhr); zeige(null); }
});
document.addEventListener('keydown', (e) => {
    const auf = (s) => !$(s).classList.contains('aus');
    if (auf('#karten') && !e.target.matches('input, textarea')) {
        if (/^\d$/.test(e.key)) pinTaste(e.key);
        else if (e.key === 'Backspace') pinTaste('⌫');
        else if (e.key === 'Enter') pinTaste('OK');
        else if (e.key === 'Escape') S.atm ? schliessen() : schalterMenu();
        return;
    }
    if (e.key !== 'Escape') return;
    if (document.querySelector('.dialog')) return document.querySelector('.dialog [data-n]').click();
    if (auf('#schalter') || auf('#atm') || auf('#brief') || auf('#banking')) schliessen();
});
