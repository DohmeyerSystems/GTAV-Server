// Phase 7: Kundenaufträge aus der Stadt (NPC) mit Ruf, Kredite der Staatsbank, Anteile. Nutzt Helfer aus app.js/kontor.js.
'use strict';

const WA = { kredit: { betrag: 10000, wochen: 6 } };

Object.assign(I, {
    npc: '<path d="M9 3h6l1 3H8z"/><rect x="5" y="6" width="14" height="15" rx="2"/><path d="M9 12l2 2 4-4"/>',
    kredite: '<path d="M3 10 12 4l9 6"/><path d="M5 10v8M9 10v8M15 10v8M19 10v8M3 20h18"/>',
    anteile: '<path d="M12 3v9l7.5 4.5"/><circle cx="12" cy="12" r="9"/>',
});

const STERN = 'M12 3l2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1-4.4-4.3 6.1-.9z';
const HALB = 'M12 3v14l-5.4 2.9 1-6.1-4.4-4.3 6.1-.9z';
function sterneHtml(n) {
    let s = '';
    for (let i = 1; i <= 5; i++) {
        const voll = n >= i, halb = !voll && n >= i - 0.5;
        s += `<svg viewBox="0 0 24 24" width="16" height="16" aria-hidden="true" style="vertical-align:-2px"><path d="${STERN}" fill="${voll ? 'var(--firma)' : 'none'}" stroke="var(--firma)" stroke-width="1.6"/>${halb ? `<path d="${HALB}" fill="var(--firma)"/>` : ''}</svg>`;
    }
    return `<span title="Ruf ${n} von 5 Sternen">${s}</span>`;
}
const rate = (betrag, wochen, zins) => Math.ceil((betrag + Math.floor(betrag * zins * wochen + 0.5)) / wochen);

// ---------------------------------------------------------------- Kundenaufträge (NPC)
const NPC_STATUS = { angeboten: ['Anfrage', 'akzent'], angenommen: ['läuft', 'warn'], erledigt: ['erledigt', 'gut'] };
async function vNpc() {
    const r = await api('npc.liste');
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    const d = r.daten;
    const personen = liste(d.personen);
    const karte = (a, knoepfe) => `<div class="card"><div class="card-kopf"><h2>#${a.id} ${esc(a.titel)}</h2>${chip(...(NPC_STATUS[a.status] || [a.status]))}</div>
        <div class="hint">${esc(a.art)} · ${a.status === 'erledigt' ? `bezahlt ${geld(a.bezahlt)}` : `${geld(a.preis)} · Frist ${a.frist} Min.`}${a.status === 'angenommen' ? ` · ${esc(a.fahrerName || '')}, ${a.restMin >= 0 ? `noch ${a.restMin} Min.` : `${-a.restMin} Min. überfällig`}` : ''}${a.status === 'angeboten' ? ` · verfällt in ${Math.max(0, a.restMin)} Min.` : ''}</div>
        <ol class="npc-schritte">${liste(a.schritte).map((s) => `<li class="${s.erledigt ? 'hint erledigt' : ''}">${esc(s.text)}</li>`).join('')}</ol>
        <div class="zeile">${knoepfe}</div></div>`;
    return `<div class="grid g4">
            <div class="card stat"><span class="k">Ruf</span><span class="v">${sterneHtml(d.sterne)}</span><span class="s">${d.ruf} von 100 – pünktlich hebt, zu spät/abgebrochen senkt</span></div>
            <div class="card stat"><span class="k">Heute angenommen</span><span class="v">${d.heute.anzahl}<small> / ${d.heute.max}</small></span><span class="s">Kundenaufträge je Tag</span></div>
            <div class="card stat"><span class="k">Heute verdient</span><span class="v mono">${geld(d.heute.summe)}</span><span class="s">höchstens ${geld(d.heute.maxSumme)} am Tag</span></div>
            <div class="card stat ${d.dienst ? '' : 'warn'}"><span class="k">Dienst</span><span class="v">${d.dienst ? 'im Dienst' : 'nicht im Dienst'}</span><span class="s">Anfragen kommen nur, solange jemand Dienst hat</span></div>
        </div>
        ${!d.arten ? '<div class="hint">Eure Branche bekommt keine Kundenaufträge aus der Stadt.</div>' : ''}
        <h2>Anfragen</h2>
        <div class="grid g3">${liste(d.angebote).length ? liste(d.angebote).map((a) => karte(a, d.darf ? `${personen.length > 1 ? `<select data-npc-wer="${a.id}" style="max-width:180px">${personen.map((p) => `<option value="${esc(p.cid)}">${esc(p.name)}</option>`).join('')}</select>` : ''}
            <button class="primary klein" data-npc-annehmen="${a.id}">Annehmen</button>` : '<span class="hint">Annehmen darf die Schichtleitung.</span>')).join('')
            : '<div class="card"><div class="hint">Gerade keine Anfrage. Neue kommen etwa alle 12 Minuten, solange jemand im Dienst ist.</div></div>'}</div>
        <h2>Laufend</h2>
        <div class="grid g3">${liste(d.laufend).length ? liste(d.laufend).map((a) => karte(a, `${a.ort ? `<button class="ghost klein" data-wegpunkt="${a.ort.x}|${a.ort.y}">Ziel auf der Karte</button>` : ''}
            ${a.meiner || d.darf ? `<button class="danger klein" data-npc-abbrechen="${a.id}">Abbrechen</button>` : ''}`)).join('')
            : '<div class="card"><div class="hint">Nichts unterwegs.</div></div>'}</div>
        ${liste(d.fertig).length ? `<h2>Erledigt (3 Tage)</h2><div class="grid g3">${liste(d.fertig).map((a) => karte(a, '')).join('')}</div>` : ''}
        <div class="hint">Ablauf: annehmen → Ziel erscheint als Markierung auf der Karte → vor Ort [E]. Bezahlt wird nach dem letzten Schritt aufs Firmenkonto (abzüglich Umsatzsteuer); nach der Frist gibt es 60 %, nach der doppelten Frist nichts.</div>`;
}

// ---------------------------------------------------------------- Kredite
const KREDIT_STATUS = { pruefung: ['in Prüfung', 'akzent'], aktiv: ['läuft', 'gut'], inkasso: ['Inkasso', 'bad'], getilgt: ['getilgt', ''], abgelehnt: ['abgelehnt', 'bad'], abgeschrieben: ['ausgefallen', 'bad'] };
async function vKredite() {
    const r = await api('kredite.liste');
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    const d = r.daten, b = d.bedingungen;
    const k = WA.kredit;
    k.wochen = Math.min(b.laufzeit[1], Math.max(b.laufzeit[0], k.wochen));
    k.betrag = Math.max(b.minBetrag, Math.min(d.rahmen || b.minBetrag, k.betrag));
    const zins = Math.floor(k.betrag * b.zinsProWoche * k.wochen + 0.5);
    return `<div class="grid g2">
            <div class="card"><h2>Kredit beantragen</h2>
                ${d.rahmen > 0 ? `<div class="hint">Kreditrahmen <b class="mono">${geld(d.rahmen)}</b> (3 × durchschnittliche Wocheneinnahmen der letzten 4 Wochen). Zins ${String(b.zinsProWoche * 100).replace('.', ',')} % je Woche Laufzeit.</div>
                    <div class="grid g2"><label class="feld"><span>Betrag ($)</span><input type="number" id="kr-betrag" min="${b.minBetrag}" max="${d.rahmen}" step="500" value="${k.betrag}"></label>
                    <label class="feld"><span>Laufzeit (Wochen)</span><input type="number" id="kr-wochen" min="${b.laufzeit[0]}" max="${b.laufzeit[1]}" value="${k.wochen}"></label></div>
                    <label class="feld"><span>Zweck (optional)</span><input type="text" id="kr-zweck" maxlength="120" placeholder="z. B. Lieferwagen, neue Filiale"></label>
                    <div class="summe"><span class="hint">Zinsen</span><span class="mono">${geld(zins)}</span><span class="hint">Zurück gesamt</span><span class="mono">${geld(k.betrag + zins)}</span>
                        <span class="hint">Wochenrate</span><span class="mono"><b>${geld(rate(k.betrag, k.wochen, b.zinsProWoche))}</b></span></div>
                    ${k.betrag > b.freigabeAb ? `<div class="hint">Über ${geld(b.freigabeAb)} prüft die Bank den Antrag persönlich.</div>` : ''}
                    <div class="zeile">${d.darf ? '<button class="primary" id="kr-beantragen">Beantragen</button>' : '<span class="hint">Beantragen darf nur, wer das Recht „Kredite“ hat.</span>'}</div>`
                : `<div class="hint">${esc(d.grund || 'Zurzeit kein Kredit möglich.')}</div>`}
            </div>
            <div class="card"><h2>Bedingungen</h2>
                <div class="hint">Die Rate wird wöchentlich vom Firmenkonto eingezogen (Tilgung und Zins getrennt im Journal). Reicht das Konto nicht: Mahnung mit ${Math.round(b.verzugszins * 100)} % Verzugszins auf die Restschuld,
                    ab Mahnstufe ${b.inkassoAb} Pfändung des Kontos, ab Stufe ${b.insolvenzAb} Insolvenz der Firma. Sondertilgung jederzeit ohne Gebühr.</div>
                <div class="hint">Firmenkonto: <b class="mono">${geld(d.konto)}</b></div></div>
        </div>
        <h2>Kredite</h2>
        <table class="tabelle"><thead><tr><th>#</th><th>Betrag</th><th>Rate</th><th>Rest</th><th>Nächste Rate</th><th>Status</th><th></th></tr></thead><tbody>
        ${liste(d.kredite).length ? liste(d.kredite).map((x) => `<tr><td class="mono">${x.id}</td><td class="mono">${geld(x.betrag)}<div class="hint">${x.wochen} Wochen${x.zweck ? ` · ${esc(x.zweck)}` : ''}</div></td>
            <td class="mono">${geld(x.rate)}</td><td class="mono">${geld(x.rest)}</td><td>${x.status === 'aktiv' || x.status === 'inkasso' ? datum(x.faellig) : '–'}${x.mahnstufe ? `<div class="hint">Mahnstufe ${x.mahnstufe}</div>` : ''}</td>
            <td>${chip(...(KREDIT_STATUS[x.status] || [x.status]))}</td>
            <td>${d.darf && (x.status === 'aktiv' || x.status === 'inkasso') ? `<button class="ghost klein" data-kr-tilgen="${x.id}" data-rest="${x.rest}">Komplett tilgen</button>` : ''}</td></tr>`).join('')
            : leer('Noch keine Kredite.', 7)}</tbody></table>`;
}

// ---------------------------------------------------------------- Anteile
async function vAnteile() {
    const r = await api('anteile.liste');
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    const d = r.daten;
    if (!d.ag) {
        return `<div class="card"><h2>Einzelunternehmen</h2>
            <div class="hint">Als Anteilsgesellschaft hat die Firma ${d.anzahl} Anteile. Du kannst Anteile an Mitspieler verkaufen (Kapital, Partner), Gewinne ausschütten,
            und wer mehr als die Hälfte hält, ist Inhaber/in. Die Umwandlung kostet ${geld(d.umwandlung)} (Handelsregister) und lässt sich nicht rückgängig machen.</div>
            <div class="zeile">${d.inhaber && buero() ? '<button class="primary" id="an-umwandeln">In Anteilsgesellschaft umwandeln</button>' : '<span class="hint">Umwandeln kann nur der Inhaber am Büro-PC.</span>'}</div></div>`;
    }
    const halter = liste(d.halter);
    const nahe = d.meine > 0 ? liste(await nui('nahe', { radius: 5 })) : [];
    return `<div class="grid g2">
            <div class="card"><h2>Anteilseigner <span class="count">${halter.length} / ${d.maxHalter}</span></h2>
                <table class="tabelle"><tbody>${halter.map((h) => `<tr><td>${esc(h.name)}${h.anteile * 2 > d.anzahl ? ` ${chip('Mehrheit', 'akzent')}` : ''}</td>
                    <td class="mono">${h.anteile}</td><td style="width:40%"><div class="balken"><span style="width:${h.prozent}%"></span></div></td></tr>`).join('')}</tbody></table>
                <div class="hint">Du hältst <b>${d.meine}</b> von ${d.anzahl} Anteilen. Wer mehr als ${d.anzahl / 2} hält, ist Inhaber/in. Anteile ohne Mitgliedschaft: Befehl /anteile.</div></div>
            <div class="card"><h2>Anteile verkaufen</h2>
                ${d.meine > 0 ? `${nahe.length ? `<div class="grid g3"><label class="feld"><span>Käufer (neben dir)</span><select id="an-ziel">${nahe.map((p) => `<option value="${p.id}">Person ${p.id} (${String(p.abstand).replace('.', ',')} m)</option>`).join('')}</select></label>
                    <label class="feld"><span>Anzahl</span><input type="number" id="an-anzahl" min="1" max="${d.meine}" value="1"></label>
                    <label class="feld"><span>Preis gesamt ($)</span><input type="number" id="an-preis" min="0" step="100" value="0"></label></div>
                    <div class="zeile"><button class="primary" id="an-verkaufen">Angebot machen</button></div>` : '<div class="hint">Der Käufer muss neben dir stehen.</div>'}` : '<div class="hint">Du hältst keine Anteile.</div>'}
                ${d.inhaber && buero() ? `<h2>Ausschüttung</h2><div class="hint">Firmenkonto <b class="mono">${geld(d.konto)}</b> · wird anteilig an alle ausgezahlt (auch offline).</div>
                    <div class="zeile"><input type="number" id="an-betrag" min="${d.anzahl}" step="${d.anzahl}" placeholder="Betrag ($)" style="max-width:180px"><button class="ghost" id="an-ausschuetten">Ausschütten</button></div>` : ''}
            </div>
        </div>
        ${liste(d.handel).length ? `<h2>Letzte Verkäufe</h2><table class="tabelle"><thead><tr><th>Datum</th><th>Von</th><th>An</th><th>Anteile</th><th>Preis</th></tr></thead><tbody>
            ${liste(d.handel).map((h) => `<tr><td>${datum(h.zeit)}</td><td>${esc(h.vonName)}</td><td>${esc(h.anName)}</td><td class="mono">${h.anteile}</td><td class="mono">${geld(h.preis)}</td></tr>`).join('')}</tbody></table>` : ''}`;
}

document.addEventListener('click', async (e) => {
    const t = e.target.closest('button');
    if (!t || t.disabled) return;
    const d = t.dataset;
    if (d.npcAnnehmen) {
        const sel = document.querySelector(`[data-npc-wer="${d.npcAnnehmen}"]`);
        return ausfuehren('npc.annehmen', { id: Number(d.npcAnnehmen), cid: sel ? sel.value : null });
    }
    if (d.npcAbbrechen) {
        if (!(await frage(`Auftrag #${d.npcAbbrechen} abbrechen?`, 'Der Kunde ist verärgert – der Ruf der Firma sinkt.', 'Abbrechen', true))) return;
        return ausfuehren('npc.abbrechen', { id: Number(d.npcAbbrechen) });
    }
    if (t.id === 'kr-beantragen') {
        const betrag = Number($('#kr-betrag').value), wochen = Number($('#kr-wochen').value);
        WA.kredit = { betrag, wochen };
        if (!(await frage(`Kredit über ${geld(betrag)} beantragen?`, `${wochen} Wochenraten zu je etwa ${geld(rate(betrag, wochen, 0.015))}, eingezogen vom Firmenkonto. Bei Zahlungsausfall droht Pfändung und Insolvenz.`, 'Beantragen'))) return;
        return ausfuehren('kredite.beantragen', { betrag, wochen, zweck: $('#kr-zweck').value });
    }
    if (d.krTilgen) {
        if (!(await frage(`Kredit #${d.krTilgen} komplett tilgen?`, `${geld(Number(d.rest))} vom Firmenkonto an die Staatsbank.`, 'Tilgen'))) return;
        return ausfuehren('kredite.tilgen', { id: Number(d.krTilgen) });
    }
    if (t.id === 'an-umwandeln') {
        if (!(await frage('In Anteilsgesellschaft umwandeln?', 'Die Gebühr geht vom Firmenkonto ab. Danach entscheidet die Mehrheit der Anteile, wem die Firma gehört – das lässt sich nicht rückgängig machen.', 'Umwandeln', true))) return;
        return ausfuehren('anteile.umwandeln', {});
    }
    if (t.id === 'an-verkaufen') {
        const anzahl = Number($('#an-anzahl').value), preis = Number($('#an-preis').value);
        if (!(await frage(`${anzahl} Anteile für ${geld(preis)} anbieten?`, 'Die Person muss zustimmen; der Preis geht direkt von ihrem Bankkonto auf deins.', 'Anbieten'))) return;
        return ausfuehren('anteile.verkaufen', { ziel: Number($('#an-ziel').value), anzahl, preis });
    }
    if (t.id === 'an-ausschuetten') {
        const betrag = Number($('#an-betrag').value);
        if (!(await frage(`${geld(betrag)} ausschütten?`, 'Vom Firmenkonto an alle Anteilseigner, anteilig.', 'Ausschütten'))) return;
        return ausfuehren('anteile.ausschuetten', { betrag });
    }
});

document.addEventListener('change', (e) => {
    const t = e.target;
    if (t.id === 'kr-betrag' || t.id === 'kr-wochen') {
        WA.kredit = { betrag: Number($('#kr-betrag').value) || 0, wochen: Number($('#kr-wochen').value) || 2 };
        zeichnen();
    }
});
