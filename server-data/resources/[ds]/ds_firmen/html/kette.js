// Phase 8: Lieferkette (Rezepte, Bezugsquellen, Abnehmer), Lieferverträge, Bewertungen. Nutzt Helfer aus app.js/kontor.js/wachstum.js.
'use strict';

const KE = { vertrag: null };

Object.assign(I, {
    kette: '<circle cx="5" cy="12" r="2.5"/><circle cx="12" cy="6" r="2.5"/><circle cx="19" cy="12" r="2.5"/><circle cx="12" cy="18" r="2.5"/><path d="M7 11l3-3M14 8l3 3M17 13l-3 3M10 16l-3-3"/>',
    vertraege: '<path d="M7 3h7l5 5v13H7z"/><path d="M14 3v5h5M10 13h6M10 17h4"/>',
    bewertungen: '<path d="M12 3l2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1-4.4-4.3 6.1-.9z"/>',
});

// ---------------------------------------------------------------- Lieferkette
async function vKette() {
    const r = await api('kette.daten');
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    const d = r.daten;
    const rz = liste(d.rezepte), q = liste(d.quellen), ab = liste(d.abnehmer);
    if (!rz.length) return '<div class="card"><div class="hint">Eure Branche stellt nichts her – eine Lieferkette gibt es für Höfe, Mühlen, Brauereien, Weingüter, Bäckereien und Gastronomie.</div></div>';
    return `<h2>Was ihr herstellen könnt</h2>
        <table class="tabelle"><thead><tr><th>Rezept</th><th>Ergibt</th><th>Zutaten (Lager / je Durchgang)</th><th class="r">Durchgänge möglich</th></tr></thead><tbody>
        ${rz.map((x) => `<tr><td>${esc(x.label)}</td><td>${x.menge}× ${esc(x.itemLabel)}</td>
            <td>${liste(x.zutaten).map((z) => `<span class="${z.bestand < z.je ? 'bad-text' : ''}">${esc(z.label)} <span class="mono">${z.bestand}/${z.je}</span></span>`).join(' · ')}</td>
            <td class="r">${x.moeglich > 0 ? `<b class="mono">${x.moeglich}</b>` : chip('Zutaten fehlen', 'bad')}</td></tr>`).join('')}</tbody></table>
        <h2>Woher die Zutaten kommen</h2>
        <div class="grid g3">${q.map((z) => `<div class="card"><div class="card-kopf"><h2>${esc(z.label)}</h2>${chip(`Lager ${z.bestand}`, z.bestand > 0 ? 'gut' : 'warn')}</div>
            ${z.grosshandel != null ? `<div class="hint">Großhandel: <b class="mono">$ ${z.grosshandel.toLocaleString('de-DE', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</b> je Stück (+ Lieferung)</div>` : '<div class="hint">Nicht im Großhandel eurer Branche.</div>'}
            ${liste(z.angebote).length ? `<div class="hint">Firmen mit Firmenpreis:</div>${liste(z.angebote).map((a) => `<div class="zeile" style="justify-content:space-between"><span>${esc(a.name)}</span><span class="mono">${geld(a.preis)} · ${a.lager} da</span></div>`).join('')}` : ''}
            ${liste(z.hersteller).length ? `<div class="hint">Stellt her: ${liste(z.hersteller).map((h) => esc(h.name)).join(', ')}</div>` : ''}
            <div class="zeile">${recht('einkauf.bestellen') ? `<button class="ghost klein" data-tab="einkauf">Bestellen</button>` : ''}${recht('vertraege.verwalten') && liste(z.angebote).length ? `<button class="ghost klein" data-ke-vertrag="${esc(z.item)}" data-lieferant="${z.angebote[0].firma}" data-preis="${z.angebote[0].preis}">Liefervertrag</button>` : ''}</div>
        </div>`).join('')}</div>
        ${ab.length ? `<h2>Wer eure Waren braucht</h2><div class="grid g3">${ab.map((a) => `<div class="card"><div class="card-kopf"><h2>${esc(a.label)}</h2>${chip(`Lager ${a.bestand}`)}</div>
            <div class="hint">${a.b2b ? `Euer Firmenpreis: <b class="mono">${geld(a.b2b)}</b>` : 'Noch kein Firmenpreis – unter Lager → Artikel setzen, damit andere bei euch bestellen können.'}</div>
            <div class="hint">Mögliche Abnehmer: ${liste(a.firmen).map((x) => esc(x.name)).join(', ')}</div></div>`).join('')}</div>` : ''}`;
}

// ---------------------------------------------------------------- Lieferverträge
const V_STATUS = { angeboten: ['angeboten', 'akzent'], aktiv: ['läuft', 'gut'], gekuendigt: ['gekündigt', ''], beendet: ['beendet', ''], abgelehnt: ['abgelehnt', 'bad'], zurueckgezogen: ['zurückgezogen', ''] };
async function vVertraege() {
    const r = await api('vertraege.liste');
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    const d = KE.daten = r.daten;
    const l = liste(d.vertraege);
    return `<div class="zeile"><span class="hint" style="flex:1">Lieferverträge erzeugen zu jedem Termin automatisch eine Bestellung beim Lieferanten (Einkauf → Eingehende Bestellungen). Liefert er nicht innerhalb von ${d.grenzen.lieferfristStunden} Stunden, zahlt er die vereinbarte Vertragsstrafe und sein Ruf sinkt.</span>
            ${d.darf ? '<button class="primary" id="ke-neu">Vertrag anbieten</button>' : ''}</div>
        <table class="tabelle"><thead><tr><th>#</th><th>Partner</th><th>Ware</th><th>Rhythmus</th><th>Laufzeit</th><th>Status</th><th></th></tr></thead><tbody>
        ${l.length ? l.map((v) => `<tr><td class="mono hint">${v.id}</td><td>${esc(v.partner)}<div class="hint">${v.rolle === 'kaeufer' ? 'ihr kauft' : 'ihr liefert'} · nach ${esc(v.ziel)}</div></td>
            <td>${v.menge}× ${esc(v.label)} <span class="hint mono">à ${geld(v.preis)}</span><div class="hint">je Lieferung ${geld(v.menge * v.preis)} · Strafe ${v.strafe} %</div></td>
            <td>alle ${v.rhythmus} Tag(e)${v.status === 'aktiv' ? `<div class="hint">nächste ${datumZeit(v.naechste)}</div>` : ''}</td>
            <td>${v.wochen} Wochen${v.bis ? `<div class="hint">bis ${datum(v.bis)}</div>` : ''}<div class="hint">${v.lieferungen} geliefert${v.ausfaelle ? `, ${v.ausfaelle} ausgefallen` : ''}</div></td>
            <td>${chip(...(V_STATUS[v.status] || [v.status]))}</td>
            <td><div class="aktionen">${d.darf && v.status === 'angeboten' && v.rolle === 'lieferant' ? `<button class="primary klein" data-ke-annehmen="${v.id}">Annehmen</button>` : ''}
                ${d.darf && (v.status === 'angeboten' || v.status === 'aktiv') ? `<button class="danger klein" data-ke-beenden="${v.id}" data-art="${v.status === 'aktiv' ? 'kündigen' : v.rolle === 'lieferant' ? 'ablehnen' : 'zurückziehen'}">${v.status === 'aktiv' ? 'Kündigen' : v.rolle === 'lieferant' ? 'Ablehnen' : 'Zurückziehen'}</button>` : ''}</div></td></tr>`).join('')
            : leer('Noch keine Lieferverträge.', 7)}</tbody></table>`;
}

function vertragFormular(vorgabe = {}) {
    const d = KE.daten;
    if (!d) return;
    const g = d.grenzen, fl = liste(d.flaechen), fi = liste(d.firmen);
    if (!fl.length) return toast('Ohne Gewerbefläche gibt es kein Lager, in das geliefert werden kann.', 'fehler');
    blatt(`<h3>Liefervertrag anbieten</h3>
        <div class="grid g2"><label class="feld"><span>Lieferant</span><select id="kv-lieferant">${fi.map((x) => `<option value="${x.id}" ${x.id === Number(vorgabe.lieferant) ? 'selected' : ''}>${esc(x.name)} (${esc(x.branche)})</option>`).join('')}</select></label>
        <label class="feld"><span>Lieferung an</span>${flaechenAuswahl('kv-ziel', fl, fl[0].id)}</label></div>
        <div class="grid g3"><label class="feld"><span>Ware (Item-Name)</span><input type="text" id="kv-item" maxlength="60" value="${esc(vorgabe.item || '')}" placeholder="z. B. getreide"></label>
        <label class="feld"><span>Menge je Lieferung</span><input type="number" id="kv-menge" min="1" max="${g.maxMenge}" value="20"></label>
        <label class="feld"><span>Preis je Stück ($)</span><input type="number" id="kv-preis" min="1" value="${Number(vorgabe.preis) || 1}"></label></div>
        <div class="grid g3"><label class="feld"><span>Alle X Tage</span><input type="number" id="kv-rhythmus" min="${g.rhythmus[0]}" max="${g.rhythmus[1]}" value="2"></label>
        <label class="feld"><span>Laufzeit (Wochen)</span><input type="number" id="kv-wochen" min="${g.wochen[0]}" max="${g.wochen[1]}" value="4"></label>
        <label class="feld"><span>Vertragsstrafe bei Ausfall (%)</span><input type="number" id="kv-strafe" min="0" max="${g.strafeMax}" value="10"></label></div>
        <div class="hint">Der Lieferant muss zustimmen. Bezahlt wird jede Lieferung per Rechnung wie eine normale Bestellung.</div>
        <div class="knoepfe"><button class="ghost" data-a="0">Abbrechen</button><button class="primary" id="kv-senden">Anbieten</button></div>`, 'breit');
}

// ---------------------------------------------------------------- Bewertungen
async function vBewertungen() {
    const r = await api('bewertungen.liste');
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    const d = r.daten;
    const max = Math.max(1, ...d.verteilung);
    return `<div class="grid g2">
            <div class="card"><h2>Kundenbewertungen</h2>
                <div class="zeile"><span class="v" style="font-size:34px;font-weight:800">${String(d.schnitt).replace('.', ',')}</span>${sterneHtml(Math.round(d.schnitt * 2) / 2)}<span class="hint">${d.anzahl} Bewertung${d.anzahl === 1 ? '' : 'en'}</span></div>
                ${[5, 4, 3, 2, 1].map((s) => `<div class="zeile"><span class="mono" style="width:18px">${s}</span><div class="balken" style="flex:1"><span style="width:${d.verteilung[s - 1] * 100 / max}%"></span></div><span class="mono hint" style="width:32px;text-align:right">${d.verteilung[s - 1]}</span></div>`).join('')}
            </div>
            <div class="card"><h2>Ruf</h2><div class="zeile">${sterneHtml(d.sterne)}<span class="hint">${d.ruf} von 100</span></div>
                <div class="hint">Bewerten können Kunden nach einem Einkauf, Restaurantbesuch oder einer bezahlten Rechnung (/bewerten), einmal pro Woche. 5 Sterne heben den Ruf um 2, 1 Stern senkt ihn um 2.</div></div>
        </div>
        <h2>Neueste</h2>
        ${liste(d.liste).length ? `<div class="grid g2">${liste(d.liste).map((b) => `<div class="card"><div class="card-kopf"><h2>${esc(b.name)}</h2>${sterneHtml(b.sterne)}</div>
            ${b.text ? `<div>„${esc(b.text)}“</div>` : ''}<div class="hint">${esc(b.anlass || '')} · ${datum(b.zeit)}</div></div>`).join('')}</div>` : '<div class="card"><div class="hint">Noch keine Bewertungen.</div></div>'}`;
}

document.addEventListener('click', async (e) => {
    const t = e.target.closest('button');
    if (!t || t.disabled) return;
    const d = t.dataset;
    if (t.id === 'ke-neu') return vertragFormular();
    if (d.keVertrag) {
        if (!KE.daten) { const r = await api('vertraege.liste'); if (r.ok) KE.daten = r.daten; }
        return vertragFormular({ item: d.keVertrag, lieferant: d.lieferant, preis: d.preis });
    }
    if (t.id === 'kv-senden') {
        const daten = { lieferant: Number($('#kv-lieferant').value), standort: Number($('#kv-ziel').value), item: $('#kv-item').value.trim(), menge: Number($('#kv-menge').value),
            preis: Number($('#kv-preis').value), rhythmus: Number($('#kv-rhythmus').value), wochen: Number($('#kv-wochen').value), strafe: Number($('#kv-strafe').value) };
        if (!(await frage('Liefervertrag anbieten?', `${daten.menge}× ${daten.item} alle ${daten.rhythmus} Tage zu ${geld(daten.preis)} je Stück, ${daten.wochen} Wochen. Jede Lieferung kostet ${geld(daten.menge * daten.preis)} (per Rechnung).`, 'Anbieten'))) return;
        blattZu();
        return ausfuehren('vertraege.anbieten', daten);
    }
    if (d.keAnnehmen) {
        if (!(await frage(`Vertrag #${d.keAnnehmen} annehmen?`, 'Ab jetzt entsteht zu jedem Termin eine Bestellung. Wer nicht pünktlich liefert, zahlt die Vertragsstrafe.', 'Annehmen'))) return;
        return ausfuehren('vertraege.annehmen', { id: Number(d.keAnnehmen) });
    }
    if (d.keBeenden) {
        if (!(await frage(`Vertrag #${d.keBeenden} ${d.art}?`, 'Der Partner bekommt eine Mail. Eine schon erzeugte Bestellung bleibt bestehen.', d.art.charAt(0).toUpperCase() + d.art.slice(1), true))) return;
        return ausfuehren('vertraege.beenden', { id: Number(d.keBeenden) });
    }
});
