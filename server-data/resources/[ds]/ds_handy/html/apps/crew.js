// Crew: Gang-App (ds_gangs). Ohne Gang: Einladungen und Gründungsantrag. Mit Gang: Gebiete, Mitglieder, Kasse.
'use strict';

APPS.crew = { name: 'Crew', klasse: 'g-crew', icon: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 2 4 5v6c0 5 3.4 9.4 8 11 4.6-1.6 8-6 8-11V5zm0 4.2a2.6 2.6 0 1 1 0 5.2 2.6 2.6 0 0 1 0-5.2zM7.6 16c.6-2 2.4-3.2 4.4-3.2s3.8 1.2 4.4 3.2c-1.2 1.4-2.7 2.4-4.4 3-1.7-.6-3.2-1.6-4.4-3z"/></svg>' };

const CREW = { d: null };
const ASTATUS = { offen: 'In Prüfung', angenommen: 'Genehmigt', abgelehnt: 'Abgelehnt' };
const geldText = (v) => `$${Number(v || 0).toLocaleString('de-DE')}`;

function crewOhneGang(d) {
    const ein = liste(d.einladungen);
    const a = d.antrag;
    const offen = a && a.status === 'offen';
    return `<div class="kopf"><div class="zeile"><span></span><button class="link" data-act="crewNeu">Aktualisieren</button></div><h1>Crew</h1></div>
        <div class="inhalt">
            ${d.andereGang ? `<div class="gruppe"><div class="reihe" style="cursor:default"><div class="label"><b>${esc(d.andereGang)}</b><small>Diese Gang wird nicht über die App verwaltet.</small></div></div></div>` : ''}
            ${ein.length ? `<div class="gruppe-titel">Einladungen</div><div class="gruppe">${ein.map((e) => `<div class="reihe" style="cursor:default">
                <span class="crew-punkt" style="background:${esc(e.hex)}"></span><div class="label"><b>${esc(e.label)}</b><small>von ${esc(e.von)} · ${esc(zeitRelativ(e.zeit))}</small></div>
                <button class="link rot" data-act="crewAntwort" data-arg="${esc(e.gang)}|0">Nein</button><button class="link" data-act="crewAntwort" data-arg="${esc(e.gang)}|1" style="margin-left:0.8em;font-weight:600">Annehmen</button></div>`).join('')}</div>` : ''}
            ${a ? `<div class="gruppe-titel">Dein Antrag</div><div class="gruppe"><div class="reihe" style="cursor:default"><div class="label"><b>${esc(a.label)} [${esc(a.kuerzel)}]</b><small>${esc(zeitRelativ(a.zeit))}${a.grund ? ` · ${esc(a.grund)}` : ''}</small></div>
                <span class="chip ${a.status === 'angenommen' ? 'gruen' : a.status === 'abgelehnt' ? 'rot' : 'blau'}">${esc(ASTATUS[a.status] || a.status)}</span></div></div>` : ''}
            ${!d.andereGang ? `<div class="gruppe"><div class="reihe ${offen ? 'aus' : 'blau'}" ${offen ? '' : 'data-act="crewGruenden"'}>Eigene Gang gründen</div></div>
                <div class="gruppe-fuss">Eine Gang braucht die Zustimmung des Teams. Beschreibe im Antrag, wer ihr seid, was ihr vorhabt und wie ihr auftretet – Spaß-Gangs werden abgelehnt.</div>` : ''}
        </div>`;
}

function crewMitGang(d, tab) {
    const g = d.gang || {};
    const tabs = [['gebiete', 'Gebiete'], ['leute', 'Mitglieder'], ['kasse', 'Kasse']];
    let inhalt = '';
    if (tab === 'gebiete') {
        const l = liste(d.gebiete);
        const unsere = l.filter((x) => x.unser).length;
        inhalt = `<div class="gruppe-fuss" style="margin-top:0">${unsere} Gebiet${unsere === 1 ? '' : 'e'} unter eurer Kontrolle · ${d.tags || 0} Tags. Einfluss wächst durch Präsenz, Verkauf, Tags – und sinkt, wenn ihr euch nicht blicken lasst.</div>
            <div class="gruppe">${l.map((x) => `<div class="reihe" ${x.x ? `data-act="wegpunkt" data-arg="${x.x}|${x.y}|${esc(x.teil)}"` : ''}>
                <span class="crew-punkt" style="background:${x.hex ? esc(x.hex) : 'transparent'};border-color:${x.hex ? esc(x.hex) : 'var(--text3)'}"></span>
                <div class="label"><b>${esc(x.teil)}</b><small>${x.unser ? 'Euer Gebiet' : x.besitzer ? esc(x.besitzer) : 'Frei'}</small></div>
                <div class="crew-balken"><span style="width:${Math.min(100, x.eigen)}%;background:${esc(g.hex)}"></span></div><span class="wert" style="min-width:2.6em;text-align:right">${Math.round(x.eigen)} %</span></div>`).join('')}</div>`;
    } else if (tab === 'leute') {
        const m = liste(d.mitglieder);
        inhalt = `<div class="gruppe">${m.map((x) => `<div class="reihe" ${d.verwalten && x.citizenid !== d.ich ? `data-act="crewMitglied" data-arg="${esc(x.citizenid)}"` : 'style="cursor:default"'}>
                <span class="crew-online ${x.online ? 'an' : ''}"></span><div class="label"><b>${esc(x.name)}${x.citizenid === d.ich ? ' (du)' : ''}</b><small>${esc(x.rangName)}</small></div>
                ${d.verwalten && x.citizenid !== d.ich ? '<span class="pfeil"></span>' : ''}</div>`).join('')}
                ${d.verwalten ? '<div class="reihe blau" data-act="crewEinladen">Jemanden einladen …</div>' : ''}</div>
            <div class="gruppe"><div class="reihe rot" data-act="crewAustreten">Gang verlassen</div></div>`;
    } else {
        const k = d.kasse || {};
        inhalt = `<div class="gruppe">
                <div class="reihe" style="cursor:default"><div class="label">Bargeld</div><span class="wert"><b>${geldText(k.bar)}</b></span></div>
                <div class="reihe" style="cursor:default"><div class="label">Schwarzgeld</div><span class="wert"><b>${geldText(k.schwarz)}</b></span></div></div>
            <div class="gruppe-fuss">Ein- und Auszahlen nur im Versteck.${d.versteck ? '' : ' Ihr habt noch kein Versteck – sprecht das Team an.'}</div>
            ${d.versteck ? `<div class="gruppe"><div class="reihe blau" data-act="wegpunkt" data-arg="${d.versteck.x}|${d.versteck.y}|Versteck">Navi zum Versteck</div></div>` : ''}
            <div class="gruppe-titel">Letzte Buchungen</div>
            <div class="gruppe">${liste(k.buchungen).map((b) => `<div class="reihe" style="cursor:default"><div class="label">${esc(b.name)}<small>${esc(zeitRelativ(b.zeit))} · ${b.waehrung === 'bar' ? 'Bargeld' : 'Schwarzgeld'}</small></div>
                <span class="wert" style="color:${b.art === 'ein' ? 'var(--gruen)' : 'var(--rot)'}">${b.art === 'ein' ? '+' : '−'}${geldText(b.betrag)}</span></div>`).join('') || '<div class="reihe" style="cursor:default"><div class="label"><small>Noch keine Buchungen</small></div></div>'}</div>`;
    }
    return `<div class="kopf"><div class="zeile"><span></span><button class="link" data-act="crewNeu">Aktualisieren</button></div>
            <h1 style="display:flex;align-items:center;gap:0.4em"><span class="crew-punkt gross" style="background:${esc(g.hex)}"></span>${esc(g.label)}</h1>
            <div class="gruppe-fuss" style="margin:0 0 0.6em">[${esc(g.kuerzel)}] · ${esc(d.rangName || '')}</div>
            <div class="chips" style="margin-bottom:0">${tabs.map(([k, l]) => `<button class="${k === tab ? 'an' : ''}" data-act="crewTab" data-arg="${k}">${l}</button>`).join('')}</div></div>
        <div class="inhalt" style="padding-top:0.8em">${inhalt}</div>`;
}

ANSICHTEN.crew = (p) => {
    if (p.fehler) return { html: `<div class="kopf"><h1>Crew</h1></div><div class="leer"><b>Keine Verbindung</b>${esc(p.fehler)}</div>` };
    const d = CREW.d || {};
    return { html: d.mitglied ? crewMitGang(d, p.tab || 'gebiete') : crewOhneGang(d) };
};

ANSICHTEN.crewGruenden = () => {
    const d = CREW.d || {}; const r = d.regeln || {};
    return {
        html: `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck">Abbrechen</button><span class="titel">Gang gründen</span><button class="link" data-act="crewAntragSenden" style="font-weight:600">Senden</button></div></div>
            <div class="inhalt" style="padding-top:0.6em">
                <div class="gruppe">
                    <div class="reihe"><input id="cr-name" class="feld-voll" maxlength="${r.nameMax || 30}" placeholder="Name der Gang"></div>
                    <div class="reihe"><input id="cr-kuerzel" class="feld-voll" maxlength="${r.kuerzelMax || 5}" placeholder="Kürzel / Tag (${r.kuerzelMin || 2}–${r.kuerzelMax || 5} Zeichen)" style="text-transform:uppercase"></div>
                    <div class="reihe"><div class="label">Farbe</div><select id="cr-farbe" class="feld-voll" style="text-align:right">${liste(d.farben).map((f) => `<option value="${esc(f.key)}">${esc(f.label)}</option>`).join('')}</select></div>
                </div>
                <div class="gruppe-titel">Konzept (mind. ${r.konzeptMin || 150} Zeichen)</div>
                <textarea id="cr-konzept" class="notiz-text" maxlength="4000" placeholder="Wer seid ihr? Herkunft, Ziele, Auftreten, Kleidung, Verhältnis zu anderen Gruppen …" style="min-height:11em"></textarea>
                <div class="gruppe-fuss">Das Team prüft den Antrag. Die Antwort kommt per Mail.</div>
            </div>`,
    };
};

ANSICHTEN.crewMitglied = (p) => {
    const d = CREW.d || {};
    const m = liste(d.mitglieder).find((x) => x.citizenid === p.cid);
    if (!m) return { html: `${kopfZurueck('Crew')}<div class="leer">Nicht gefunden.</div>` };
    return {
        html: `${kopfZurueck('Crew')}<div class="inhalt"><h1 style="font-size:1.6em;margin:0 0 0.2em">${esc(m.name)}</h1>
            <div class="gruppe-fuss" style="margin:0 0 1em">${esc(m.rangName)} · ${m.online ? 'online' : 'offline'}</div>
            ${d.boss ? `<div class="gruppe-titel">Rang</div><div class="gruppe">${liste(d.raenge).map((r) => `<div class="reihe" data-act="crewRang" data-arg="${esc(m.citizenid)}|${r.rang}">
                <div class="label">${esc(r.name)}${r.rang === 3 ? '<small>Übergibt deinen Posten – du wirst Rechte Hand</small>' : ''}</div>${r.rang === m.rang ? '<span style="color:var(--blau)">✓</span>' : ''}</div>`).join('')}</div>` : ''}
            ${m.rang < d.rang ? `<div class="gruppe"><div class="reihe rot" data-act="crewRauswerfen" data-arg="${esc(m.citizenid)}">Aus der Gang werfen</div></div>` : ''}
        </div>`,
    };
};

async function crewLaden() {
    const [ok, d] = await server('crew');
    if (!ok) return d || 'Keine Verbindung.';
    CREW.d = d || {};
    return null;
}

APP_OEFFNEN.crew = async () => {
    const fehler = await crewLaden();
    oeffne('crew', fehler ? { fehler } : {}, 'auf');
};

async function crewNachAktion(ok, msg, titel) {
    if (!ok) return hinweis(titel || 'Crew', msg || 'Nicht möglich.');
    await crewLaden();
    neuZeichnen();
}

Object.assign(aktionen, {
    async crewNeu() { const f = await crewLaden(); if (f) return hinweis('Crew', f); neuZeichnen(); },
    crewTab(t) { aktuell().p.tab = t; neuZeichnen(); },
    crewGruenden() { oeffne('crewGruenden', {}); },
    async crewAntragSenden() {
        const d = { label: $('#cr-name').value.trim(), kuerzel: $('#cr-kuerzel').value.trim().toUpperCase(), farbe: $('#cr-farbe').value, konzept: $('#cr-konzept').value.trim() };
        const r = (CREW.d || {}).regeln || {};
        if (d.label.length < (r.nameMin || 3)) return hinweis('Unvollständig', 'Bitte einen Namen angeben.');
        if (d.konzept.length < (r.konzeptMin || 150)) return hinweis('Konzept zu kurz', `Mindestens ${r.konzeptMin || 150} Zeichen (jetzt ${d.konzept.length}).`);
        const [ok, msg] = await server('crewAntrag', d);
        if (!ok) return hinweis('Nicht gesendet', msg || 'Bitte später erneut versuchen.');
        await crewLaden();
        zurueck();
        hinweis('Antrag gesendet', 'Das Team meldet sich per Mail.');
    },
    async crewAntwort(arg) {
        const [gang, ja] = String(arg).split('|');
        if (ja === '1') {
            const a = await alertBox({ titel: 'Beitreten?', text: 'Du bist dann Anwärter dieser Gang.', knoepfe: [{ label: 'Abbrechen' }, { label: 'Beitreten' }] });
            if (a.i !== 1) return;
        }
        const [ok, msg] = await server('crewAntwort', gang, ja === '1');
        crewNachAktion(ok, msg);
    },
    async crewEinladen() {
        const a = await alertBox({ titel: 'Einladen', text: 'Handynummer der Person (sie muss erreichbar sein).', eingabe: { typ: 'tel', platzhalter: 'Nummer', max: 20 }, knoepfe: [{ label: 'Abbrechen' }, { label: 'Einladen' }] });
        if (a.i !== 1 || !a.wert) return;
        const [ok, msg] = await server('crewEinladen', a.wert);
        if (!ok) return hinweis('Einladen', msg || 'Nicht möglich.');
        hinweis('Einladung gesendet', 'Die Person antwortet in ihrer Crew-App.');
    },
    crewMitglied(cid) { oeffne('crewMitglied', { cid }); },
    async crewRang(arg) {
        const [cid, rang] = String(arg).split('|');
        if (Number(rang) === 3) {
            const a = await alertBox({ titel: 'Boss übergeben?', text: 'Du wirst Rechte Hand und kannst das nicht selbst rückgängig machen.', knoepfe: [{ label: 'Abbrechen' }, { label: 'Übergeben', rot: true }] });
            if (a.i !== 1) return;
        }
        const [ok, msg] = await server('crewRang', cid, Number(rang));
        crewNachAktion(ok, msg, 'Rang');
    },
    async crewRauswerfen(cid) {
        const a = await alertBox({ titel: 'Rauswerfen?', knoepfe: [{ label: 'Abbrechen' }, { label: 'Rauswerfen', rot: true }] });
        if (a.i !== 1) return;
        const [ok, msg] = await server('crewRauswerfen', cid);
        if (!ok) return hinweis('Rauswerfen', msg || 'Nicht möglich.');
        await crewLaden();
        zurueck();
    },
    async crewAustreten() {
        const a = await alertBox({ titel: 'Gang verlassen?', text: 'Zurück kommst du nur mit einer neuen Einladung.', knoepfe: [{ label: 'Abbrechen' }, { label: 'Verlassen', rot: true }] });
        if (a.i !== 1) return;
        const [ok, msg] = await server('crewAustreten');
        crewNachAktion(ok, msg, 'Gang verlassen');
    },
});
