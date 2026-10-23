// Dienste: mobile Leitstelle für Polizei, Rettungsdienst, Werkstatt und Taxi – Einsätze übernehmen, Navi, Status (FMS). Aktualisiert sich alle 20 s.
'use strict';

APPS.dienste = { name: 'Dienste', klasse: 'g-dienste', icon: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 2 4 5v6c0 5 3.4 9.4 8 11 4.6-1.6 8-6 8-11V5zm-1 5h2v4h4v2h-4v4h-2v-4H7v-2h4z"/></svg>' };

const DIENSTE = { d: null, timer: null };

ANSICHTEN.dienste = (p) => {
    if (p.fehler) return { html: `<div class="kopf"><h1>Dienste</h1></div><div class="leer"><b>Keine Verbindung</b>${esc(p.fehler)}</div>` };
    const d = DIENSTE.d || {};
    if (!d.art) {
        return { html: `<div class="kopf"><h1>Dienste</h1></div><div class="leer"><b>Nicht im Dienst</b>Die mobile Leitstelle ist für Polizei, Rettungsdienst, Werkstatt und Taxi im Dienst. Beginne zuerst deinen Dienst.</div>` };
    }
    const status = liste(d.statusListe);
    const e = liste(d.einsaetze);
    return {
        html: `<div class="kopf"><div class="zeile"><span></span><button class="link" data-act="diensteNeu">Aktualisieren</button></div><h1>${esc(d.label || 'Dienste')}</h1></div>
            <div class="inhalt">
                <div class="gruppe-titel">Status</div>
                <div class="fms">${status.map((s, i) => `<button class="${d.status === i + 1 ? 'an' : ''}" data-act="dienstStatus" data-arg="${i + 1}"><b>${i + 1}</b><span>${esc(s)}</span></button>`).join('')}</div>
                <div class="gruppe-titel">${d.art === 'taxi' ? 'Fahrtanfragen' : d.art === 'werkstatt' ? 'Pannenhilfe' : 'Einsätze'} (${e.length})</div>
                ${e.length ? e.map((x) => `<div class="einsatz">
                    <div class="e-kopf"><b>${esc(x.titel || 'Einsatz')}</b><span>${esc(x.zeit || '')}</span></div>
                    <div class="e-ort">${esc(x.strasse || 'Ort unbekannt')}</div>
                    ${x.text ? `<div class="e-text">${esc(x.text)}</div>` : ''}
                    ${x.uebernommen ? `<div class="e-wer">Übernommen: ${esc(x.uebernommen)}</div>` : ''}
                    <div class="e-knoepfe">
                        ${x.uebernommen ? '' : `<button class="blau" data-act="dienstUebernehmen" data-arg="${x.id}">Übernehmen</button>`}
                        ${x.x ? `<button data-act="wegpunkt" data-arg="${x.x}|${x.y}|${esc(x.strasse || 'Einsatzort')}">Navi</button>` : ''}
                        ${x.telefon ? `<button data-act="anrufen" data-arg="${esc(x.telefon)}">Anrufen</button>` : ''}
                        ${x.erledigen && x.uebernommen ? `<button class="gruen" data-act="dienstErledigt" data-arg="${x.id}">Erledigt</button>` : ''}
                    </div></div>`).join('') : '<div class="leer" style="padding:1.5em">Keine offenen Einsätze.</div>'}
                <div class="gruppe-titel">Im Dienst (${liste(d.kollegen).length})</div>
                <div class="gruppe">${liste(d.kollegen).map((k) => `<div class="reihe" style="cursor:default"><div class="label">${esc(k.name)}</div><span class="wert" style="font-size:0.85em">${esc(k.status)}</span></div>`).join('')}</div>
            </div>`,
        nachher() {
            clearInterval(DIENSTE.timer);
            DIENSTE.timer = setInterval(async () => {
                if (aktuelleAnsicht !== 'dienste' || !S.offen) { clearInterval(DIENSTE.timer); return; }
                const f = await diensteLaden(); if (!f && aktuelleAnsicht === 'dienste') neuZeichnen();
            }, 20000);
        },
    };
};

async function diensteLaden() {
    const [ok, d] = await server('dienste');
    if (!ok) return d || 'Keine Verbindung.';
    DIENSTE.d = d || {};
    return null;
}

APP_OEFFNEN.dienste = async () => {
    const fehler = await diensteLaden();
    oeffne('dienste', fehler ? { fehler } : {}, 'auf');
};

Object.assign(aktionen, {
    async diensteNeu() { const f = await diensteLaden(); if (f) return hinweis('Dienste', f); neuZeichnen(); },
    async dienstStatus(n) {
        const [ok] = await server('dienstStatus', Number(n));
        if (ok && DIENSTE.d) { DIENSTE.d.status = Number(n); neuZeichnen(); }
    },
    async dienstUebernehmen(id) {
        const [ok, ziel] = await server('dienstUebernehmen', Number(id));
        if (!ok) return hinweis('Nicht möglich', ziel || 'Einsatz nicht mehr offen.');
        if (ziel && ziel.x) aktionen.wegpunkt(`${ziel.x}|${ziel.y}|Einsatzort`);
        await diensteLaden(); neuZeichnen();
    },
    async dienstErledigt(id) {
        const [ok] = await server('dienstErledigt', Number(id));
        if (ok) { await diensteLaden(); neuZeichnen(); }
    },
});
