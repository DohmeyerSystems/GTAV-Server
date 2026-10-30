// Werkstatt-App im Tablet: Übersicht, Diagnose, Aufträge, Teile bestellen, Lager, Rechnung.
// Logik, Fahrzeug und Rechte liegen in ds_mechaniker (Export TabletApi, Brücke „ws“ in client/dienst.lua).
'use strict';

const W = { basis: null, tab: 'uebersicht', daten: {}, cart: new Map(), art: 'lieferung', ziel: null, rechnungFuer: null };
const ws = async (name, daten = {}) => post('ws', { name, daten });

const WS_TABS = [
    ['uebersicht', 'Übersicht', '#8e8e93', '<path d="M4 4h7v7H4zm9 0h7v7h-7zM4 13h7v7H4zm9 0h7v7h-7z"/>'],
    ['diagnose', 'Fahrzeugdiagnose', '#34c759', '<path d="M3 11h4l2.5-6 4 13 2.5-7H21v2h-3.6l-3.9 10.5-4-13L8.4 13H3z"/>'],
    ['auftraege', 'Aufträge', '#ff9500', '<path d="M7 3h10v2h3v16H4V5h3zm2 0v3h6V3zm-1 8v2h8v-2zm0 4v2h5v-2z"/>'],
    ['teile', 'Teile bestellen', '#007aff', '<path d="M3 4h2.2l2.4 10.5h10.6L20.6 7H7.1L6.6 5H21l-2.9 11.5H6.1L3.6 6H3zm5 15a1.5 1.5 0 1 1 0 3 1.5 1.5 0 0 1 0-3zm9 0a1.5 1.5 0 1 1 0 3 1.5 1.5 0 0 1 0-3z"/>'],
    ['lager', 'Lagerbestand', '#af52de', '<path d="M3 8l9-5 9 5v13H3zm4 4v7h10v-7zm2 2h6v1H9zm0 2h6v1H9z"/>'],
    ['rechnung', 'Rechnung stellen', '#ff3b30', '<path d="M6 2h12v20l-3-2-3 2-3-2-3 2zm3 5v2h6V7zm0 4v2h6v-2zm0 4v2h4v-2z"/>'],
];
const wsStatus = (v) => (v >= 90 ? 'Sehr gut' : v >= 60 ? 'Gut' : v >= 25 ? 'Verschlissen – bald tauschen' : v > 0 ? 'Kritisch' : 'Defekt');
const wsFarbe = (v) => (v >= 60 ? 'var(--gruen)' : v >= 25 ? 'var(--gelb)' : 'var(--rot)');

async function wsBasis() { const b = await ws('basis'); if (b && b.name) W.basis = b; return W.basis; }

async function wsZeigen(tab) {
    W.tab = tab;
    W.daten[tab] = undefined;
    neuZeichnen();
    const lader = WS_LADEN[tab];
    if (lader) {
        const r = await lader();
        W.daten[tab] = r === undefined ? null : r;
        if (W.tab === tab && S.app && APPS[S.app] && APPS[S.app].ansicht === wsAnsicht) neuZeichnen();
    }
}

const WS_LADEN = {
    async uebersicht() { await wsBasis(); return true; },
    async diagnose() { return (await ws('diagnose')) || { fehler: 'Keine Verbindung.' }; },
    async auftraege() { const [a, b] = await Promise.all([ws('werkstattAuftraege'), ws('auftraege')]); return { werkstatt: liste(a && a.liste), rufe: liste(b && b.liste) }; },
    async teile() {
        const k = await ws('katalog');
        if (!k || !k.artikel) return { fehler: 'Katalog nicht verfügbar.' };
        W.cart.forEach((_, item) => { if (!k.artikel.find((a) => a.item === item)) W.cart.delete(item); });
        if (!W.ziel) W.ziel = k.hier || (liste(k.werkstaetten)[0] || {}).id || null;
        return k;
    },
    async lager() { const r = await ws('lager'); return liste(r && r.liste); },
    async rechnung() { return (await ws('rechnungDaten')) || { arbeiten: [], leute: [] }; },
};

// ------------------------------------------------------------------ Gerüst
function wsAnsicht() {
    const b = W.basis;
    if (!b) return { html: '<div class="inhalt"><div class="leer"><b>Werkstatt nicht verfügbar</b>Nur für Mitarbeiter der Werkstatt.</div></div>' };
    const nav = WS_TABS.map(([k, l, farbe, pfad]) => {
        const zahl = k === 'auftraege' ? b.auftraege : k === 'teile' ? b.bestellungen : 0;
        return `<button class="nav ${W.tab === k ? 'an' : ''}" data-act="wsTab" data-arg="${k}"><span class="ico-k" style="background:${farbe}">${SVG(pfad)}</span>${esc(l)}${zahl ? `<span class="zahl">${zahl}</span>` : ''}</button>`;
    }).join('');
    const tab = WS_TABS.find((t) => t[0] === W.tab) || WS_TABS[0];
    const rechts = W.tab === 'auftraege' ? '<button class="knopf" data-act="wsAuftragNeu">Auftrag anlegen</button>' : '';
    return {
        html: `<div class="seitenleiste"><h1>Werkstatt</h1>
            <div class="dt-ich"><div class="avatar klein">${initialen(b.name)}</div><div><b>${esc(b.name)}</b><small>${esc(b.rang || '')} · ${esc(b.werkstatt || 'Werkstatt')}</small></div></div>
            <button class="dt-dienst ${b.dienst ? 'an' : ''}" data-act="wsDienst"><i></i>${b.dienst ? 'Im Dienst' : 'Außer Dienst'}<span>${b.dienst ? 'beenden' : 'melden'}</span></button>
            <div style="margin-top:0.6em">${nav}</div></div>
        <div class="inhalt"><div class="kopf"><h1>${esc(tab[1])}</h1><div class="rechts">${rechts}</div></div>${(WS_VIEWS[W.tab] || WS_VIEWS.uebersicht)()}</div>`,
        nachher: WS_NACHHER[W.tab],
    };
}

// ------------------------------------------------------------------ Ansichten
const WS_VIEWS = {};
const WS_NACHHER = {};

WS_VIEWS.uebersicht = () => {
    const b = W.basis;
    const todo = [];
    if (!b.dienst) todo.push(['Nicht im Dienst', 'An der Stempeluhr oder links über „melden“.', null]);
    if (b.auftraege) todo.push([`${b.auftraege} offene Werkstatt-Aufträge`, 'Übernehmen, bearbeiten, Rechnung stellen.', 'auftraege']);
    if (b.bestellungen) todo.push([`${b.bestellungen} Bestellung unterwegs`, 'Status und Restzeit unter „Teile bestellen“.', 'teile']);
    todo.push(['Fahrzeug prüfen', 'Diagnosegerät anschließen und Verschleiß ablesen.', 'diagnose']);
    return `<div class="kacheln vier"><div class="kachel"><small>Firmenkonto</small><b>${geld(b.konto)}</b></div>
            <div class="kachel klick" data-act="wsTab" data-arg="auftraege"><small>Offene Aufträge</small><b>${b.auftraege || 0}</b></div>
            <div class="kachel klick" data-act="wsTab" data-arg="teile"><small>Bestellungen offen</small><b>${b.bestellungen || 0}</b></div>
            <div class="kachel"><small>Kollegen im Dienst</small><b>${liste(b.kollegen).length}</b></div></div>
        <div class="gruppe-titel">Zu tun</div>
        <div class="gruppe">${todo.map(([t, s, ziel]) => `<div class="reihe ${ziel ? 'klick' : ''}" ${ziel ? `data-act="wsTab" data-arg="${ziel}"` : ''}><div class="label">${esc(t)}<small>${esc(s)}</small></div>${ziel ? '<span class="pfeil">›</span>' : ''}</div>`).join('')}</div>
        <div class="gruppe-titel">Im Dienst</div>
        <div class="gruppe">${liste(b.kollegen).map((n) => `<div class="reihe"><div class="avatar klein">${initialen(n)}</div><div class="label">${esc(n)}<small>Mechaniker</small></div></div>`).join('') || '<div class="leer">Niemand im Dienst.</div>'}</div>`;
};

// ---------- Diagnose
function wsTeilKarte(p, elektro) {
    const aus = elektro && p.key === 'oel';
    const v = Math.round(p.wert);
    let bedarf = '';
    let knopf = `<button class="knopf grau" disabled>${esc(p.grund || 'In Ordnung')}</button>`;
    if (aus) knopf = '<button class="knopf grau" disabled>Nicht nötig</button>';
    else if (p.aktion) {
        bedarf = esc(p.aktion);
        knopf = `<button class="knopf" data-act="wsReparieren" data-arg="${esc(p.key)}" ${p.grund ? 'disabled' : ''}>${esc(p.grund || p.knopf || 'Arbeit beginnen')}</button>`;
    } else if (p.menge) {
        const fehlt = p.vorhanden < p.menge;
        bedarf = `Benötigt: <b>${p.menge}× ${esc(p.itemLabel)}</b> <span class="${fehlt ? 'dt-rot' : 'dt-gruen'}">(${fehlt ? `nur ${p.vorhanden}` : p.vorhanden} dabei)</span>${p.lager !== undefined ? ` · Lager: ${p.lager}` : ''}${p.ziel < 100 ? ` · unterwegs bis ${p.ziel} %` : ''}`;
        knopf = `<button class="knopf" data-act="wsReparieren" data-arg="${esc(p.key)}" ${p.grund ? 'disabled' : ''}>${esc(p.grund || 'Arbeit beginnen')}</button>`;
        if (fehlt) {
            const rest = p.menge - p.vorhanden;
            if ((p.lager || 0) >= rest) bedarf += '<br><span class="dt-gruen">Teile liegen im Lager – am Lagerregal entnehmen.</span>';
            else if (W.basis.darfBestellen) knopf += `<button class="knopf grau" data-act="wsBestellenFuer" data-arg="${esc(p.item)}|${rest - (p.lager || 0)}">Bestellen</button>`;
        }
    }
    const farbe = aus ? 'var(--text3)' : wsFarbe(v);
    return `<div class="ws-teil ${aus ? '' : v < 25 ? 'schlecht' : v < 60 ? 'mittel' : ''}">
        <div class="ws-teil-kopf"><div class="ws-ring" style="--p:${aus ? 0 : v};--c:${farbe}"><b>${aus ? '–' : p.aktion ? '!' : `${v}%`}</b></div>
            <div><b>${esc(p.label)}</b><small>${esc(aus ? 'Elektrofahrzeug' : p.zustand || wsStatus(v))}</small></div></div>
        <div class="ws-bedarf">${bedarf}</div><div class="ws-knoepfe">${knopf}</div></div>`;
}

WS_VIEWS.diagnose = () => {
    const d = W.daten.diagnose;
    if (d === undefined) return laedt();
    if (!d || d.keins || d.fehler) {
        return `<div class="leer"><div class="dt-puls" style="background:rgba(52,199,89,0.18)"></div><b>Kein Fahrzeug angeschlossen</b>
            Stell dich an ein Fahrzeug (höchstens 6 m) und schließe das Diagnosegerät an der OBD-Buchse an. Du brauchst das Gerät aus dem Spind.
            ${d && d.fehler ? `<div class="dt-rot" style="margin-top:0.6em">${esc(d.fehler)}</div>` : ''}
            <div style="margin-top:1.2em"><button class="knopf" data-act="wsVerbinden" ${W.basis.dienst ? '' : 'disabled'}>Fahrzeug in der Nähe anschließen</button></div></div>`;
    }
    const f = d.fahrzeug; const x = d.daten; const k = f.kraftstoff;
    const huGrund = !W.basis.darfHU ? 'erst ab Rang 2' : !x.werkstatt ? 'nur in der Werkstatt' : '';
    const pf = x.probefahrt;
    return `<div class="gruppe"><div class="reihe"><div class="label"><b style="font-size:1.25em">${esc(f.name)}</b>
            <small><span class="ws-kz">${esc(f.kennzeichen)}</span> · ${Math.round(x.km).toLocaleString('de-DE')} km</small></div>
            <span class="chip ${x.werkstatt ? 'gruen' : ''}">${x.werkstatt ? 'In der Werkstatt' : 'Unterwegs (mobil)'}</span>
            <span class="chip ${x.werkzeug ? 'gruen' : 'rot'}">${x.werkzeug ? 'Werkzeugkasten dabei' : 'Werkzeugkasten fehlt'}</span>
            ${k ? `<span class="chip ${k.warnung ? 'rot' : ''}" title="${esc(k.warnung || '')}">${esc(k.sorte)} · ${k.stand} %</span>` : ''}</div>
            <div class="reihe" style="gap:0.5em"><div class="label">${huGrund ? `<small>HU durchführen: ${esc(huGrund)}.</small>` : ''}</div>
                <button class="knopf grau" data-act="wsTrennen">Trennen</button><button class="knopf grau" data-act="wsProbefahrt">Probefahrt</button>
                <button class="knopf grau" data-act="wsHu" ${huGrund ? 'disabled' : ''}>HU durchführen</button><button class="knopf" data-act="wsDiagnoseAuftrag">Auftrag anlegen</button></div></div>
        <div class="ws-teile">${liste(x.teile).map((p) => wsTeilKarte(p, f.elektro)).join('')}</div>
        ${pf ? `<div class="gruppe-titel">Probefahrt-Protokoll · ${esc(pf.zeit)} · ${esc(pf.mechaniker)}</div>
            <div class="kacheln"><div class="kachel"><small>Strecke</small><b class="dt-mittel">${String(pf.km).replace('.', ',')} km</b></div><div class="kachel"><small>Höchstgeschw.</small><b class="dt-mittel">${pf.vmax} km/h</b></div>
                <div class="kachel"><small>Bremsweg aus 50 km/h</small><b class="dt-mittel">${String(pf.bremsweg).replace('.', ',')} m</b></div></div>
            <div class="gruppe" style="margin-top:0.8em">${liste(pf.befunde).map((b) => `<div class="reihe"><span class="dt-punkt dt-${b.stufe === 'gut' ? 'gruen' : b.stufe === 'warnung' ? 'gelb' : 'rot'}"></span><div class="label">${esc(b.text)}</div></div>`).join('')}</div>` : ''}`;
};

// ---------- Aufträge
WS_VIEWS.auftraege = () => {
    const d = W.daten.auftraege;
    if (d === undefined) return laedt();
    const stat = { offen: '', arbeit: 'blau', fertig: 'gruen' };
    return `<div class="gruppe-titel" style="margin-top:0.4em">Werkstatt-Aufträge</div>
        <div class="gruppe">${d.werkstatt.map((x) => `<div class="reihe"><div class="label"><b>#${x.id} ${esc(x.kunde)}</b>${x.kennzeichen ? ` <span class="ws-kz">${esc(x.kennzeichen)}</span>` : ''}
                <small>${[x.werkstatt, x.termin ? `Termin: ${x.termin}` : null, x.telefon ? `Tel. ${x.telefon}` : null, x.mechaniker ? `Mechaniker: ${x.mechaniker}` : `angelegt von ${x.ersteller}`, x.tage > 0 ? `seit ${x.tage} ${x.tage === 1 ? 'Tag' : 'Tagen'}` : null].filter(Boolean).map(esc).join(' · ')}</small>
                ${liste(x.arbeiten).length ? `<div class="ws-tags">${liste(x.arbeiten).map((t) => `<span class="chip">${esc(t)}</span>`).join('')}</div>` : ''}
                ${x.notiz ? `<small>„${esc(x.notiz)}“</small>` : ''}</div>
            <span class="chip ${stat[x.status] || ''}">${esc(x.statusText)}</span>
            ${x.status === 'offen' ? `<button class="knopf grau" data-act="wsStatus" data-arg="${x.id}|uebernehmen">Übernehmen</button>` : ''}
            ${x.status === 'offen' || x.status === 'arbeit' ? `<button class="knopf grau" data-act="wsStatus" data-arg="${x.id}|fertig">Fertig melden</button>` : ''}
            ${x.status === 'fertig' ? `<button class="knopf grau" data-act="wsRechnungFuer" data-arg="${esc(x.cid || '')}">Rechnung</button><button class="knopf" data-act="wsStatus" data-arg="${x.id}|abschliessen">Abschließen</button>` : ''}</div>`).join('')
            || '<div class="leer">Keine offenen Werkstatt-Aufträge. Kunde in der Halle oder am Telefon? Oben „Auftrag anlegen“.</div>'}</div>
        <div class="gruppe-titel">Pannenhilfe und Abschleppen</div>
        <div class="gruppe">${d.rufe.map((x) => `<div class="reihe"><div class="label"><b>#${x.id} ${x.art === 'abschleppen' ? 'Abschleppen' : 'Pannenhilfe'} – ${esc(x.name)}</b>
                <small>${[x.strasse || 'Unbekannt', x.text, `vor ${x.minuten} Min.`, x.telefon ? `Tel. ${x.telefon}` : null, x.mechaniker ? `übernommen: ${x.mechaniker}` : null].filter(Boolean).map(esc).join(' · ')}</small></div>
            <button class="knopf ${x.mechaniker ? 'grau' : ''}" data-act="wsRufAnnehmen" data-arg="${x.id}">${x.mechaniker ? 'Route setzen' : 'Annehmen'}</button>
            <button class="knopf grau" data-act="wsRufErledigt" data-arg="${x.id}">Erledigt</button></div>`).join('')
            || '<div class="leer">Keine offenen Rufe. Kunden rufen mit /pannenhilfe oder über das Radialmenü.</div>'}</div>`;
};

// ---------- Teile bestellen
WS_VIEWS.teile = () => {
    const k = W.daten.teile;
    if (k === undefined) return laedt();
    if (k.fehler) return `<div class="leer"><b>Nicht verfügbar</b>${esc(k.fehler)}</div>`;
    let teile = 0;
    const zeilen = [];
    W.cart.forEach((n, item) => {
        const a = k.artikel.find((x) => x.item === item); if (!a) return;
        teile += a.preis * n;
        zeilen.push(`<div class="reihe"><div class="label">${n}× ${esc(a.label)}</div><span class="wert betrag">${geld(a.preis * n)}</span></div>`);
    });
    const gebuehr = W.art === 'lieferung' && W.cart.size ? (k.gebuehr || 0) : 0;
    const summe = teile + gebuehr;
    const zuViele = W.cart.size > (k.maxPositionen || 10);
    const gesperrt = !k.darf || !W.cart.size || zuViele || summe > k.konto;
    const hinweisText = !k.darf ? 'Bestellen dürfen Gesellen und höher im Dienst.' : !W.cart.size ? 'Wähle mindestens ein Teil aus dem Katalog.'
        : zuViele ? `Höchstens ${k.maxPositionen} Positionen.` : summe > k.konto ? 'Das Firmenkonto reicht nicht.'
            : W.art === 'lieferung' ? 'Die Ware kommt ins Lager der gewählten Werkstatt; alle Mechaniker im Dienst werden benachrichtigt.' : 'Abholung beim Großhändler am Hafen – dort „Bestellung abholen“.';
    return `<div class="ws-zwei"><div>
            <div class="ws-katalog">${k.artikel.map((a) => { const n = W.cart.get(a.item) || 0; return `<div class="ws-artikel ${n ? 'an' : ''}"><b>${esc(a.label)}</b><small>${esc(a.beschreibung || '')}</small>
                <div class="ws-artikel-fuss"><span class="betrag">${geld(a.preis)}</span><span class="ws-stepper"><button data-act="wsMenge" data-arg="${esc(a.item)}|-1">−</button><b>${n}</b><button data-act="wsMenge" data-arg="${esc(a.item)}|1">+</button></span></div></div>`; }).join('')}</div>
            <div class="gruppe-titel">Bestellungen</div>
            <div class="gruppe">${liste(k.bestellungen).map((x) => `<div class="reihe"><div class="label"><b>#${x.id} · ${x.art === 'lieferung' ? `Lieferung → ${esc(x.ziel || 'Werkstatt')}` : 'Abholung'} · ${geld(x.summe)}</b><small>${esc(x.text)} · ${esc(x.name)}</small></div>
                <span class="chip ${x.status === 'geliefert' || x.status === 'abgeholt' ? 'gruen' : 'blau'}">${esc(x.statusText)}${x.restSek ? ` · noch ${Math.max(1, Math.ceil(x.restSek / 60))} Min.` : ''}</span></div>`).join('') || '<div class="leer">Noch keine Bestellungen.</div>'}</div></div>
        <div><div class="gruppe-titel" style="margin-top:0.4em">Warenkorb</div>
            <div class="gruppe">${zeilen.join('') || '<div class="reihe"><div class="label" style="color:var(--text2)">Noch nichts ausgewählt.</div></div>'}
                <div class="reihe ws-segment"><button class="${W.art === 'lieferung' ? 'an' : ''}" data-act="wsArt" data-arg="lieferung">Lieferung<small>${geld(k.gebuehr)} · ca. ${k.lieferMin} Min.</small></button>
                    <button class="${W.art === 'abholung' ? 'an' : ''}" data-act="wsArt" data-arg="abholung">Abholung<small>kostenlos · Hafen · ca. ${k.abholMin} Min.</small></button></div>
                ${W.art === 'lieferung' ? `<div class="reihe"><div class="label">Lieferadresse</div><select class="feld" id="ws-ziel" style="width:auto;text-align:right">${liste(k.werkstaetten).map((w) => `<option value="${esc(w.id)}" ${String(W.ziel) === String(w.id) ? 'selected' : ''}>${esc(w.label)}</option>`).join('')}</select></div>` : ''}
                <div class="reihe"><div class="label">Teile</div><span class="wert">${geld(teile)}</span></div>
                <div class="reihe"><div class="label">Liefergebühr</div><span class="wert">${geld(gebuehr)}</span></div>
                <div class="reihe"><div class="label"><b>Gesamt</b><small>Firmenkonto ${geld(k.konto)}</small></div><b class="betrag">${geld(summe)}</b></div>
                <div class="reihe"><button class="knopf" style="flex:1" data-act="wsBestellen" ${gesperrt ? 'disabled' : ''}>Teile bestellen${W.cart.size ? ` · ${geld(summe)}` : ''}</button></div></div>
            <div class="gruppe-fuss ${gesperrt && W.cart.size ? 'dt-rot' : ''}">${esc(hinweisText)}</div></div></div>`;
};
WS_NACHHER.teile = (f) => { const z = f.querySelector('#ws-ziel'); if (z) z.addEventListener('change', () => { W.ziel = z.value; }); };

// ---------- Lager
WS_VIEWS.lager = () => {
    const l = W.daten.lager;
    if (l === undefined) return laedt();
    return l.map((w) => `<div class="gruppe-titel">${esc(w.label)}${w.hier ? ' · du bist hier' : ''}</div>
        <div class="gruppe">${liste(w.liste).map((x) => `<div class="reihe"><div class="label">${esc(x.label)}<small>${x.teil ? 'Ersatzteil' : 'Sonstiges'}</small></div>
            ${x.teil && x.anzahl < 3 ? '<span class="chip rot">Knapp</span>' : ''}<b class="betrag">${x.anzahl}</b></div>`).join('') || '<div class="leer">Leer – unter „Teile bestellen“ nachbestellen.</div>'}</div>`).join('')
        || '<div class="leer">Kein Lager gefunden.</div>';
};

// ---------- Rechnung
WS_VIEWS.rechnung = () => {
    const d = W.daten.rechnung;
    if (d === undefined) return laedt();
    const summe = liste(d.arbeiten).reduce((s, a) => s + Number(a.betrag || 0), 0);
    const zusatz = liste(W.daten.rechnungExtra);
    const vorauswahl = W.rechnungFuer;
    const personen = [...liste(d.leute).map((p) => ({ id: String(p.id), name: p.name, an: vorauswahl && p.cid === vorauswahl })), ...zusatz.map((x) => ({ id: `cid:${x.cid}`, name: `${x.name} (Suche)`, an: true }))];
    const suche = liste(W.daten.sucheTreffer);
    return `<div class="gruppe-titel" style="margin-top:0.4em">Erfasste Arbeiten</div>
        <div class="gruppe">${liste(d.arbeiten).map((a) => `<div class="reihe"><div class="label">${esc(a.text)}</div><span class="wert betrag">${geld(a.betrag)}</span></div>`).join('') || '<div class="reihe"><div class="label" style="color:var(--text2)">Noch keine Arbeiten erfasst.</div></div>'}
            <div class="reihe"><div class="label"><b>Vorschlag</b></div><b class="betrag">${geld(summe)}</b></div></div>
        <div class="gruppe-titel">Rechnung</div>
        <div class="gruppe"><div class="reihe"><div class="label">Kunde</div><select class="feld" id="ws-re-an" style="width:auto;max-width:60%;text-align:right">
                <option value="">${personen.length ? 'Kunde wählen …' : 'Niemand in der Nähe – unten suchen'}</option>${personen.map((p) => `<option value="${esc(p.id)}" ${p.an ? 'selected' : ''}>${esc(p.name)}</option>`).join('')}</select></div>
            <div class="reihe"><input class="feld" id="ws-suche" maxlength="40" placeholder="Anderen Kunden suchen (Name, auch offline)" value="${esc(W.daten.sucheText || '')}"></div>
            ${suche.map((x) => `<div class="reihe"><div class="label">${esc(x.name)}<small>${x.online ? 'in der Stadt' : 'nicht in der Stadt – sieht die Rechnung beim nächsten Login'}</small></div><button class="link" data-act="wsKundeWaehlen" data-arg="${esc(x.cid)}">Auswählen</button></div>`).join('')}
            <div class="reihe"><div class="label">Betrag</div><input class="feld" id="ws-re-betrag" inputmode="numeric" style="width:8em;text-align:right" value="${summe > 0 ? summe : ''}"></div>
            <div class="reihe"><input class="feld" id="ws-re-grund" maxlength="250" placeholder="Leistung, z. B. Ölwechsel und Bremsen" value="${esc(liste(d.arbeiten).map((a) => a.text.split(' (')[0]).join(', ').slice(0, 250))}"></div>
            <div class="reihe"><div class="label"></div><button class="knopf" data-act="wsRechnungSenden" ${W.basis.dienst ? '' : 'disabled'}>Rechnung stellen</button></div></div>`;
};
let wsSucheTimer = 0;
WS_NACHHER.rechnung = (f) => {
    const i = f.querySelector('#ws-suche'); if (!i) return;
    if (W.daten.sucheText) { i.focus(); i.setSelectionRange(i.value.length, i.value.length); }
    i.addEventListener('input', () => {
        clearTimeout(wsSucheTimer);
        const text = i.value.trim(); W.daten.sucheText = i.value;
        wsSucheTimer = setTimeout(async () => {
            W.daten.sucheTreffer = text.length >= 2 ? liste(((await ws('spielerSuche', { text })) || {}).liste) : [];
            if (W.tab === 'rechnung') neuZeichnen();
        }, 350);
    });
};

// ------------------------------------------------------------------ Aktionen
const wsMeldung = (r, gut, schlecht) => { if (r && r.ok) banner(S.app, gut || 'Erledigt', r.message || ''); else hinweis('Nicht möglich', (r && r.message) || schlecht || 'Bitte erneut versuchen.'); };

async function wsAuftragFormular(vorgabe) {
    const d = (await ws('auftragDaten')) || {};
    const gewaehlt = new Set(vorgabe ? vorgabe.arbeiten : []);
    const halter = liste(d.leute).find((p) => p.halter);
    const r = await blatt('Auftrag anlegen', `<div class="gruppe">
            <div class="reihe"><div class="label">Kunde</div><select class="feld" data-feld="spieler" style="width:auto;max-width:65%;text-align:right">
                ${liste(d.leute).map((p) => `<option value="${p.id}" data-telefon="${esc(p.telefon || '')}" ${halter && halter.id === p.id ? 'selected' : ''}>${esc(p.name)}${p.selbst ? ' (ich selbst)' : p.halter ? ' (Halter, in der Nähe)' : ' (in der Nähe)'}</option>`).join('')}
                <option value="" ${halter ? '' : 'selected'}>Anderer Kunde (Name eintragen)</option></select></div>
            <div class="reihe"><input class="feld" data-feld="kunde" maxlength="40" placeholder="Name (nur bei anderem Kunden, z. B. Anruf)"></div>
            <div class="reihe"><input class="feld" data-feld="telefon" maxlength="30" placeholder="Telefon (optional)" value="${esc(halter ? halter.telefon || '' : '')}"></div>
            <div class="reihe"><div class="label">Kennzeichen</div><input class="feld" data-feld="kennzeichen" maxlength="8" value="${esc(d.kennzeichen || '')}" style="width:9em;text-align:right;font-family:'JetBrains Mono'"></div>
            <div class="reihe"><div class="label">Werkstatt</div><select class="feld" data-feld="werkstatt" style="width:auto;text-align:right">${liste(d.werkstaetten).map((w) => `<option value="${esc(w.id)}" ${d.hier === w.id ? 'selected' : ''}>${esc(w.label)}</option>`).join('')}</select></div>
            <div class="reihe"><input class="feld" data-feld="termin" maxlength="40" placeholder="Termin (optional), z. B. heute 20 Uhr"></div></div>
        <div class="gruppe-titel">Arbeiten</div>
        <div class="gruppe"><div class="reihe dt-vorlagen">${liste(d.teile).map((t) => `<button class="chip ws-check ${gewaehlt.has(t.key) ? 'an' : ''}" data-act="wsCheck" data-arg="${esc(t.key)}">${esc(t.label)}</button>`).join('')}</div>
            <input type="hidden" data-feld="arbeiten" value="${esc([...gewaehlt].join(','))}">
            <div class="reihe"><textarea class="feld" data-feld="notiz" maxlength="500" placeholder="Notiz (Befunde, Wünsche des Kunden)" style="min-height:4em">${esc(vorgabe ? vorgabe.notiz : '')}</textarea></div></div>`,
        [{ label: 'Auftrag anlegen' }]);
    if (r.wahl !== 0) return;
    const v = r.werte;
    const res = await ws('auftragAnlegen', { spieler: v.spieler ? Number(v.spieler) : null, kunde: v.kunde.trim(), telefon: v.telefon.trim(), kennzeichen: v.kennzeichen.trim(),
        werkstatt: v.werkstatt, termin: v.termin.trim(), arbeiten: v.arbeiten ? v.arbeiten.split(',') : [], notiz: v.notiz.trim() });
    wsMeldung(res, 'Auftrag angelegt', 'Auftrag konnte nicht angelegt werden. Eingaben prüfen.');
    if (res && res.ok) { W.tab = 'auftraege'; await wsBasis(); wsZeigen('auftraege'); }
}

Object.assign(aktionen, {
    wsTab(t) { wsZeigen(t); },
    async wsDienst() {
        if (W.basis.dienst && !(await dtFrage('Dienst beenden?', 'Reparieren, Bestellen und Rechnungen sind danach gesperrt.', 'Beenden', true))) return;
        const r = await ws('dienst');
        if (r) { if (r.ok) banner(S.app, r.msg || 'Erledigt', ''); else hinweis('Nicht möglich', r.msg || ''); }
        await wsBasis(); wsZeigen(W.tab);
    },
    async wsVerbinden() { await ws('verbinden'); },
    async wsTrennen() { await ws('trennen'); wsZeigen('diagnose'); },
    wsReparieren(key) { ws('reparieren', { key }); },
    wsProbefahrt() { ws('probefahrt'); },
    wsHu() { ws('hu'); },
    wsBestellenFuer(arg) {
        const [item, n] = String(arg).split('|');
        W.cart.set(item, Math.max(W.cart.get(item) || 0, Number(n) || 1));
        banner(S.app, 'In den Warenkorb gelegt', ''); wsZeigen('teile');
    },
    wsDiagnoseAuftrag() {
        const d = W.daten.diagnose; if (!d || !d.daten) return;
        const arbeiten = []; const befunde = [];
        liste(d.daten.teile).forEach((p) => {
            if (d.fahrzeug.elektro && p.key === 'oel') return;
            const v = Math.round(p.wert);
            if (!p.aktion && v >= 60) return;
            arbeiten.push(p.key);
            befunde.push(p.aktion ? `${p.label}: ${p.zustand || p.aktion}` : `${p.label} ${v} % (${p.zustand || wsStatus(v)})`);
        });
        liste(d.daten.probefahrt && d.daten.probefahrt.befunde).filter((b) => b.stufe !== 'gut').forEach((b) => befunde.push(`Probefahrt: ${b.text}`));
        const notiz = befunde.length ? `Diagnose ${Math.round(d.daten.km).toLocaleString('de-DE')} km: ${befunde.join('; ')}` : '';
        wsAuftragFormular({ arbeiten, notiz: notiz.slice(0, 500) });
    },
    wsAuftragNeu() { wsAuftragFormular(null); },
    wsCheck(key, el) {
        el.classList.toggle('an');
        const feld = el.closest('.blatt').querySelector('[data-feld="arbeiten"]');
        const l = new Set(feld.value ? feld.value.split(',') : []);
        if (el.classList.contains('an')) l.add(key); else l.delete(key);
        feld.value = [...l].join(',');
    },
    async wsStatus(arg) {
        const [id, aktion] = String(arg).split('|');
        if (aktion === 'abschliessen' && !(await dtFrage('Auftrag abschließen?', `Auftrag #${id} wird geschlossen.`, 'Abschließen'))) return;
        wsMeldung(await ws('auftragStatus', { id: Number(id), aktion }), 'Status geändert', 'Status konnte nicht geändert werden.');
        await wsBasis(); wsZeigen('auftraege');
    },
    wsRechnungFuer(cid) { W.rechnungFuer = cid || null; wsZeigen('rechnung'); },
    async wsRufAnnehmen(id) { wsMeldung(await ws('annehmen', { id: Number(id) }), 'Ruf angenommen'); wsZeigen('auftraege'); },
    async wsRufErledigt(id) {
        if (!(await dtFrage('Ruf erledigt?', `Ruf #${id} wird abgeschlossen.`, 'Erledigt'))) return;
        wsMeldung(await ws('erledigt', { id: Number(id) }), 'Ruf erledigt'); wsZeigen('auftraege');
    },
    wsMenge(arg) {
        const [item, d] = String(arg).split('|');
        const max = (W.daten.teile && W.daten.teile.maxMenge) || 50;
        const n = Math.max(0, Math.min(max, (W.cart.get(item) || 0) + Number(d)));
        if (n) W.cart.set(item, n); else W.cart.delete(item);
        neuZeichnen();
    },
    wsArt(a) { W.art = a; neuZeichnen(); },
    async wsBestellen() {
        const k = W.daten.teile; if (!k) return;
        const posten = []; let summe = W.art === 'lieferung' ? (k.gebuehr || 0) : 0;
        W.cart.forEach((anzahl, item) => { posten.push({ item, anzahl }); const a = k.artikel.find((x) => x.item === item); summe += a ? a.preis * anzahl : 0; });
        const ziel = liste(k.werkstaetten).find((w) => String(w.id) === String(W.ziel));
        const wohin = W.art === 'lieferung' ? `Lieferung nach ${ziel ? ziel.label : 'Werkstatt'}` : 'Abholung am Großhandel';
        if (!(await dtFrage('Bestellung aufgeben?', `${posten.length} Position(en) für ${geld(summe)} vom Firmenkonto · ${wohin}.`, 'Bestellen'))) return;
        const r = await ws('bestellen', { posten, art: W.art, ziel: W.ziel });
        wsMeldung(r, 'Bestellt', 'Bestellung fehlgeschlagen.');
        if (r && r.ok) W.cart.clear();
        await wsBasis(); wsZeigen('teile');
    },
    wsKundeWaehlen(cid) {
        const x = liste(W.daten.sucheTreffer).find((t) => t.cid === cid); if (!x) return;
        W.daten.rechnungExtra = [x]; W.daten.sucheTreffer = []; W.daten.sucheText = '';
        neuZeichnen();
    },
    async wsRechnungSenden() {
        const t = $('#ws-re-an').value;
        if (!t) return hinweis('Kunde fehlt', 'Bitte zuerst einen Kunden wählen oder suchen.');
        const amount = parseInt(String($('#ws-re-betrag').value).replace(/\D/g, ''), 10) || 0;
        if (amount < 1) return hinweis('Betrag fehlt', 'Bitte einen Betrag eingeben.');
        const grund = $('#ws-re-grund').value.trim();
        const kunde = $('#ws-re-an').selectedOptions[0].textContent.replace(/ \(Suche\)$/, '');
        if (!(await dtFrage('Rechnung senden?', `${geld(amount)} an ${kunde}${grund ? ` für „${grund}“` : ''}.`, 'Senden'))) return;
        const r = await ws('rechnung', { target: /^\d+$/.test(t) ? Number(t) : t, amount, reason: grund });
        wsMeldung(r, 'Rechnung gestellt', 'Rechnung konnte nicht gesendet werden.');
        if (r && r.ok) { W.rechnungFuer = null; W.daten.rechnungExtra = []; wsZeigen('rechnung'); }
    },
});

// ------------------------------------------------------------------ App-Definition
function werkstattApp(a) {
    return {
        name: a.name, klasse: `t-${a.icon}`, icon: JOB_ICON[a.icon] || JOB_ICON.werkstatt,
        badge: () => (W.basis ? (W.basis.auftraege || 0) : 0),
        async start(p) {
            W.basis = null; W.daten = {}; W.rechnungFuer = null;
            await wsBasis();
            W.tab = WS_TABS.some((t) => t[0] === p.tab) ? p.tab : 'uebersicht';
            wsZeigen(W.tab);
        },
        ansicht: wsAnsicht,
    };
}
