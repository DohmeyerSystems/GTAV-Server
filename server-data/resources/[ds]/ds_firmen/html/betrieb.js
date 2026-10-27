// Betrieb (Phase 5): Lager (Artikel, Journal, Inventur), Einkauf (Großhandel, andere Firmen, Bestellungen), Standorte/Filialen, Fuhrpark.
// Nutzt Helfer aus app.js/kontor.js (api, esc, geld, liste, recht, buero, blatt, frage, ausfuehren, chip, leer, schluessel …).
'use strict';

const B = { standort: null, lager: null, journalSeite: 0, einkaufSicht: 'grosshandel', einkauf: null, korb: null, suche: '', fuhrpark: null, standorte: null };

Object.assign(I, {
    lager: '<path d="M3 9 12 4l9 5v11H3z"/><path d="M7 20v-7h10v7M7 16h10"/>',
    einkauf: '<path d="M3 4h2l2.4 11h11L21 8H6.2"/><circle cx="9" cy="19" r="1.5"/><circle cx="17" cy="19" r="1.5"/>',
    standorte: '<path d="M12 21s-7-6.2-7-11.5a7 7 0 0 1 14 0C19 14.8 12 21 12 21z"/><circle cx="12" cy="9.5" r="2.5"/>',
    betriebe: '<path d="M14.7 6.3a4 4 0 0 0-5.4 5.4L3 18l3 3 6.3-6.3a4 4 0 0 0 5.4-5.4l-2.5 2.5-2.4-.6-.6-2.4z"/>',
    fuhrpark: '<path d="M5 16V11l2-5h10l2 5v5M3 16h18v3H3zM7 11h10"/><circle cx="7.5" cy="16" r="1.4"/><circle cx="16.5" cy="16" r="1.4"/>',
});

const flaecheName = (fl, id) => (liste(fl).find((x) => x.id === id) || {}).name || '–';
const flaechenAuswahl = (id, fl, gewaehlt, mitAlle) => `<select id="${id}" style="max-width:260px">${mitAlle ? '<option value="">Alle Flächen</option>' : ''}${liste(fl).map((x) =>
    `<option value="${x.id}" ${x.id === gewaehlt ? 'selected' : ''}>${esc(x.name)}${x.hauptsitz ? ' (Hauptsitz)' : ''}</option>`).join('')}</select>`;
const ART = { einkauf: 'Großhandel', verkauf: 'Verkauf', einlage: 'Eingelagert', entnahme: 'Entnommen', lieferung: 'Geliefert', wareneingang: 'Wareneingang',
    inventur: 'Inventur', anfangsbestand: 'Anfangsbestand', rueckgabe: 'Rückgabe', versand: 'Versand (Spedition)' };

// ---------------------------------------------------------------- Lager
async function vLager() {
    const r = await api('lager.daten', { standort: B.standort });
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    const d = B.lager = r.daten;
    const fl = liste(d.flaechen);
    if (!fl.length) return '<div class="card"><div class="hint">Ohne Gewerbefläche gibt es kein Lager. Eine Fläche kaufst du unter „Standorte“.</div></div>';
    const l = liste(d.artikel);
    const unter = l.filter((a) => a.unter).length;
    const bearbeiten = buero() && recht('lager.verwalten');
    const journal = buero() ? await lagerJournalHtml() : '';
    return `<div class="zeile">${flaechenAuswahl('l-flaeche', fl, d.standort, true)}
            ${unter ? chip(`${unter} unter Mindestbestand`, 'warn') : ''}
            <span style="flex:1"></span>
            ${buero() && recht('lager.inventur') ? `<button class="ghost" id="l-inventur" ${d.standort ? '' : 'disabled title="Erst eine Fläche wählen"'}>Inventur</button>` : ''}
            ${bearbeiten ? '<button class="primary" id="l-neu">Artikel anlegen</button>' : ''}</div>
        <table class="tabelle"><thead><tr><th>Artikel</th><th class="r">Lager</th><th class="r">Regal</th><th class="r">Gesamt</th><th class="r">Mindest</th>
            <th class="r">Ladenpreis</th><th class="r">Firmenpreis</th><th class="r">EK</th><th></th></tr></thead><tbody>
        ${l.length ? l.map((a) => `<tr><td>${esc(a.label)}${a.unter ? ` ${chip('nachbestellen', 'warn')}` : ''}<div class="hint mono">${esc(a.item)}</div></td>
            <td class="r mono">${a.lager}</td><td class="r mono">${a.regal}</td><td class="r mono">${a.gesamt}</td><td class="r mono hint">${a.mindest || '–'}</td>
            <td class="r mono">${a.vk ? geld(a.vk) : '–'}${a.karte ? `<div>${chip('Speisekarte', 'akzent')}</div>` : ''}</td><td class="r mono">${a.b2b ? geld(a.b2b) : '–'}</td><td class="r mono hint">${a.ek ? geld(a.ek) : '–'}</td>
            <td><div class="aktionen">${bearbeiten ? `<button class="ghost klein" data-l-artikel="${esc(a.item)}">Bearbeiten</button>` : ''}</div></td></tr>`).join('')
        : leer('Noch keine Ware und keine Artikel.', 9)}</tbody></table>
        <div class="hint">Ladenpreis = Selbstbedienung am Tresen (alle Flächen). Firmenpreis = Angebot für andere Firmen (Einkauf bei Firmen). EK = letzter Einkaufspreis je Stück.</div>
        ${journal ? `<div id="l-journal">${journal}</div>` : ''}`;
}

async function lagerJournalHtml() {
    const r = await api('lager.journal', { seite: B.journalSeite, standort: B.standort });
    if (!r.ok) return '';
    const l = liste(r.daten.eintraege);
    return `<h2>Lagerbewegungen</h2>
        <table class="tabelle"><thead><tr><th>Wann</th><th>Fläche</th><th>Artikel</th><th>Art</th><th>Wer / Bezug</th><th class="r">Menge</th></tr></thead><tbody>
        ${l.length ? l.map((x) => `<tr><td class="mono hint">${datumZeit(x.zeit)}</td><td class="hint">${esc(x.flaeche)}</td><td>${esc(x.label)}</td><td>${esc(ART[x.art] || x.art)}</td>
            <td class="hint">${esc(x.akteur_name || '–')}${x.ref ? `<div>${esc(x.ref)}</div>` : ''}</td>
            <td class="r mono" style="color:var(${x.menge > 0 ? '--success' : x.menge < 0 ? '--danger' : '--ink-muted'})">${x.menge > 0 ? '+' : ''}${x.menge}</td></tr>`).join('') : leer('Noch keine Bewegungen.', 6)}
        </tbody></table>
        <div class="zeile"><button class="ghost klein" data-lj="-1" ${B.journalSeite > 0 ? '' : 'disabled'}>Neuere</button><span class="hint">Seite ${B.journalSeite + 1}</span><button class="ghost klein" data-lj="1" ${r.daten.mehr ? '' : 'disabled'}>Ältere</button></div>`;
}

function artikelFormular(a) {
    const neu = !a;
    const vorschlaege = liste(B.lager && B.lager.vorschlaege);
    const preise = recht('preise.setzen');
    blatt(`<h3>${neu ? 'Artikel anlegen' : esc(a.label)}</h3>
        ${neu ? `<label class="feld"><span>Artikel</span><select id="la-item">${vorschlaege.map((v) => `<option value="${esc(v.item)}">${esc(v.label)}</option>`).join('')}<option value="">Anderer (Name eintippen) …</option></select></label>
            <label class="feld" id="la-frei-feld" ${vorschlaege.length ? 'hidden' : ''}><span>Interner Name (ox_inventory, z. B. „burger“)</span><input type="text" id="la-frei" maxlength="60"></label>` : ''}
        <div class="grid g3">
            <label class="feld"><span>Ladenpreis ($, 0 = nicht im Regal)</span><input type="number" id="la-vk" min="0" value="${a && a.vk ? a.vk : 0}" ${preise ? '' : 'disabled'}></label>
            <label class="feld"><span>Firmenpreis ($, 0 = nicht für Firmen)</span><input type="number" id="la-b2b" min="0" value="${a && a.b2b ? a.b2b : 0}" ${preise ? '' : 'disabled'}></label>
            <label class="feld"><span>Mindestbestand (Stück)</span><input type="number" id="la-mindest" min="0" value="${a ? a.mindest : 0}"></label>
        </div>
        ${B.lager && B.lager.gastro ? `<div class="zeile"><label class="check"><input type="checkbox" id="la-karte" ${a && a.karte ? 'checked' : ''} ${preise ? '' : 'disabled'}>Auf der Speisekarte (Preis = Ladenpreis)</label>
            <select id="la-kat" style="max-width:200px" ${preise ? '' : 'disabled'}>${liste(B.lager.gastro).map((k) => `<option value="${k.key}" ${a && a.kategorie === k.key ? 'selected' : ''}>${esc(k.label)}</option>`).join('')}</select></div>` : ''}
        ${preise ? '' : '<div class="hint">Preise ändern darf nur, wer „Verkaufspreise festlegen“ hat.</div>'}
        <div class="knoepfe"><button class="ghost" data-a="0">Abbrechen</button><button class="primary" id="la-speichern" data-item="${a ? esc(a.item) : ''}">Speichern</button></div>`);
}

function inventurBlatt(d) {
    blatt(`<h3>Inventur ${esc(d.flaeche)}</h3>
        <div class="hint">${d.erste ? 'Erste Inventur dieser Fläche: Der gezählte Bestand ist ab jetzt der Anfangsbestand.' : d.abweichungen ? `${d.abweichungen} ${d.abweichungen === 1 ? 'Abweichung' : 'Abweichungen'} gegenüber den Lagerbewegungen – sie sind jetzt als „Inventur“ verbucht.` : 'Keine Abweichungen – alles stimmt.'}</div>
        <div style="max-height:46vh;overflow:auto"><table class="tabelle"><thead><tr><th>Artikel</th><th class="r">Soll</th><th class="r">Ist</th><th class="r">Differenz</th><th class="r">Wert (EK)</th></tr></thead><tbody>
        ${liste(d.positionen).map((x) => `<tr><td>${esc(x.label)}</td><td class="r mono">${d.erste ? '–' : x.soll}</td><td class="r mono">${x.ist}</td>
            <td class="r mono" style="color:var(${!d.erste && x.diff < 0 ? '--danger' : !d.erste && x.diff > 0 ? '--warning' : '--ink-muted'})">${d.erste ? '–' : (x.diff > 0 ? '+' : '') + x.diff}</td>
            <td class="r mono">${x.wert != null ? geld(x.wert) : '–'}</td></tr>`).join('') || leer('Leer.', 5)}</tbody></table></div>
        <div class="summe"><span class="gesamt">Lagerwert (zu EK)</span><span class="gesamt mono">${geld(d.lagerwert)}</span></div>
        <div class="knoepfe"><button class="primary" data-a="0">Schließen</button></div>`, 'breit');
}

// ---------------------------------------------------------------- Einkauf
async function vEinkauf() {
    const r = await api('einkauf.daten');
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    const d = B.einkauf = r.daten;
    const fl = liste(d.flaechen);
    const best = d.bestellungen || {};
    const eingehendOffen = liste(best.eingehend).filter((b) => b.status === 'offen' || b.status === 'angenommen').length;
    const sichten = [];
    if (recht('einkauf.bestellen')) sichten.push(['grosshandel', 'Großhandel'], ['firmen', 'Bei Firmen bestellen'], ['ausgehend', 'Meine Bestellungen']);
    if (recht('bestellungen.bearbeiten')) sichten.push(['eingehend', `Eingehende Bestellungen${eingehendOffen ? ` (${eingehendOffen})` : ''}`]);
    if (!sichten.find(([k]) => k === B.einkaufSicht)) B.einkaufSicht = sichten[0][0];
    const kopf = `<div class="zeile">${sichten.map(([k, l]) => `<button class="${k === B.einkaufSicht ? 'primary' : 'ghost'} klein" data-ek-sicht="${k}">${esc(l)}</button>`).join('')}
        <span style="flex:1"></span>${d.konto != null ? `<span class="hint">Firmenkonto <b class="mono">${geld(d.konto)}</b></span>` : ''}</div>`;
    if (!fl.length && (B.einkaufSicht === 'grosshandel' || B.einkaufSicht === 'firmen')) return `${kopf}<div class="card"><div class="hint">Ohne Gewerbefläche gibt es kein Lager, in das geliefert werden kann.</div></div>`;
    if (B.einkaufSicht === 'grosshandel') {
        const k = liste(d.katalog);
        return `${kopf}<div class="zeile"><span class="hint">Lieferung an</span>${flaechenAuswahl('ek-ziel', fl, fl[0].id)}<span class="hint">Liefergebühr ${Math.round(d.aufschlag * 100)} %, mindestens ${geld(d.min)}.</span></div>
            <table class="tabelle"><thead><tr><th>Ware</th><th class="r">Gebinde</th><th class="r">Preis</th><th class="r">je Stück</th><th>Anzahl</th><th></th></tr></thead><tbody>
            ${k.length ? k.map((x) => `<tr><td>${esc(x.label)}</td><td class="r mono">${x.menge} Stk.</td><td class="r mono">${geld(x.preis)}</td><td class="r mono hint">${geld(Math.round(x.preis / x.menge))}</td>
                <td><input type="number" min="1" max="50" value="1" style="width:80px" data-ek-anzahl="${x.index}" aria-label="Anzahl Gebinde"></td>
                <td><div class="aktionen"><button class="primary klein" data-ek-gross="${x.index}">Bestellen</button></div></td></tr>`).join('') : leer('Für diese Branche gibt es keinen Großhandel.', 6)}</tbody></table>`;
    }
    if (B.einkaufSicht === 'firmen') return `${kopf}${korbHtml(fl)}
        <div class="zeile"><input type="text" id="ek-suche" maxlength="40" placeholder="Artikel oder Firma suchen, z. B. Bier" value="${esc(B.suche)}" style="max-width:360px"></div>
        <div id="ek-treffer">${await lieferantenHtml()}</div>`;
    const aus = B.einkaufSicht === 'ausgehend';
    const l = liste(aus ? best.ausgehend : best.eingehend);
    const STATUS = { offen: ['offen', 'warn'], angenommen: ['angenommen', 'akzent'], geliefert: ['geliefert', 'gut'], abgelehnt: ['abgelehnt', 'bad'], storniert: ['storniert', 'bad'],
        versand: ['bei der Spedition', 'akzent'], verloren: ['verloren', 'bad'], ausgefallen: ['ausgefallen (Vertrag)', 'bad'] };
    const FR = { angefragt: 'Spedition angefragt', angenommen: 'Spedition hat angenommen', abgeholt: 'unterwegs', zugestellt: 'zugestellt', aufgebrochen: 'Kiste aufgebrochen' };
    return `${kopf}<table class="tabelle"><thead><tr><th>#</th><th>${aus ? 'Lieferant' : 'Käufer'}</th><th>Ware</th><th class="r">Summe</th><th>Status</th><th>Datum</th><th></th></tr></thead><tbody>
        ${l.length ? l.map((b) => {
            const st = STATUS[b.status] || [b.status, ''];
            const offen = b.status === 'offen' || b.status === 'angenommen';
            return `<tr><td class="mono hint">${b.id}</td><td>${esc(aus ? b.lieferantName : b.kaeuferName)}<div class="hint">nach ${esc(b.ziel)}</div></td>
                <td>${liste(b.positionen).map((p) => `${p.menge}× ${esc(p.label)} <span class="hint mono">à ${geld(p.preis)}</span>`).join('<br>')}${b.notiz ? `<div class="hint">„${esc(b.notiz)}“</div>` : ''}</td>
                <td class="r mono">${geld(b.summe)}</td><td>${chip(st[0], st[1])}${b.fracht ? `<div class="hint">${esc(b.fracht.spedition)}: ${esc(FR[b.fracht.status] || b.fracht.status)}</div>` : ''}${b.rechnung ? `<div class="hint">Rechnung #${b.rechnung}</div>` : ''}</td><td class="mono hint">${datum(b.erstellt)}</td>
                <td><div class="aktionen">
                    ${aus && b.status === 'offen' ? `<button class="danger klein" data-ek-storno="${b.id}">Stornieren</button>` : ''}
                    ${!aus && b.status === 'offen' ? `<button class="ghost klein" data-ek-annehmen="${b.id}">Annehmen</button>` : ''}
                    ${!aus && offen ? `<button class="danger klein" data-ek-ablehnen="${b.id}">Ablehnen</button><button class="ghost klein" data-ek-versand="${b.id}">Per Spedition</button><button class="primary klein" data-ek-liefern="${b.id}">Direkt liefern</button>` : ''}
                    ${!aus && b.status === 'versand' && b.fracht && (b.fracht.status === 'angefragt' || b.fracht.status === 'angenommen') ? `<button class="danger klein" data-ek-zurueck="${b.id}">Spedition zurückziehen</button>` : ''}
                </div></td></tr>`;
        }).join('') : leer(aus ? 'Noch nichts bei anderen Firmen bestellt.' : 'Keine Bestellungen von anderen Firmen.', 7)}</tbody></table>
        ${!aus ? '<div class="hint">„Direkt liefern“ bucht die Ware sofort ins Lager des Käufers. „Per Spedition“ beauftragt eine Logistik-Firma: Sie holt die Ware als Frachtkiste ab und bringt sie hin. Die Warenrechnung geht jeweils automatisch an den Käufer (Rechnungen → Eingang).</div>' : ''}`;
}

async function lieferantenHtml() {
    const r = await api('einkauf.lieferanten', { q: B.suche });
    const l = r.ok ? liste(r.daten) : [];
    return `<table class="tabelle"><thead><tr><th>Artikel</th><th>Firma</th><th class="r">Preis je Stück</th><th class="r">im Lager</th><th></th></tr></thead><tbody>
        ${l.length ? l.map((x) => `<tr><td>${esc(x.label)}</td><td>${esc(x.firmaName)}<div class="hint">${esc(x.branche)}</div></td><td class="r mono">${geld(x.preis)}</td>
            <td class="r mono">${x.lager > 0 ? x.lager : chip('leer', 'bad')}</td>
            <td><div class="aktionen"><button class="ghost klein" data-ek-korb="${x.firma}" data-item="${esc(x.item)}" data-label="${esc(x.label)}" data-preis="${x.preis}" data-name="${esc(x.firmaName)}">In den Warenkorb</button></div></td></tr>`).join('')
        : leer(B.suche ? 'Keine Firma bietet das an.' : 'Noch keine Firma bietet Ware für Firmen an.', 5)}</tbody></table>`;
}

function korbHtml(fl) {
    const k = B.korb;
    if (!k || !k.positionen.length) return '';
    const summe = k.positionen.reduce((s, p) => s + p.menge * p.preis, 0);
    return `<div class="card"><div class="card-kopf"><h2>Warenkorb: ${esc(k.name)}</h2><button class="ghost klein" id="ek-korb-leer">Leeren</button></div>
        <table class="tabelle"><tbody>${k.positionen.map((p, i) => `<tr><td>${esc(p.label)}</td><td class="r mono hint">à ${geld(p.preis)}</td>
            <td style="width:110px"><input type="number" min="1" max="1000" value="${p.menge}" data-korb-menge="${i}" style="width:90px" aria-label="Menge"></td>
            <td class="r mono">${geld(p.menge * p.preis)}</td><td><button class="ghost klein" data-korb-weg="${i}" aria-label="Entfernen">✕</button></td></tr>`).join('')}</tbody></table>
        <div class="grid g2"><label class="feld"><span>Lieferung an</span>${flaechenAuswahl('ek-korb-ziel', fl, fl[0].id)}</label>
            <label class="feld"><span>Notiz an den Lieferanten (optional)</span><input type="text" id="ek-korb-notiz" maxlength="200"></label></div>
        <div class="zeile"><span class="hint" style="flex:1">Summe <b class="mono">${geld(summe)}</b> – bezahlt wird per Rechnung nach der Lieferung.</span><button class="primary" id="ek-korb-bestellen">Bestellung senden</button></div></div>`;
}

// ---------------------------------------------------------------- Standorte
async function vStandorte() {
    const r = await api('standorte.liste');
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    const d = B.standorte = r.daten;
    const eigene = liste(d.eigene), frei = liste(d.frei), betriebe = liste(d.betriebe);
    return `<div class="zeile"><span class="hint" style="flex:1">${eigene.length} von ${d.max} Gewerbeflächen${betriebe.length ? ` + ${betriebe.length} Betrieb${betriebe.length === 1 ? '' : 'e'}` : ''} · Pacht zusammen ${geld(d.pacht)} pro Woche${d.faellig ? `, nächste am ${datum(d.faellig)}` : ''}.</span>
            <span class="hint">Firmenkonto <b class="mono">${geld(d.konto)}</b></span></div>
        <h2>Eigene Flächen</h2>
        <div class="grid g3">${betriebe.map((b) => `<div class="card"><div class="card-kopf"><h2>${esc(b.label)}</h2>${chip('Betrieb', 'akzent')}</div>
            <div class="hint">Übernommene Werkstatt · Pacht ${geld(b.pacht)}/Woche · Stempeluhr, Lager, Spind und Firmenfahrzeuge vor Ort. Zurückgeben im Reiter „Betriebe“.</div>
            <div class="zeile">${b.coords ? `<button class="ghost klein" data-wegpunkt="${b.coords.x}|${b.coords.y}">Auf der Karte</button>` : ''}</div></div>`).join('')}
            ${eigene.length ? eigene.map((s) => `<div class="card"><div class="card-kopf"><h2>${esc(s.name)}</h2>${s.hauptsitz ? chip('Hauptsitz', 'akzent') : chip('Filiale')}</div>
            <div class="hint">Pacht ${geld(s.pacht)}/Woche · Kaufpreis ${geld(s.preis)}${s.regal ? ' · mit Verkaufsregal' : ''}</div>
            <div class="zeile">${s.coords ? `<button class="ghost klein" data-wegpunkt="${s.coords.x}|${s.coords.y}">Auf der Karte</button>` : ''}
                ${!s.hauptsitz ? `<button class="danger klein" data-st-rueckgabe="${s.id}" data-name="${esc(s.name)}" data-preis="${Math.floor(s.preis * d.rueckkauf)}">Zurückgeben</button>` : ''}</div></div>`).join('')
        : betriebe.length ? '' : '<div class="card"><div class="hint">Noch keine Gewerbefläche.</div></div>'}</div>
        <h2>Freie Flächen für eure Branche</h2>
        ${eigene.length >= d.max ? `<div class="hint">Das Limit von ${d.max} Flächen ist erreicht.</div>` : ''}
        <div class="grid g3">${frei.length ? frei.map((s) => `<div class="card"><h2>${esc(s.name)}</h2><div class="hint">${esc(s.typLabel)} · Kaufpreis ${geld(s.preis)} · Pacht ${geld(s.pacht)}/Woche</div>
            <div class="zeile">${s.coords ? `<button class="ghost klein" data-wegpunkt="${s.coords.x}|${s.coords.y}">Auf der Karte</button>` : ''}
                <button class="primary klein" data-st-kaufen="${s.id}" data-name="${esc(s.name)}" data-preis="${s.preis}" data-pacht="${s.pacht}" ${eigene.length >= d.max ? 'disabled' : ''}>Kaufen</button></div></div>`).join('')
        : '<div class="card"><div class="hint">Zurzeit ist keine passende Fläche frei.</div></div>'}</div>
        <div class="hint">Rückgabe nur mit leerem Lager und Regal; die Stadt zahlt ${Math.round(d.rueckkauf * 100)} % des Kaufpreises zurück. Jede Fläche hat eigenes Lager, Regal und Firmenparkplatz; Preise gelten für alle Flächen.</div>`;
}

// ---------------------------------------------------------------- Betriebe (Phase 6b): Werkstätten der Stadt übernehmen
async function vBetriebe() {
    const r = await api('betriebe.liste');
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    const d = r.daten;
    const l = liste(d.betriebe);
    const voll = d.eigene >= d.max;
    return `<div class="zeile"><span class="hint" style="flex:1">${d.eigene} von ${d.max} Betrieben · Personal mit dem Recht „In übernommenen Werkstätten arbeiten“ stempelt an der Stempeluhr vor Ort ein
            und bekommt für die Dauer des Dienstes den Werkstatt-Job (Rang je Rolle unter „Rollen“).</span><span class="hint">Firmenkonto <b class="mono">${geld(d.konto)}</b></span></div>
        <div class="grid g2">${l.map((b) => `<div class="card"><div class="card-kopf"><h2>${esc(b.label)}</h2>${b.eigen ? chip('eigener Betrieb', 'akzent') : b.betreiber ? chip(`geführt von ${b.betreiber}`) : chip('Stadt', 'gut')}</div>
            <div class="hint">Übernahme ${geld(b.preis)} · Pacht ${geld(b.pacht)}/Woche${b.eigen ? ` · seit ${datum(b.seit)} · ${b.imDienst} im Dienst` : ''}</div>
            <div class="hint">Lagerbestand, Werkzeug und Spinde gehören zum Betrieb und gehen mit. Reparaturen, Teile, Tuning und Rechnungen laufen über euer Firmenkonto.</div>
            ${b.eingerichtet ? '' : '<div class="hint">Noch nicht eingerichtet – das Team setzt die Punkte vor Ort, danach ist der Betrieb übernehmbar.</div>'}
            <div class="zeile">${b.coords ? `<button class="ghost klein" data-wegpunkt="${b.coords.x}|${b.coords.y}">Auf der Karte</button>` : ''}
                ${d.darf && b.eigen ? `<button class="danger klein" data-be-rueckgabe="${esc(b.key)}" data-name="${esc(b.label)}" data-preis="${b.rueckkauf}">An die Stadt zurückgeben</button>` : ''}
                ${d.darf && !b.betreiber && b.passt && b.eingerichtet ? `<button class="primary klein" data-be-kaufen="${esc(b.key)}" data-name="${esc(b.label)}" data-preis="${b.preis}" data-pacht="${b.pacht}" ${voll ? 'disabled' : ''}>Übernehmen</button>` : ''}</div></div>`).join('')}</div>
        ${d.darf ? '' : '<div class="hint">Übernehmen und zurückgeben darf nur, wer das Recht „Betriebe der Stadt übernehmen“ hat.</div>'}`;
}

// ---------------------------------------------------------------- Fuhrpark
const ZUSTAND = { 0: ['unterwegs', 'akzent'], 1: ['in der Garage', 'gut'], 2: ['Abschlepphof', 'bad'] };
async function vFuhrpark() {
    const r = await api('fuhrpark.liste');
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    const d = B.fuhrpark = r.daten;
    const l = liste(d.fahrzeuge), personen = liste(d.personen), eigene = liste(d.eigene);
    const verwalten = recht('fuhrpark.verwalten');
    return `<div class="zeile"><span class="hint" style="flex:1">${l.length} von ${d.max} Fahrzeugen · Halter aller Firmenfahrzeuge: ${esc(d.halter)}. Neue Fahrzeuge im Autohaus mit „Auf Firma kaufen“.</span></div>
        <table class="tabelle"><thead><tr><th>Fahrzeug</th><th>Kennzeichen</th><th>Status</th><th>Fährt</th><th></th></tr></thead><tbody>
        ${l.length ? l.map((v) => {
            const z = ZUSTAND[v.zustand] || ['unbekannt', ''];
            return `<tr><td>${esc(v.bezeichnung)}<div class="hint">${v.herkunft === 'einlage' ? 'eingebracht' : 'gekauft'}</div></td><td class="mono">${esc(v.kennzeichen)}</td>
                <td>${chip(z[0], z[1])}${v.garage && v.zustand === 1 ? `<div class="hint">${esc(v.garage)}</div>` : ''}</td>
                <td>${verwalten && personen.length ? `<select data-fp-zuweisen="${v.fahrzeug}" style="max-width:200px"><option value="">alle Berechtigten</option>${personen.map((p) => `<option value="${esc(p.cid)}" ${p.cid === v.zugewiesen ? 'selected' : ''}>${esc(p.name)}</option>`).join('')}</select>`
                    : esc(v.zugewiesenName || 'alle Berechtigten')}</td>
                <td><div class="aktionen">${v.darfFahren ? `<button class="ghost klein" data-fp-schluessel="${v.fahrzeug}">Schlüssel nehmen</button>` : ''}
                    ${verwalten ? `<button class="danger klein" data-fp-weg="${v.fahrzeug}" data-name="${esc(v.bezeichnung)}">Abgeben</button>` : ''}</div></td></tr>`;
        }).join('') : leer('Noch keine Firmenfahrzeuge.', 5)}</tbody></table>
        ${recht('fuhrpark.nutzen') ? `<div class="card"><h2>Eigenes Fahrzeug einbringen</h2>
            <div class="hint">Das Fahrzeug geht an die Firma (Halter wird ${esc(d.halter)}). Das lässt sich nicht rückgängig machen.</div>
            <div class="zeile"><select id="fp-eigen" style="max-width:320px">${eigene.length ? eigene.map((v) => `<option value="${v.fahrzeug}">${esc(v.bezeichnung)} · ${esc(v.kennzeichen || '')}</option>`).join('') : '<option value="">Du hast kein eigenes Fahrzeug</option>'}</select>
                <button class="primary" id="fp-einbringen" ${eigene.length ? '' : 'disabled'}>Einbringen</button></div></div>` : ''}
        <div class="hint">Beim Ausparken am Firmenparkplatz bekommen alle Berechtigten in der Nähe den Schlüssel; zugewiesene Fahrzeuge nur die zugewiesene Person (und wer den Fuhrpark verwaltet).</div>`;
}

// ---------------------------------------------------------------- Ereignisse
document.addEventListener('click', async (e) => {
    const t = e.target.closest('button');
    if (!t || t.disabled) return;
    const d = t.dataset;
    // Lager
    if (t.id === 'l-neu') return artikelFormular(null);
    if (d.lArtikel) return artikelFormular(liste(B.lager.artikel).find((a) => a.item === d.lArtikel));
    if (t.id === 'la-speichern') {
        let item = d.item;
        if (!item) item = ($('#la-item') && $('#la-item').value) || ($('#la-frei') && $('#la-frei').value.trim());
        if (!item) return toast('Artikel wählen.', 'fehler');
        const r = await api('lager.artikel', { item, vk: Number($('#la-vk').value) || 0, b2b: Number($('#la-b2b').value) || 0, mindest: Number($('#la-mindest').value) || 0,
            karte: $('#la-karte') ? $('#la-karte').checked : false, kategorie: $('#la-kat') ? $('#la-kat').value : null });
        toast(r.meldung, r.ok ? 'ok' : 'fehler');
        if (r.ok) { blattZu(); await zeichnen(); }
        return;
    }
    if (t.id === 'l-inventur') {
        if (!(await frage(`Inventur ${flaecheName(B.lager.flaechen, B.standort)}?`, 'Der Bestand in Lager und Regal wird gezählt und mit den Lagerbewegungen verglichen. Abweichungen werden verbucht.', 'Inventur starten'))) return;
        const r = await api('lager.inventur', { standort: B.standort });
        if (!r.ok) return toast(r.meldung, 'fehler');
        await zeichnen();
        return inventurBlatt(r.daten);
    }
    if (d.lj) { B.journalSeite = Math.max(0, B.journalSeite + Number(d.lj)); $('#l-journal').innerHTML = await lagerJournalHtml(); return; }
    // Einkauf
    if (d.ekSicht) { B.einkaufSicht = d.ekSicht; return zeichnen(); }
    if (d.ekGross) {
        const k = liste(B.einkauf.katalog).find((x) => x.index === Number(d.ekGross));
        const anzahl = Math.max(1, Math.min(50, Number(document.querySelector(`[data-ek-anzahl="${d.ekGross}"]`).value) || 1));
        const ware = k.preis * anzahl, lieferung = Math.max(B.einkauf.min, Math.floor(ware * B.einkauf.aufschlag));
        const ziel = Number($('#ek-ziel').value);
        if (!(await frage('Großhandel bestellen?', `${anzahl * k.menge}× ${k.label} für ${geld(ware)} + ${geld(lieferung)} Lieferung = ${geld(ware + lieferung)} vom Firmenkonto, Lieferung an ${flaecheName(B.einkauf.flaechen, ziel)}.`, 'Bestellen'))) return;
        return ausfuehren('einkauf.grosshandel', { index: k.index, gebinde: anzahl, standort: ziel, key: schluessel() });
    }
    if (d.ekKorb) {
        const firma = Number(d.ekKorb);
        if (B.korb && B.korb.firma !== firma && B.korb.positionen.length) {
            if (!(await frage('Neuer Warenkorb?', `Eine Bestellung geht immer an eine Firma. Der Warenkorb bei „${B.korb.name}“ wird geleert.`, 'Neu beginnen'))) return;
            B.korb = null;
        }
        B.korb = B.korb || { firma, name: d.name, positionen: [] };
        if (!B.korb.positionen.find((p) => p.item === d.item)) B.korb.positionen.push({ item: d.item, label: d.label, preis: Number(d.preis), menge: 1 });
        toast(`${d.label} im Warenkorb.`, 'ok');
        return zeichnen();
    }
    if (t.id === 'ek-korb-leer') { B.korb = null; return zeichnen(); }
    if (d.korbWeg) { B.korb.positionen.splice(Number(d.korbWeg), 1); return zeichnen(); }
    if (t.id === 'ek-korb-bestellen') {
        const k = B.korb;
        const summe = k.positionen.reduce((s, p) => s + p.menge * p.preis, 0);
        const ziel = Number($('#ek-korb-ziel').value);
        if (!(await frage(`Bei „${k.name}“ bestellen?`, `${k.positionen.map((p) => `${p.menge}× ${p.label}`).join(', ')} für ${geld(summe)}. Lieferung an ${flaecheName(B.einkauf.flaechen, ziel)}, Bezahlung per Rechnung.`, 'Bestellung senden'))) return;
        const r = await api('einkauf.bestellen', { lieferant: k.firma, standort: ziel, notiz: $('#ek-korb-notiz').value, positionen: k.positionen.map((p) => ({ item: p.item, menge: p.menge })) });
        toast(r.meldung, r.ok ? 'ok' : 'fehler');
        if (r.ok) { B.korb = null; B.einkaufSicht = 'ausgehend'; await zeichnen(); }
        return;
    }
    if (d.ekStorno) { if (!(await frage(`Bestellung #${d.ekStorno} stornieren?`, '', 'Stornieren', true))) return; return ausfuehren('einkauf.stornieren', { id: Number(d.ekStorno) }); }
    if (d.ekAnnehmen) return ausfuehren('bestellungen.annehmen', { id: Number(d.ekAnnehmen) });
    if (d.ekAblehnen) { if (!(await frage(`Bestellung #${d.ekAblehnen} ablehnen?`, 'Der Käufer bekommt eine Mail.', 'Ablehnen', true))) return; return ausfuehren('bestellungen.ablehnen', { id: Number(d.ekAblehnen) }); }
    if (d.ekLiefern) {
        const b = liste(B.einkauf.bestellungen.eingehend).find((x) => x.id === Number(d.ekLiefern));
        const fl = liste(B.einkauf.flaechen);
        if (fl.length > 1) {
            blatt(`<h3>Bestellung #${b.id} liefern</h3><div class="hint">${liste(b.positionen).map((p) => `${p.menge}× ${esc(p.label)}`).join(', ')} an „${esc(b.kaeuferName)}“ (${esc(b.ziel)}).</div>
                <label class="feld"><span>Aus welchem Lager?</span>${flaechenAuswahl('ek-quelle', fl, fl[0].id)}</label>
                <div class="knoepfe"><button class="ghost" data-a="0">Abbrechen</button><button class="primary" id="ek-liefern-los" data-id="${b.id}">Liefern und Rechnung stellen</button></div>`);
            return;
        }
        if (!(await frage(`Bestellung #${b.id} liefern?`, `${liste(b.positionen).map((p) => `${p.menge}× ${p.label}`).join(', ')} aus eurem Lager an „${b.kaeuferName}“. Danach geht automatisch eine Rechnung über ${geld(b.summe)} raus.`, 'Liefern'))) return;
        return ausfuehren('bestellungen.liefern', { id: b.id, standort: fl[0] && fl[0].id });
    }
    if (t.id === 'ek-liefern-los') { blattZu(); return ausfuehren('bestellungen.liefern', { id: Number(d.id), standort: Number($('#ek-quelle').value) }); }
    // Standorte
    if (d.stKaufen) {
        if (!(await frage(`${d.name} kaufen?`, `${geld(d.preis)} vom Firmenkonto (zählt in dein Tageslimit), danach ${geld(d.pacht)} Pacht pro Woche.`, 'Kaufen'))) return;
        return ausfuehren('standorte.kaufen', { standort: Number(d.stKaufen), key: schluessel() });
    }
    if (d.stRueckgabe) {
        if (!(await frage(`${d.name} zurückgeben?`, `Lager und Regal müssen leer sein. Die Stadt zahlt ${geld(d.preis)} aufs Firmenkonto.`, 'Zurückgeben', true))) return;
        return ausfuehren('standorte.rueckgabe', { standort: Number(d.stRueckgabe), key: schluessel() });
    }
    // Betriebe
    if (d.beKaufen) {
        if (!(await frage(`${d.name} übernehmen?`, `${geld(d.preis)} vom Firmenkonto an die Stadt (zählt in dein Tageslimit), danach ${geld(d.pacht)} Pacht pro Woche.`, 'Übernehmen'))) return;
        return ausfuehren('betriebe.kaufen', { betrieb: d.beKaufen, key: schluessel() });
    }
    if (d.beRueckgabe) {
        if (!(await frage(`${d.name} zurückgeben?`, `Alle, die dort Dienst haben, werden ausgestempelt. Die Stadt zahlt ${geld(d.preis)} aufs Firmenkonto; Lager und Werkzeug bleiben im Betrieb.`, 'Zurückgeben', true))) return;
        return ausfuehren('betriebe.rueckgabe', { betrieb: d.beRueckgabe, key: schluessel() });
    }
    // Fuhrpark
    if (d.fpSchluessel) return ausfuehren('fuhrpark.schluessel', { fahrzeug: Number(d.fpSchluessel) }, false);
    if (d.fpWeg) {
        if (!(await frage(`${d.name} aus dem Fuhrpark nehmen?`, `Das Fahrzeug bleibt beim Halter (${B.fuhrpark.halter}), ist aber kein Firmenfahrzeug mehr.`, 'Abgeben', true))) return;
        return ausfuehren('fuhrpark.herausnehmen', { fahrzeug: Number(d.fpWeg) });
    }
    if (t.id === 'fp-einbringen') {
        const sel = $('#fp-eigen');
        const name = sel.options[sel.selectedIndex].text;
        if (!(await frage('Fahrzeug einbringen?', `${name} gehört danach der Firma (Halter ${B.fuhrpark.halter}). Das lässt sich nicht rückgängig machen.`, 'Einbringen', true))) return;
        return ausfuehren('fuhrpark.einbringen', { fahrzeug: Number(sel.value) });
    }
});

let ekSucheTimer = null;
document.addEventListener('input', (e) => {
    const t = e.target;
    if (t.id === 'ek-suche') {
        clearTimeout(ekSucheTimer);
        ekSucheTimer = setTimeout(async () => { B.suche = t.value.trim(); const z = $('#ek-treffer'); if (z) z.innerHTML = await lieferantenHtml(); }, 300);
    }
    if (t.dataset.korbMenge && B.korb) {
        const p = B.korb.positionen[Number(t.dataset.korbMenge)];
        if (p) p.menge = Math.max(1, Math.min(1000, Math.floor(Number(t.value) || 1)));
    }
});

document.addEventListener('change', async (e) => {
    const t = e.target;
    if (t.id === 'l-flaeche') { B.standort = t.value ? Number(t.value) : null; B.journalSeite = 0; return zeichnen(); }
    if (t.id === 'la-item') { const f = $('#la-frei-feld'); if (f) f.hidden = t.value !== ''; return; }
    if (t.dataset.korbMenge) return zeichnen();
    if (t.dataset.fpZuweisen) {
        const r = await api('fuhrpark.zuweisen', { fahrzeug: Number(t.dataset.fpZuweisen), cid: t.value || null });
        toast(r.meldung, r.ok ? 'ok' : 'fehler');
        return zeichnen();
    }
});
