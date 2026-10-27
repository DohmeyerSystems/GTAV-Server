// Kontor (Phase 4): Finanzen, Kunden, Angebote, Aufträge, Rechnungen. Nutzt Helfer aus app.js (api, nui, esc, geld, liste, recht, buero, blatt, frage …).
// Beträge und Summen rechnet der Server; hier wird nur angezeigt und abgefragt.
'use strict';

const schluessel = () => (window.crypto && crypto.randomUUID ? crypto.randomUUID() : `${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 12)}`);
const K = { kontakte: [], journalSeite: 0, journalKat: '', finanzen: null, angebote: null, auftraege: null, alleAuftraege: false, rechnungen: null, rechnungSicht: 'ausgang', formular: null };
const chip = (text, art = '') => `<span class="chip ${art}">${esc(text)}</span>`;
const leer = (text, spalten) => `<tr><td colspan="${spalten}" class="leer">${esc(text)}</td></tr>`;

Object.assign(I, {
    auftraege: '<rect x="5" y="4" width="14" height="17" rx="2"/><path d="M9 4V3h6v1M9 10h6M9 14h6M9 18h3"/>',
    kunden: '<circle cx="12" cy="8" r="3.5"/><path d="M5 20c.9-3.6 3.6-5.5 7-5.5s6.1 1.9 7 5.5"/>',
    angebote: '<path d="M6 3h9l4 4v14H6z"/><path d="M15 3v4h4M9 12h7M9 16h5"/>',
    rechnungen: '<path d="M6 3h12v18l-3-2-3 2-3-2-3 2z"/><path d="M9 8h6M9 12h6M9 16h3"/>',
    finanzen: '<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>',
});

// ---------------------------------------------------------------- gemeinsame Bausteine
async function kontakteLaden() {
    if (!recht('kunden.ansehen')) { K.kontakte = []; return K.kontakte; }
    const r = await api('kontakte.liste');
    K.kontakte = r.ok ? liste(r.daten) : [];
    return K.kontakte;
}
function kontaktAuswahl(id, gewaehlt, nurAktive = true) {
    const l = K.kontakte.filter((k) => !nurAktive || k.typ !== 'firma' || k.aktiv);
    return `<select id="${id}">${l.length ? l.map((k) => `<option value="${k.id}" ${k.id === gewaehlt ? 'selected' : ''}>${esc(k.name)}${k.typ === 'firma' ? ' (Firma)' : ''}</option>`).join('')
        : '<option value="">Noch keine Kunden – unter „Kunden“ anlegen</option>'}</select>`;
}

// Positionen: Text, Menge, Einzelpreis (Summe hier nur zur Anzeige)
function posEditor(pos) {
    const l = liste(pos).length ? liste(pos) : [{ text: '', menge: 1, preis: 0 }];
    return `<div class="feld"><span>Positionen</span><div id="pos-liste">${l.map(posZeile).join('')}</div>
        <div class="zeile"><button class="ghost klein" data-pos-plus="1">Position hinzufügen</button><span class="hint" style="margin-left:auto">Summe (inkl. USt.)</span><b class="mono" id="pos-summe">${geld(posSumme(l))}</b></div></div>`;
}
const posZeile = (p) => `<div class="zeile pos-zeile"><input type="text" class="pos-text" maxlength="80" placeholder="Leistung oder Ware" value="${esc(p.text)}" style="flex:1">
    <input type="number" class="pos-menge" min="1" max="1000" value="${Number(p.menge) || 1}" style="width:80px" aria-label="Menge">
    <input type="number" class="pos-preis" min="0" max="1000000" value="${Number(p.preis) || 0}" style="width:120px" aria-label="Einzelpreis">
    <button class="ghost klein" data-pos-minus="1" aria-label="Position entfernen">✕</button></div>`;
const posSumme = (l) => l.reduce((s, p) => s + (Math.floor(Number(p.menge)) || 0) * (Math.floor(Number(p.preis)) || 0), 0);
function posLesen() {
    return [...document.querySelectorAll('.pos-zeile')].map((z) => ({ text: z.querySelector('.pos-text').value.trim(), menge: Number(z.querySelector('.pos-menge').value), preis: Number(z.querySelector('.pos-preis').value) }))
        .filter((p) => p.text || p.preis);
}
const posText = (pos) => liste(pos).map((p) => `${p.menge}× ${p.text}`).join(', ');

// ---------------------------------------------------------------- Finanzen
async function vFinanzen() {
    const darfSehen = recht('finanzen.ansehen');
    const aktionen = [];
    if (recht('finanzen.einzahlen')) aktionen.push('<button class="primary" data-fin="einzahlen">Einzahlen</button>');
    if (recht('finanzen.auszahlen')) aktionen.push('<button class="ghost" data-fin="auszahlen">Auszahlen</button>');
    if (recht('finanzen.ueberweisen')) aktionen.push('<button class="ghost" data-fin="ueberweisen">Überweisen</button>');
    if (!darfSehen) return `<div class="card"><h2>Firmenkonto</h2><div class="zeile">${aktionen.join('')}</div></div>`;
    const r = await api('finanzen.daten');
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    const d = K.finanzen = r.daten;
    const l = d.liquiditaet || {};
    const g = d.guv || {};
    const wochen = liste(g.wochen);
    const kat = liste(g.kategorien);
    const journal = await journalHtml();
    return `<div class="grid g4">
            <div class="card stat"><span class="k">Kontostand</span><span class="v mono">${geld(d.kontostand)}</span><span class="s">${d.limitFrei < 0 ? 'Du hast kein Tageslimit' : `Dein Tageslimit heute: noch ${geld(d.limitFrei)}`}</span></div>
            <div class="card stat"><span class="k">Offene Forderungen</span><span class="v mono">${geld(l.forderungen)}</span><span class="s">gestellte, unbezahlte Rechnungen</span></div>
            <div class="card stat ${l.verbindlichkeiten > d.kontostand ? 'warn' : ''}"><span class="k">Verbindlichkeiten</span><span class="v mono">${geld(l.verbindlichkeiten)}</span><span class="s">offene Eingangsrechnungen</span></div>
            <div class="card stat"><span class="k">Lohnkosten</span><span class="v mono">${geld(l.lohnStunde)}<small> / Std.</small></span><span class="s">wenn alle im Dienst sind${l.pacht ? ` · Pacht ${geld(l.pacht)}/Woche` : ''}</span></div>
        </div>
        ${d.ausserhalb !== 0 ? `<div class="card stat warn"><span class="k">Abgleich</span><span class="hint">${geld(Math.abs(d.ausserhalb))} wurden ${d.ausserhalb > 0 ? 'eingezahlt' : 'abgebucht'}, ohne über den Büro-PC zu laufen (z. B. direkt in der Bank-App). Diese Bewegungen fehlen in der GuV.</span></div>` : ''}
        ${aktionen.length ? `<div class="zeile">${aktionen.join('')}</div>` : ''}
        <div class="grid g2">
            <div class="card"><h2>Gewinn und Verlust <span class="hint">letzte ${g.anzahlWochen} Wochen</span></h2>
                <table class="tabelle"><thead><tr><th>Woche</th><th class="r">Einnahmen</th><th class="r">USt.</th><th class="r">Ausgaben</th><th class="r">Ergebnis</th></tr></thead><tbody>
                ${wochen.length ? wochen.map((w) => `<tr><td class="mono">${esc(w.label)}</td><td class="r mono">${geld(w.einnahmen)}</td><td class="r mono hint">${geld(w.steuer)}</td><td class="r mono">${geld(w.ausgaben)}</td>
                    <td class="r mono" style="color:var(${w.ergebnis < 0 ? '--danger' : '--success'})">${w.ergebnis < 0 ? '−' : ''}${geld(Math.abs(w.ergebnis))}</td></tr>`).join('') : leer('Noch keine Buchungen.', 5)}
                </tbody></table></div>
            <div class="card"><h2>Nach Kategorie</h2>
                <table class="tabelle"><thead><tr><th>Kategorie</th><th class="r">Betrag</th></tr></thead><tbody>
                ${kat.length ? kat.map((k) => `<tr><td>${k.richtung === 'ein' ? chip('ein', 'gut') : chip('aus', 'bad')} ${esc(k.label)}</td><td class="r mono">${geld(k.betrag)}</td></tr>`).join('') : leer('Noch keine Buchungen.', 2)}
                </tbody></table>
                <div class="hint">Einzahlungen, Auszahlungen und Startkapital zählen nicht zum Ergebnis.</div></div>
        </div>
        <div id="journal">${journal}</div>`;
}

async function journalHtml() {
    const r = await api('finanzen.journal', { seite: K.journalSeite, kategorie: K.journalKat || null });
    if (!r.ok) return `<div class="hint">${esc(r.meldung)}</div>`;
    const kat = (K.finanzen && K.finanzen.kategorien) || {};
    const b = liste(r.daten.buchungen);
    const st = { ok: '', offen: chip('offen', 'warn'), fehlgeschlagen: chip('fehlgeschlagen', 'bad'), rueckgebucht: chip('zurückgebucht', 'warn') };
    return `<div class="card-kopf"><h2>Journal</h2><select id="j-kat" style="max-width:240px"><option value="">Alle Kategorien</option>${Object.entries(kat).map(([k, v]) => `<option value="${k}" ${K.journalKat === k ? 'selected' : ''}>${esc(v)}</option>`).join('')}</select></div>
        <table class="tabelle"><thead><tr><th>#</th><th>Wann</th><th>Kategorie</th><th>Gegenseite / Zweck</th><th>Wer</th><th class="r">Betrag</th></tr></thead><tbody>
        ${b.length ? b.map((x) => `<tr><td class="mono hint">${x.id}</td><td class="mono hint">${datumZeit(x.zeit)}</td><td>${esc(kat[x.kategorie] || x.kategorie)} ${st[x.status] || ''}</td>
            <td>${esc(x.gegen_name || '–')}<div class="hint">${esc(x.zweck || '')}</div></td><td class="hint">${esc(x.akteur_name || '–')}</td>
            <td class="r mono" style="color:var(${x.richtung === 'ein' ? '--success' : '--ink'})">${x.richtung === 'ein' ? '+' : '−'}${geld(x.betrag)}${x.steuer > 0 ? `<div class="hint">davon USt. ${geld(x.steuer)}</div>` : ''}</td></tr>`).join('') : leer('Keine Buchungen.', 6)}
        </tbody></table>
        <div class="zeile"><button class="ghost klein" data-journal="-1" ${K.journalSeite > 0 ? '' : 'disabled'}>Neuere</button><span class="hint">Seite ${K.journalSeite + 1}</span><button class="ghost klein" data-journal="1" ${r.daten.mehr ? '' : 'disabled'}>Ältere</button></div>`;
}

async function finanzFormular(art) {
    if (art === 'ueberweisen') await kontakteLaden();
    K.formular = { art, key: schluessel() };
    const frei = K.finanzen && K.finanzen.limitFrei >= 0 ? `<div class="hint">Dein Tageslimit heute: noch ${geld(K.finanzen.limitFrei)}.</div>` : '';
    const titel = { einzahlen: 'Aufs Firmenkonto einzahlen', auszahlen: 'Auf dein Bankkonto auszahlen', ueberweisen: 'Überweisen' }[art];
    blatt(`<h3>${titel}</h3>
        ${art === 'ueberweisen' ? `<label class="feld"><span>Empfänger (Kunden/Lieferanten)</span>${kontaktAuswahl('fin-an')}</label>` : ''}
        <label class="feld"><span>Betrag ($)</span><input type="number" id="fin-betrag" min="1" placeholder="z. B. 500"></label>
        ${art === 'einzahlen' ? '<label class="feld"><span>Von</span><select id="fin-art"><option value="bank">Bankkonto</option><option value="bar">Bargeld</option></select></label>' : ''}
        <label class="feld"><span>Verwendungszweck</span><input type="text" id="fin-zweck" maxlength="120" placeholder="optional"></label>
        ${art !== 'einzahlen' ? frei : ''}
        <div class="knoepfe"><button class="ghost" data-a="0">Abbrechen</button><button class="primary" id="fin-weiter">Weiter</button></div>`);
}

async function finanzAbsenden() {
    const f = K.formular;
    const betrag = Number($('#fin-betrag').value);
    const zweck = $('#fin-zweck').value.trim();
    const art = $('#fin-art') ? $('#fin-art').value : null;
    const an = $('#fin-an') ? Number($('#fin-an').value) : null;
    if (!(betrag >= 1)) return toast('Betrag angeben.', 'fehler');
    if (f.art === 'ueberweisen' && !an) return toast('Empfänger wählen.', 'fehler');
    const name = an ? (K.kontakte.find((k) => k.id === an) || {}).name : '';
    const text = { einzahlen: `${geld(betrag)} von deinem ${art === 'bar' ? 'Bargeld' : 'Bankkonto'} aufs Firmenkonto.`,
        auszahlen: `${geld(betrag)} vom Firmenkonto auf dein Bankkonto.`, ueberweisen: `${geld(betrag)} vom Firmenkonto an ${name}.` }[f.art];
    if (!(await frage('Zahlung bestätigen', `${text}${zweck ? ` Zweck: ${zweck}` : ''}`, 'Jetzt ausführen'))) return;
    await ausfuehren(`finanzen.${f.art}`, { betrag, zweck, art, kontakt: an, key: f.key });
}

// ---------------------------------------------------------------- Kunden
async function vKunden() {
    const l = await kontakteLaden();
    const darf = recht('kunden.verwalten');
    const nahe = darf ? liste(await nui('nahe', { radius: 5 })) : [];
    return `${darf ? `<div class="grid g2">
            <div class="card"><h2>Person hinzufügen</h2><div class="hint">Die Person steht neben dir und stimmt zu (Name und Handynummer werden gespeichert).</div>
                <div class="zeile"><select id="kd-ziel" style="max-width:240px">${nahe.length ? nahe.map((p) => `<option value="${p.id}">Person ${p.id} (${String(p.abstand).replace('.', ',')} m)</option>`).join('') : '<option value="">Niemand neben dir</option>'}</select>
                <label class="check"><input type="checkbox" id="kd-lieferant">Lieferant</label><button class="primary" id="kd-person" ${nahe.length ? '' : 'disabled'}>Anfragen</button></div></div>
            <div class="card"><h2>Firma hinzufügen</h2><div class="hint">Andere Firmen als Kunde oder Lieferant – für Rechnungen und Überweisungen.</div>
                <input type="text" id="kd-suche" maxlength="40" placeholder="Firmenname suchen …"><div id="kd-treffer" class="zeile"></div></div>
        </div>` : ''}
        <h2>Kunden und Lieferanten <span class="count">${l.length}</span></h2>
        <table class="tabelle"><thead><tr><th>Name</th><th>Art</th><th>Telefon</th><th>Notiz</th><th></th></tr></thead><tbody>
        ${l.length ? l.map((k) => `<tr><td>${esc(k.name)}${k.typ === 'firma' && !k.aktiv ? ` ${chip('aufgelöst', 'bad')}` : ''}</td>
            <td>${k.typ === 'firma' ? chip('Firma', 'akzent') : chip('Person')} ${k.kunde ? chip('Kunde', 'gut') : ''} ${k.lieferant ? chip('Lieferant', 'warn') : ''}</td>
            <td class="mono">${esc(k.telefon || '–')}</td><td class="hint">${esc(k.notiz || '')}</td>
            <td><div class="aktionen">${darf ? `<button class="ghost klein" data-kd-bearbeiten="${k.id}">Bearbeiten</button><button class="danger klein" data-kd-weg="${k.id}" data-name="${esc(k.name)}">Entfernen</button>` : ''}</div></td></tr>`).join('')
        : leer('Noch keine Kunden.', 5)}</tbody></table>`;
}

function kontaktFormular(k) {
    blatt(`<h3>${esc(k.name)}</h3>
        <label class="feld"><span>Telefon</span><input type="text" id="kd-tel" maxlength="20" value="${esc(k.telefon || '')}"></label>
        <label class="feld"><span>Notiz (intern)</span><textarea id="kd-notiz" maxlength="300">${esc(k.notiz || '')}</textarea></label>
        <div class="zeile"><label class="check"><input type="checkbox" id="kd-kunde" ${k.kunde ? 'checked' : ''}>Kunde</label><label class="check"><input type="checkbox" id="kd-lief" ${k.lieferant ? 'checked' : ''}>Lieferant</label></div>
        <div class="knoepfe"><button class="ghost" data-a="0">Abbrechen</button><button class="primary" id="kd-speichern" data-id="${k.id}">Speichern</button></div>`);
}

let sucheTimer = null;
function firmaSuchen() {
    clearTimeout(sucheTimer);
    sucheTimer = setTimeout(async () => {
        const q = $('#kd-suche') && $('#kd-suche').value.trim();
        const ziel = $('#kd-treffer');
        if (!ziel) return;
        if (!q || q.length < 2) { ziel.innerHTML = ''; return; }
        const r = await api('kontakte.firmensuche', { q });
        const l = r.ok ? liste(r.daten) : [];
        ziel.innerHTML = l.length ? l.map((x) => `<button class="ghost klein" data-kd-firma="${x.id}">${esc(x.name)} · ${esc(x.branche)}</button>`).join('') : '<span class="hint">Keine Firma gefunden.</span>';
    }, 300);
}

// ---------------------------------------------------------------- Angebote
const ANGEBOT_CHIP = { entwurf: '', gesendet: 'akzent', angenommen: 'gut', abgelehnt: 'bad', abgelaufen: 'warn' };
const ANGEBOT_LABEL = { entwurf: 'Entwurf', gesendet: 'Gesendet', angenommen: 'Angenommen', abgelehnt: 'Abgelehnt', abgelaufen: 'Abgelaufen' };
async function vAngebote() {
    const r = await api('angebote.liste');
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    K.angebote = r.daten;
    await kontakteLaden();
    const l = liste(r.daten.angebote);
    const erst = recht('angebote.erstellen'), frei = recht('angebote.freigeben');
    return `<div class="zeile"><span class="hint" style="flex:1">Preise inkl. ${Math.round(r.daten.steuer * 100)} % USt. Gesendete Angebote gehen per Mail an den Kunden; Zu- oder Absage trägst du hier ein.</span>
            ${erst ? '<button class="primary" data-ang-neu="1">Neues Angebot</button>' : ''}</div>
        <table class="tabelle"><thead><tr><th>#</th><th>Kunde</th><th>Titel</th><th class="r">Summe</th><th>Status</th><th>Gültig bis</th><th></th></tr></thead><tbody>
        ${l.length ? l.map((a) => `<tr><td class="mono hint">${a.id}</td><td>${esc(a.kunde || '–')}</td><td>${esc(a.titel)}<div class="hint">${esc(posText(a.positionen))}</div></td>
            <td class="r mono">${geld(a.summe)}</td><td>${chip(ANGEBOT_LABEL[a.status] || a.status, ANGEBOT_CHIP[a.status])}${a.auftrag ? ` <span class="hint">→ Auftrag #${a.auftrag}</span>` : ''}</td>
            <td class="mono hint">${a.gueltig_bis ? datum(a.gueltig_bis) : '–'}</td>
            <td><div class="aktionen">
                ${a.status === 'entwurf' && erst ? `<button class="ghost klein" data-ang-bearbeiten="${a.id}">Bearbeiten</button><button class="primary klein" data-ang-senden="${a.id}">Senden</button><button class="danger klein" data-ang-loeschen="${a.id}">Löschen</button>` : ''}
                ${a.status === 'gesendet' && frei ? `<button class="primary klein" data-ang-status="angenommen" data-id="${a.id}">Angenommen</button><button class="ghost klein" data-ang-status="abgelehnt" data-id="${a.id}">Abgelehnt</button>` : ''}
            </div></td></tr>`).join('') : leer('Noch keine Angebote.', 7)}</tbody></table>`;
}

function angebotFormular(a) {
    blatt(`<h3>${a ? `Angebot #${a.id} bearbeiten` : 'Neues Angebot'}</h3>
        <div class="grid g2"><label class="feld"><span>Kunde</span>${kontaktAuswahl('ang-kunde', a && a.kontakt)}</label>
        <label class="feld"><span>Titel</span><input type="text" id="ang-titel" maxlength="80" value="${esc(a ? a.titel : '')}" placeholder="z. B. Catering Hochzeit Müller"></label></div>
        ${posEditor(a && a.positionen)}
        <div class="knoepfe"><button class="ghost" data-a="0">Abbrechen</button><button class="primary" id="ang-speichern" data-id="${a ? a.id : ''}">Als Entwurf speichern</button></div>`, 'breit');
}

// ---------------------------------------------------------------- Aufträge
const AUFTRAG_CHIP = { offen: '', in_arbeit: 'akzent', wartet_material: 'warn', wartet_freigabe: 'warn', abnahme: 'akzent', abgeschlossen: 'gut', abgerechnet: 'gut', bezahlt: 'gut', storniert: 'bad' };
function knopfErlaubt(a, m) {
    if (m.recht) return recht(m.recht);
    return (a.meiner && recht('auftraege.bearbeiten')) || recht('auftraege.zuweisen');
}
async function vAuftraege() {
    const r = await api('auftraege.liste', { alle: K.alleAuftraege });
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    K.auftraege = r.daten;
    const d = r.daten, l = liste(d.auftraege), labels = d.labels || {};
    const personen = liste(d.personen);
    const neu = buero() && recht('auftraege.erstellen');
    if (neu) await kontakteLaden();
    return `<div class="zeile"><span class="hint" style="flex:1">${d.alle ? 'Alle Aufträge der Firma.' : 'Deine zugewiesenen Aufträge.'} Bezahlt wird automatisch, sobald der Kunde die Rechnung zahlt.</span>
            <label class="check"><input type="checkbox" id="auf-alle" ${K.alleAuftraege ? 'checked' : ''}>Erledigte zeigen</label>
            ${neu ? '<button class="primary" data-auf-neu="1">Neuer Auftrag</button>' : ''}</div>
        ${l.length ? `<div class="grid g2">${l.map((a) => {
            const knoepfe = liste(a.moeglich).filter((m) => knopfErlaubt(a, m));
            return `<div class="card">
                <div class="card-kopf"><h2><span class="hint mono">#${a.id}</span> ${esc(a.titel)}</h2>${chip(labels[a.status] || a.status, AUFTRAG_CHIP[a.status])}</div>
                <div class="summe">
                    <span class="hint">Kunde</span><span>${esc(a.kunde || '–')}${a.telefon ? ` <span class="mono hint">${esc(a.telefon)}</span>` : ''}</span>
                    <span class="hint">Zuständig</span><span>${personen.length && a.status !== 'bezahlt' && a.status !== 'storniert'
                        ? `<select data-auf-zuweisen="${a.id}" style="max-width:200px"><option value="">– niemand –</option>${personen.map((p) => `<option value="${esc(p.cid)}" ${p.cid === a.zugewiesen ? 'selected' : ''}>${esc(p.name)}</option>`).join('')}</select>`
                        : esc(a.zugewiesen_name || '–')}</span>
                    ${a.summe ? `<span class="hint">Summe</span><span class="mono">${geld(a.summe)}</span>` : ''}
                    ${a.faellig ? `<span class="hint">Fällig</span><span class="${a.faellig * 1000 < Date.now() && a.status !== 'bezahlt' ? 'status fehler' : ''}">${datum(a.faellig)}</span>` : ''}
                    ${a.rechnung ? `<span class="hint">Rechnung</span><span class="mono">#${a.rechnung}</span>` : ''}
                </div>
                ${a.beschreibung ? `<div class="hint">${esc(a.beschreibung)}</div>` : ''}
                ${liste(a.positionen).length ? `<div class="hint">${esc(posText(a.positionen))}</div>` : ''}
                <div class="zeile">${knoepfe.map((m) => `<button class="${m.status === 'storniert' ? 'danger' : 'ghost'} klein" data-auf-status="${m.status}" data-id="${a.id}">${esc(m.label)}</button>`).join('')}
                    ${a.status === 'abgeschlossen' && recht('rechnungen.erstellen') ? `<button class="primary klein" data-auf-rechnung="${a.id}">Rechnung stellen</button>` : ''}
                    ${neu && ['offen', 'in_arbeit', 'wartet_material', 'wartet_freigabe'].includes(a.status) ? `<button class="ghost klein" data-auf-bearbeiten="${a.id}">Bearbeiten</button>` : ''}
                    <button class="ghost klein" data-auf-verlauf="${a.id}">Verlauf</button></div>
            </div>`;
        }).join('')}</div>` : `<div class="card"><div class="leer">${d.alle ? 'Keine Aufträge.' : 'Dir ist gerade kein Auftrag zugewiesen.'}</div></div>`}`;
}

function auftragFormular(a) {
    blatt(`<h3>${a ? `Auftrag #${a.id} bearbeiten` : 'Neuer Auftrag'}</h3>
        <div class="grid g3"><label class="feld"><span>Kunde (optional)</span><select id="auf-kunde"><option value="">– ohne –</option>${K.kontakte.map((k) => `<option value="${k.id}" ${a && a.kontakt === k.id ? 'selected' : ''}>${esc(k.name)}</option>`).join('')}</select></label>
        <label class="feld"><span>Titel</span><input type="text" id="auf-titel" maxlength="80" value="${esc(a ? a.titel : '')}" placeholder="z. B. Motor überholen"></label>
        <label class="feld"><span>Fällig in Tagen (0 = ohne)</span><input type="number" id="auf-tage" min="0" max="60" value="0"></label></div>
        <label class="feld"><span>Beschreibung</span><textarea id="auf-text" maxlength="500">${esc(a ? a.beschreibung || '' : '')}</textarea></label>
        ${posEditor(a && a.positionen)}
        <div class="knoepfe"><button class="ghost" data-a="0">Abbrechen</button><button class="primary" id="auf-speichern" data-id="${a ? a.id : ''}">Speichern</button></div>`, 'breit');
}

// ---------------------------------------------------------------- Rechnungen
const RECHNUNG_CHIP = { offen: 'warn', bezahlt: 'gut', storniert: 'bad' };
async function vRechnungen() {
    const darfListe = buero() && recht('rechnungen.ansehen');
    const kopf = `<div class="zeile"><span class="hint" style="flex:1">Rechnungen gehen über das Rechnungssystem: Personen zahlen mit /rechnungen, im Tablet oder in der Handy-App; Firmen hier unter „Eingang“. Die enthaltene Umsatzsteuer geht an die Staatskasse.</span>
        ${recht('rechnungen.erstellen') ? '<button class="primary" data-re-neu="1">Rechnung stellen</button>' : ''}</div>`;
    if (!darfListe) return `${kopf}<div class="card"><div class="hint">Die Rechnungsübersicht siehst du am Büro-PC.</div></div>`;
    const r = await api('rechnungen.liste');
    if (!r.ok) return `${kopf}<div class="lade">${esc(r.meldung)}</div>`;
    K.rechnungen = r.daten;
    const aus = K.rechnungSicht === 'ausgang';
    const l = liste(aus ? r.daten.ausgang : r.daten.eingang);
    const offen = liste(r.daten.eingang).filter((b) => b.status === 'offen').length;
    return `${kopf}
        <div class="zeile"><button class="${aus ? 'primary' : 'ghost'} klein" data-re-sicht="ausgang">Ausgang</button><button class="${aus ? 'ghost' : 'primary'} klein" data-re-sicht="eingang">Eingang${offen ? ` (${offen} offen)` : ''}</button></div>
        <table class="tabelle"><thead><tr><th>#</th><th>${aus ? 'An' : 'Von'}</th><th>Betreff</th><th class="r">Betrag</th><th>Status</th><th>Datum</th><th></th></tr></thead><tbody>
        ${l.length ? l.map((b) => `<tr><td class="mono hint">${b.id}</td><td>${esc(aus ? b.empfaenger_name : b.job_label)}</td>
            <td>${esc(b.grund)}${b.auftrag ? `<div class="hint">Auftrag #${b.auftrag}</div>` : ''}${liste(b.positionen).length ? `<div class="hint">${esc(posText(b.positionen))}</div>` : ''}</td>
            <td class="r mono">${geld(b.betrag)}</td><td>${chip(b.status, RECHNUNG_CHIP[b.status])}</td><td class="mono hint">${datum(b.erstellt)}</td>
            <td><div class="aktionen">
                ${aus && b.status === 'offen' && recht('rechnungen.stornieren') ? `<button class="danger klein" data-re-storno="${b.id}">Stornieren</button>` : ''}
                ${!aus && b.status === 'offen' && recht('rechnungen.bezahlen') ? `<button class="primary klein" data-re-zahlen="${b.id}" data-betrag="${b.betrag}" data-name="${esc(b.job_label)}">Bezahlen</button>` : ''}
            </div></td></tr>`).join('') : leer(aus ? 'Noch keine Rechnungen gestellt.' : 'Keine Rechnungen an eure Firma.', 7)}</tbody></table>`;
}

async function rechnungFormular() {
    await kontakteLaden();
    blatt(`<h3>Rechnung stellen</h3>
        <div class="grid g2"><label class="feld"><span>Kunde</span>${kontaktAuswahl('re-kunde')}</label>
        <label class="feld"><span>Betreff</span><input type="text" id="re-grund" maxlength="200" placeholder="z. B. Reparatur Sultan RS"></label></div>
        ${posEditor()}
        <div class="hint">Zu einem Auftrag stellst du die Rechnung direkt beim Auftrag (Status „Abgeschlossen“).</div>
        <div class="knoepfe"><button class="ghost" data-a="0">Abbrechen</button><button class="primary" id="re-weiter">Weiter</button></div>`, 'breit');
}

// ---------------------------------------------------------------- Ereignisse
document.addEventListener('click', async (e) => {
    const t = e.target.closest('button');
    if (!t || t.disabled) return;
    const d = t.dataset;
    // Positionen
    if (d.posPlus) { $('#pos-liste').insertAdjacentHTML('beforeend', posZeile({ text: '', menge: 1, preis: 0 })); return; }
    if (d.posMinus) { if (document.querySelectorAll('.pos-zeile').length > 1) t.closest('.pos-zeile').remove(); summeNeu(); return; }
    // Finanzen
    if (d.fin) return finanzFormular(d.fin);
    if (t.id === 'fin-weiter') return finanzAbsenden();
    if (d.journal) { K.journalSeite = Math.max(0, K.journalSeite + Number(d.journal)); $('#journal').innerHTML = await journalHtml(); return; }
    // Kunden
    if (t.id === 'kd-person') {
        const ziel = Number($('#kd-ziel').value);
        if (!ziel) return;
        toast('Anfrage gesendet – die Person muss zustimmen.');
        return ausfuehren('kontakte.person', { ziel, lieferant: $('#kd-lieferant').checked });
    }
    if (d.kdFirma) return ausfuehren('kontakte.firma', { firma: Number(d.kdFirma) });
    if (d.kdBearbeiten) return kontaktFormular(K.kontakte.find((k) => k.id === Number(d.kdBearbeiten)));
    if (t.id === 'kd-speichern') {
        const r = await api('kontakte.speichern', { id: Number(d.id), telefon: $('#kd-tel').value.trim() || null, notiz: $('#kd-notiz').value, kunde: $('#kd-kunde').checked, lieferant: $('#kd-lief').checked });
        toast(r.meldung, r.ok ? 'ok' : 'fehler');
        if (r.ok) { blattZu(); await zeichnen(); }
        return;
    }
    if (d.kdWeg) {
        if (!(await frage(`${d.name} entfernen?`, 'Der Kontakt verschwindet aus der Liste. Rechnungen und Aufträge bleiben erhalten.', 'Entfernen', true))) return;
        return ausfuehren('kontakte.archivieren', { id: Number(d.kdWeg) });
    }
    // Angebote
    if (d.angNeu) { await kontakteLaden(); return angebotFormular(null); }
    if (d.angBearbeiten) return angebotFormular(liste(K.angebote.angebote).find((a) => a.id === Number(d.angBearbeiten)));
    if (t.id === 'ang-speichern') {
        const r = await api('angebote.speichern', { id: d.id ? Number(d.id) : null, kontakt: Number($('#ang-kunde').value), titel: $('#ang-titel').value, positionen: posLesen() });
        toast(r.meldung, r.ok ? 'ok' : 'fehler');
        if (r.ok) { blattZu(); await zeichnen(); }
        return;
    }
    if (d.angSenden) {
        const a = liste(K.angebote.angebote).find((x) => x.id === Number(d.angSenden));
        if (!(await frage(`Angebot #${a.id} senden?`, `${a.titel} über ${geld(a.summe)} an ${a.kunde}. Gültig ${K.angebote.gueltigTage} Tage. Danach lässt es sich nicht mehr ändern.`, 'Senden'))) return;
        return ausfuehren('angebote.senden', { id: a.id });
    }
    if (d.angLoeschen) { if (!(await frage('Entwurf löschen?', '', 'Löschen', true))) return; return ausfuehren('angebote.loeschen', { id: Number(d.angLoeschen) }); }
    if (d.angStatus) {
        const auftrag = d.angStatus === 'angenommen' && recht('auftraege.erstellen')
            ? await frage('Angebot angenommen', 'Gleich einen Auftrag mit diesen Positionen anlegen?', 'Ja, Auftrag anlegen') : false;
        if (d.angStatus === 'abgelehnt' && !(await frage('Angebot abgelehnt?', 'Der Kunde hat abgesagt.', 'Abgelehnt eintragen', true))) return;
        return ausfuehren('angebote.status', { id: Number(d.id), status: d.angStatus, auftrag });
    }
    // Aufträge
    if (d.aufNeu) return auftragFormular(null);
    if (d.aufBearbeiten) return auftragFormular(liste(K.auftraege.auftraege).find((a) => a.id === Number(d.aufBearbeiten)));
    if (t.id === 'auf-speichern') {
        const kunde = $('#auf-kunde').value;
        const r = await api('auftraege.speichern', { id: d.id ? Number(d.id) : null, kontakt: kunde ? Number(kunde) : null, titel: $('#auf-titel').value,
            beschreibung: $('#auf-text').value, faelligTage: Number($('#auf-tage').value) || 0, positionen: posLesen() });
        toast(r.meldung, r.ok ? 'ok' : 'fehler');
        if (r.ok) { blattZu(); await zeichnen(); }
        return;
    }
    if (d.aufStatus) {
        const a = liste(K.auftraege.auftraege).find((x) => x.id === Number(d.id));
        const label = (K.auftraege.labels || {})[d.aufStatus] || d.aufStatus;
        if (d.aufStatus === 'storniert' && !(await frage(`Auftrag #${a.id} stornieren?`, a.titel, 'Stornieren', true))) return;
        const r = await api('auftraege.status', { id: a.id, status: d.aufStatus });
        toast(r.ok ? r.meldung : `${label}: ${r.meldung}`, r.ok ? 'ok' : 'fehler');
        if (r.ok) await zeichnen();
        return;
    }
    if (d.aufRechnung) {
        const a = liste(K.auftraege.auftraege).find((x) => x.id === Number(d.aufRechnung));
        if (!(await frage(`Rechnung zu Auftrag #${a.id}?`, `${geld(a.summe)} an ${a.kunde || '–'} (${posText(a.positionen) || a.titel}).`, 'Rechnung stellen'))) return;
        return ausfuehren('rechnungen.erstellen', { auftrag: a.id });
    }
    if (d.aufVerlauf) {
        const r = await api('auftraege.verlauf', { id: Number(d.aufVerlauf) });
        if (!r.ok) return toast(r.meldung, 'fehler');
        const labels = K.auftraege.labels || {};
        return blatt(`<h3>Verlauf Auftrag #${esc(d.aufVerlauf)}</h3>
            <table class="tabelle"><tbody>${liste(r.daten).map((v) => `<tr><td class="mono hint">${datumZeit(v.zeit)}</td><td>${esc(v.akteur_name)}</td>
                <td>${v.von && v.von !== v.nach ? `${esc(labels[v.von] || v.von)} → ` : ''}${esc(labels[v.nach] || v.nach)}${v.notiz ? `<div class="hint">${esc(v.notiz)}</div>` : ''}</td></tr>`).join('')}</tbody></table>
            <label class="feld"><span>Notiz hinzufügen</span><input type="text" id="auf-notiz" maxlength="300"></label>
            <div class="knoepfe"><button class="ghost" data-a="0">Schließen</button><button class="primary" id="auf-notiz-los" data-id="${esc(d.aufVerlauf)}">Notiz speichern</button></div>`, 'breit');
    }
    if (t.id === 'auf-notiz-los') {
        const r = await api('auftraege.notiz', { id: Number(d.id), notiz: $('#auf-notiz').value });
        toast(r.meldung, r.ok ? 'ok' : 'fehler');
        if (r.ok) blattZu();
        return;
    }
    // Rechnungen
    if (d.reSicht) { K.rechnungSicht = d.reSicht; return zeichnen(); }
    if (d.reNeu) return rechnungFormular();
    if (t.id === 're-weiter') {
        const kontakt = Number($('#re-kunde').value), grund = $('#re-grund').value.trim(), positionen = posLesen();
        if (!kontakt) return toast('Kunden wählen.', 'fehler');
        const name = (K.kontakte.find((k) => k.id === kontakt) || {}).name;
        if (!(await frage('Rechnung stellen?', `${geld(posSumme(positionen))} an ${name}: ${grund}`, 'Rechnung stellen'))) return;
        return ausfuehren('rechnungen.erstellen', { kontakt, grund, positionen });
    }
    if (d.reStorno) { if (!(await frage(`Rechnung #${d.reStorno} stornieren?`, 'Der Kunde muss dann nichts mehr zahlen.', 'Stornieren', true))) return; return ausfuehren('rechnungen.stornieren', { id: Number(d.reStorno) }); }
    if (d.reZahlen) {
        if (!(await frage(`Rechnung #${d.reZahlen} bezahlen?`, `${geld(d.betrag)} vom Firmenkonto an „${d.name}“.`, 'Bezahlen'))) return;
        return ausfuehren('rechnungen.bezahlen', { id: Number(d.reZahlen) });
    }
});

function summeNeu() { const s = $('#pos-summe'); if (s) s.textContent = geld(posSumme(posLesen())); }

document.addEventListener('input', (e) => {
    if (e.target.closest('.pos-zeile')) summeNeu();
    if (e.target.id === 'kd-suche') firmaSuchen();
});

document.addEventListener('change', async (e) => {
    const t = e.target;
    if (t.id === 'j-kat') { K.journalKat = t.value; K.journalSeite = 0; $('#journal').innerHTML = await journalHtml(); return; }
    if (t.id === 'auf-alle') { K.alleAuftraege = t.checked; return zeichnen(); }
    if (t.dataset.aufZuweisen) {
        const r = await api('auftraege.zuweisen', { id: Number(t.dataset.aufZuweisen), cid: t.value || null });
        toast(r.meldung, r.ok ? 'ok' : 'fehler');
        return zeichnen();
    }
});
