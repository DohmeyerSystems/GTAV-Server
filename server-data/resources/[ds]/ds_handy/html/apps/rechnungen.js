// Rechnungen: offene Rechnungen und Bußgelder (ds_billing) ansehen und vom Girokonto bezahlen. Ca. 0,1 MB je Abruf.
'use strict';

APPS.rechnungen = { name: 'Rechnungen', klasse: 'g-rechnungen', icon: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M6 2h12a1 1 0 0 1 1 1v19l-2.5-1.5L14 22l-2-1.5-2 1.5-2.5-1.5L5 22V3a1 1 0 0 1 1-1zm2 5v1.6h8V7zm0 4v1.6h8V11zm0 4v1.6h5V15z"/></svg>' };

const RECHNUNGEN = { liste: [] };
const rTyp = (t) => (t === 'bussgeld' ? 'Bußgeld' : 'Rechnung');
const rDatum = (z) => (z ? new Date(z * 1000).toLocaleDateString('de-DE', { day: '2-digit', month: '2-digit', year: 'numeric' }) : '');

ANSICHTEN.rechnungen = (p) => {
    if (p.fehler) return { html: `<div class="kopf"><h1>Rechnungen</h1></div><div class="leer"><b>Keine Verbindung</b>${esc(p.fehler)}</div>` };
    const l = RECHNUNGEN.liste;
    const summe = l.reduce((s, r) => s + Number(r.betrag || 0), 0);
    return {
        html: `<div class="kopf"><h1>Rechnungen</h1></div>
            <div class="inhalt">
                <div class="r-summe"><small>Offen</small><b>${dollar(summe)}</b><small>${l.length} Posten</small></div>
                ${l.length ? `<div class="gruppe">${l.map((r) => `<div class="reihe" data-act="rechnungZeigen" data-arg="${r.id}">
                    <div class="label"><b>${esc(r.firma || 'Unbekannt')}</b><small>${esc(rTyp(r.typ))} #${r.id} · ${esc(r.grund || '')}</small></div>
                    <span class="betrag ${r.typ === 'bussgeld' ? 'rot' : ''}">${dollar(r.betrag)}</span><span class="pfeil"></span></div>`).join('')}</div>`
                : '<div class="leer"><b>Alles bezahlt</b>Du hast keine offenen Rechnungen oder Bußgelder.</div>'}
                <div class="gruppe-fuss" style="margin-top:-0.8em">Bezahlt wird vom Girokonto. Nicht bezahlte Bußgelder können Folgen haben.</div>
            </div>`,
    };
};

ANSICHTEN.rechnung = (p) => {
    const r = RECHNUNGEN.liste.find((x) => String(x.id) === String(p.id));
    if (!r) return { html: '<div class="leer">Rechnung nicht gefunden.</div>' };
    return {
        html: `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck"><span class="chev"></span>Rechnungen</button><span></span></div></div>
            <div class="inhalt">
                <div class="r-summe"><small>${esc(rTyp(r.typ))} #${r.id}</small><b>${dollar(r.betrag)}</b><small>${esc(r.firma || '')}</small></div>
                <div class="gruppe">
                    <div class="reihe"><div class="label">Aussteller</div><span class="wert">${esc(r.aussteller || '–')}</span></div>
                    <div class="reihe"><div class="label">Datum</div><span class="wert">${esc(rDatum(r.zeit) || '–')}</span></div>
                    <div class="reihe" style="display:block;padding:0.7em 1em;cursor:default"><div class="label" style="color:var(--text2);font-size:0.85em">Grund</div><div style="margin-top:0.2em;line-height:1.35">${esc(r.grund || '–')}</div></div>
                </div>
                <button class="knopf" data-act="rechnungZahlen" data-arg="${r.id}">${dollar(r.betrag)} bezahlen</button>
            </div>`,
    };
};

async function rechnungenLaden() {
    const [ok, l] = await server('rechnungen');
    if (!ok) return l || 'Keine Verbindung.';
    RECHNUNGEN.liste = liste(l);
    return null;
}

APP_OEFFNEN.rechnungen = async () => {
    const fehler = await rechnungenLaden();
    oeffne('rechnungen', fehler ? { fehler } : {}, 'auf');
};

Object.assign(aktionen, {
    rechnungZeigen(id) { oeffne('rechnung', { id: Number(id) }); },
    async rechnungZahlen(id) {
        const r = RECHNUNGEN.liste.find((x) => String(x.id) === String(id)); if (!r) return;
        const a = await alertBox({ titel: `${dollar(r.betrag)} bezahlen?`, text: `${rTyp(r.typ)} #${r.id} an ${r.firma}. Der Betrag wird vom Girokonto abgebucht.`, knoepfe: [{ label: 'Abbrechen' }, { label: 'Bezahlen' }] });
        if (a.i !== 1) return;
        const [ok, msg] = await server('rechnungZahlen', r.id);
        if (!ok) return hinweis('Zahlung fehlgeschlagen', msg || 'Nicht möglich.');
        RECHNUNGEN.liste = RECHNUNGEN.liste.filter((x) => x.id !== r.id);
        zurueck();
        mitteilung({ app: 'rechnungen', titel: 'Bezahlt', text: esc(`${rTyp(r.typ)} #${r.id} · ${dollar(r.betrag)}`), dauer: 4000 });
    },
});
