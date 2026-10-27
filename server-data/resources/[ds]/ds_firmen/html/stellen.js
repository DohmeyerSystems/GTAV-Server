// Phase 11: Stellenanzeigen und Bewerbungen (Recht „personal.einstellen“). Anzeigen erscheinen in der Handy-App „Firmen“
// und auf der Website. Eine Zusage stellt niemanden ein – eingestellt wird persönlich unter Personal. Nutzt Helfer aus app.js/kontor.js.
'use strict';

const ST = { daten: null };

Object.assign(I, {
    stellen: '<path d="M4 7h16v12H4z"/><path d="M9 7V5h6v2M4 12h16M11 12v2h2v-2"/>',
});

const B_STATUS = { offen: ['eingegangen', 'akzent'], gespraech: ['Gespräch', 'akzent'], angenommen: ['Zusage', 'gut'], abgelehnt: ['Absage', 'bad'], zurueckgezogen: ['zurückgezogen', ''] };

async function vStellen() {
    const r = await api('stellen.liste');
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    const d = ST.daten = r.daten;
    const st = liste(d.stellen), bw = liste(d.bewerbungen);
    const offen = st.filter((s) => s.status === 'offen').length;
    const titel = Object.fromEntries(st.map((s) => [s.id, s.titel]));
    return `<div class="zeile"><span class="hint" style="flex:1">Offene Stellen stehen im Handy (App „Firmen“) und auf der Website. Bewerbungen beantwortet ihr hier – die Antwort geht per Mail an die Person. Eingestellt wird danach persönlich unter „Personal“.</span>
            <button class="primary" id="st-neu" ${offen >= d.maxOffen ? 'disabled' : ''}>Stelle ausschreiben</button></div>
        <h2>Bewerbungen</h2>
        <table class="tabelle"><thead><tr><th>Person</th><th>Stelle</th><th>Bewerbung</th><th>Status</th><th></th></tr></thead><tbody>
        ${bw.length ? bw.map((b) => `<tr><td style="white-space:nowrap"><b>${esc(b.name)}</b>${b.nummer ? `<div class="hint mono">${esc(b.nummer)}</div>` : ''}<div class="hint">${datumZeit(b.zeit)}</div></td>
            <td>${esc(b.titel || titel[b.stelle] || '–')}</td>
            <td style="max-width:420px"><div style="white-space:pre-wrap">${esc(b.text)}</div>${b.antwort ? `<div class="hint">Antwort: ${esc(b.antwort)}${b.bearbeitet_von ? ` (${esc(b.bearbeitet_von)})` : ''}</div>` : ''}</td>
            <td>${chip(...(B_STATUS[b.status] || [b.status]))}</td>
            <td><div class="aktionen">${b.status === 'offen' ? `<button class="ghost klein" data-st-ent="${b.id}" data-status="gespraech">Einladen</button>` : ''}
                ${b.status === 'offen' || b.status === 'gespraech' ? `<button class="primary klein" data-st-ent="${b.id}" data-status="angenommen">Zusage</button><button class="danger klein" data-st-ent="${b.id}" data-status="abgelehnt">Absage</button>` : ''}</div></td></tr>`).join('')
            : leer('Noch keine Bewerbungen.', 5)}</tbody></table>
        <h2>Stellenanzeigen <span class="hint">${offen} von ${d.maxOffen} offen</span></h2>
        <div class="grid g2">${st.length ? st.map((s) => `<div class="card"><div class="card-kopf"><h2>${esc(s.titel)}</h2>${chip(s.status === 'offen' ? 'online' : 'geschlossen', s.status === 'offen' ? 'gut' : '')}</div>
            <div style="white-space:pre-wrap">${esc(s.text)}</div>
            <div class="hint">${s.rolleText ? `Rolle: ${esc(s.rolleText.name)} · ${geld(s.rolleText.lohn)} je 10 Min. · ` : ''}seit ${datum(s.erstellt)} · ${esc(s.erstellt_von)}</div>
            ${s.status === 'offen' ? `<div class="zeile"><button class="ghost klein" data-st-bearbeiten="${s.id}">Bearbeiten</button><button class="danger klein" data-st-schliessen="${s.id}">Schließen</button></div>` : ''}</div>`).join('')
            : '<div class="card"><div class="hint">Noch keine Stellenanzeigen.</div></div>'}</div>`;
}

function stelleFormular(s = {}) {
    const d = ST.daten;
    if (!d) return;
    const g = d.grenzen;
    blatt(`<h3>${s.id ? 'Stellenanzeige bearbeiten' : 'Stelle ausschreiben'}</h3>
        <label class="feld"><span>Titel (${g.titel[0]}–${g.titel[1]} Zeichen)</span><input type="text" id="st-titel" maxlength="${g.titel[1]}" value="${esc(s.titel || '')}" placeholder="z. B. Barista (Abendschicht)"></label>
        <label class="feld"><span>Beschreibung (öffentlich, ${g.text[0]}–${g.text[1]} Zeichen)</span><textarea id="st-text" maxlength="${g.text[1]}" style="height:140px;padding:8px 10px" placeholder="Aufgaben, Arbeitszeiten, was ihr erwartet, was ihr bietet">${esc(s.text || '')}</textarea></label>
        <label class="feld"><span>Rolle bei Einstellung (optional, zeigt den Lohn an)</span><select id="st-rolle"><option value="0">– keine Angabe –</option>
            ${liste(d.rollen).map((r) => `<option value="${r.id}" ${r.id === s.rolle ? 'selected' : ''}>${esc(r.name)} (${geld(r.lohn)} je 10 Min.)</option>`).join('')}</select></label>
        <div class="knoepfe"><button class="ghost" data-a="0">Abbrechen</button><button class="primary" id="st-speichern" data-id="${s.id || ''}">Veröffentlichen</button></div>`, 'breit');
}

async function entscheiden(id, status) {
    const art = { gespraech: ['Zum Gespräch einladen', 'Zum Beispiel wann und wo ihr euch trefft.', 'Einladen'], angenommen: ['Zusage schicken', 'Die Person soll ins Büro kommen – dort stellt ihr sie unter „Personal“ ein.', 'Zusage senden'], abgelehnt: ['Absage schicken', 'Optional eine kurze, freundliche Begründung.', 'Absage senden'] }[status];
    blatt(`<h3>${art[0]}</h3><p class="hint">${esc(art[1])}</p>
        <label class="feld"><span>Nachricht an die Person (optional, max. ${ST.daten.grenzen.antwort} Zeichen)</span><textarea id="st-antwort" maxlength="${ST.daten.grenzen.antwort}" style="height:90px;padding:8px 10px"></textarea></label>
        <div class="knoepfe"><button class="ghost" data-a="0">Abbrechen</button><button class="${status === 'abgelehnt' ? 'danger' : 'primary'}" id="st-ent-ok" data-id="${id}" data-status="${status}">${art[2]}</button></div>`);
}

document.addEventListener('click', async (e) => {
    const t = e.target.closest('button');
    if (!t || t.disabled) return;
    const d = t.dataset;
    if (t.id === 'st-neu') return stelleFormular();
    if (d.stBearbeiten) return stelleFormular(liste(ST.daten && ST.daten.stellen).find((s) => s.id === Number(d.stBearbeiten)) || {});
    if (t.id === 'st-speichern') {
        const daten = { titel: $('#st-titel').value.trim(), text: $('#st-text').value.trim(), rolle: Number($('#st-rolle').value) || 0 };
        if (d.id) daten.id = Number(d.id);
        blattZu();
        return ausfuehren('stellen.speichern', daten);
    }
    if (d.stSchliessen) {
        if (!(await frage('Stelle schließen?', 'Die Anzeige verschwindet aus Handy und Website. Offene Bewerbungen bekommen automatisch eine Absage.', 'Schließen', true))) return;
        return ausfuehren('stellen.schliessen', { id: Number(d.stSchliessen) });
    }
    if (d.stEnt) return entscheiden(Number(d.stEnt), d.status);
    if (t.id === 'st-ent-ok') {
        const antwort = $('#st-antwort').value.trim();
        blattZu();
        return ausfuehren('bewerbung.entscheiden', { id: Number(d.id), status: d.status, antwort });
    }
});
