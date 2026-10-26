// Crew: Gang-App (ds_gangs). Ohne Gang: Einladungen und Gründungsantrag. Mit Gang: Kurzinfo – verwaltet wird am Crew-Tablet (ds_gangs).
'use strict';

APPS.crew = { name: 'Crew', klasse: 'g-crew', icon: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 2 4 5v6c0 5 3.4 9.4 8 11 4.6-1.6 8-6 8-11V5zm0 4.2a2.6 2.6 0 1 1 0 5.2 2.6 2.6 0 0 1 0-5.2zM7.6 16c.6-2 2.4-3.2 4.4-3.2s3.8 1.2 4.4 3.2c-1.2 1.4-2.7 2.4-4.4 3-1.7-.6-3.2-1.6-4.4-3z"/></svg>' };

const CREW = { d: null };
const ASTATUS = { offen: 'In Prüfung', angenommen: 'Genehmigt', abgelehnt: 'Abgelehnt' };
const geldText = (v) => `$ ${Number(v || 0).toLocaleString('de-DE')}`;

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

function crewMitGang(d) {
    const g = d.gang || {};
    const gebiete = liste(d.gebiete).filter((x) => x.unser).length;
    const online = liste(d.mitglieder).filter((x) => x.online).length;
    return `<div class="kopf"><div class="zeile"><span></span><button class="link" data-act="crewNeu">Aktualisieren</button></div>
            <h1 style="display:flex;align-items:center;gap:0.4em"><span class="crew-punkt gross" style="background:${esc(g.hex)}"></span>${esc(g.label)}</h1>
            <div class="gruppe-fuss" style="margin:0 0 0.6em">[${esc(g.kuerzel)}] · ${esc(d.rangName || '')}</div></div>
        <div class="inhalt" style="padding-top:0.4em">
            <div class="gruppe">
                <div class="reihe" style="cursor:default"><div class="label">Mitglieder</div><span class="wert">${online} von ${liste(d.mitglieder).length} online</span></div>
                <div class="reihe" style="cursor:default"><div class="label">Gebiete</div><span class="wert">${gebiete}</span></div>
                <div class="reihe" style="cursor:default"><div class="label">Tags</div><span class="wert">${d.tags || 0}</span></div>
            </div>
            ${d.versteck ? `<div class="gruppe"><div class="reihe blau" data-act="wegpunkt" data-arg="${d.versteck.x}|${d.versteck.y}|Versteck">Navi zum Versteck</div></div>` : ''}
            <div class="gruppe-fuss">Mitglieder, Ränge, Einladungen, Gebiete, Kasse und Ansagen verwaltet ihr am Crew-Tablet (Item „Tablet“, z. B. bei YouTool).</div>
        </div>`;
}

ANSICHTEN.crew = (p) => {
    if (p.fehler) return { html: `<div class="kopf"><h1>Crew</h1></div><div class="leer"><b>Keine Verbindung</b>${esc(p.fehler)}</div>` };
    const d = CREW.d || {};
    return { html: d.mitglied ? crewMitGang(d) : crewOhneGang(d) };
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
});
