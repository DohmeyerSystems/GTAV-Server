// Garage: eigene Fahrzeuge mit Standort, Zustand und Papieren (ds_zulassung), per GPS orten. Ca. 0,1 MB je Abruf.
'use strict';

APPS.garage = { name: 'Garage', klasse: 'g-garage', icon: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M5.5 6.5A2 2 0 0 1 7.4 5h9.2a2 2 0 0 1 1.9 1.5L20 11a2 2 0 0 1 1 1.7V17a1 1 0 0 1-1 1h-1v1.5a1.5 1.5 0 0 1-3 0V18H8v1.5a1.5 1.5 0 0 1-3 0V18H4a1 1 0 0 1-1-1v-4.3A2 2 0 0 1 4 11zM7.2 7l-1.1 4h11.8l-1.1-4zM6.5 13a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3zm11 0a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3z"/></svg>' };

const GARAGE = { liste: [] };
const GSTATUS = { unterwegs: ['Unterwegs', 'gruen'], garage: ['In der Garage', 'blau'], verwahrt: ['Verwahrstelle', 'rot'] };

function balkenHtml(label, wert) {
    if (wert === null || wert === undefined) return '';
    const w = Math.max(0, Math.min(100, Number(wert)));
    const farbe = w < 25 ? 'var(--rot)' : w < 55 ? 'var(--orange)' : 'var(--gruen)';
    return `<div class="reihe" style="cursor:default"><div class="label">${esc(label)}<div class="zustand"><i style="width:${w}%;background:${farbe}"></i></div></div><span class="wert">${w} %</span></div>`;
}

ANSICHTEN.garage = (p) => {
    if (p.fehler) return { html: `<div class="kopf"><h1>Garage</h1></div><div class="leer"><b>Keine Verbindung</b>${esc(p.fehler)}</div>` };
    const l = GARAGE.liste;
    return {
        html: `<div class="kopf"><div class="zeile"><span></span><button class="link" data-act="garageNeu">Aktualisieren</button></div><h1>Garage</h1></div>
            <div class="inhalt">${l.length ? `<div class="gruppe">${l.map((v) => {
                const [st, farbe] = GSTATUS[v.status] || GSTATUS.garage;
                return `<div class="reihe" data-act="garageFahrzeug" data-arg="${v.id}"><div class="label"><b>${esc(v.name)}</b><small>${esc(v.kennzeichen)} · ${esc(v.status === 'garage' ? v.garage : st)}</small></div>
                    <span class="chip ${farbe}">${esc(st)}</span><span class="pfeil"></span></div>`;
            }).join('')}</div>` : '<div class="leer"><b>Keine Fahrzeuge</b>Fahrzeuge, die auf dich zugelassen sind, erscheinen hier.</div>'}
            <div class="gruppe-fuss">Unterwegs abgestellte Fahrzeuge lassen sich per GPS orten. Abgeschleppte Fahrzeuge stehen in der Verwahrstelle.</div></div>`,
    };
};

ANSICHTEN.garageFahrzeug = (p) => {
    const v = GARAGE.liste.find((x) => String(x.id) === String(p.id));
    if (!v) return { html: '<div class="leer">Fahrzeug nicht gefunden.</div>' };
    const [st] = GSTATUS[v.status] || GSTATUS.garage;
    const pa = v.papiere || {};
    const zul = pa.zugelassen ? 'Zugelassen' : pa.kurzzeit ? `Kurzzeitkennzeichen bis ${pa.kurzzeit}` : 'Nicht zugelassen';
    return {
        html: `${kopfZurueck('Garage')}
            <div class="inhalt">
                <div class="r-summe"><small>${esc(v.kennzeichen)}</small><b style="font-size:1.6em">${esc(v.name)}</b><small>${esc(st)}${v.status === 'garage' ? ` · ${esc(v.garage)}` : ''}</small></div>
                <div class="gruppe">${balkenHtml('Tank', v.tank)}${balkenHtml('Motor', v.motor)}${balkenHtml('Karosserie', v.karosserie)}</div>
                <div class="gruppe-titel">Papiere</div>
                <div class="gruppe">
                    <div class="reihe" style="cursor:default"><div class="label">Zulassung</div><span class="wert lang ${pa.zugelassen ? '' : 'rot-text'}">${esc(zul)}</span></div>
                    <div class="reihe" style="cursor:default"><div class="label">Versicherung</div><span class="wert lang ${pa.versicherung ? '' : 'rot-text'}">${esc(pa.versicherung || 'keine')}</span></div>
                    <div class="reihe" style="cursor:default"><div class="label">HU gültig bis</div><span class="wert lang ${pa.huGueltig === false ? 'rot-text' : ''}">${esc(pa.hu || '–')}${pa.huGueltig === false ? ' (abgelaufen)' : ''}</span></div>
                </div>
                ${v.status === 'verwahrt' ? `<div class="gruppe-fuss">Auslösen an der Verwahrstelle${v.abschlepp ? ` · Gebühr ${geld(v.abschlepp)}` : ''}.</div>` : ''}
                <button class="knopf" data-act="garageOrten" data-arg="${v.id}">${v.status === 'unterwegs' ? 'Per GPS orten' : 'Navigation zum Standort'}</button>
            </div>`,
    };
};

async function garageLaden() {
    const [ok, l] = await server('garage');
    if (!ok) return l || 'Keine Verbindung.';
    GARAGE.liste = liste(l);
    return null;
}

APP_OEFFNEN.garage = async () => {
    const fehler = await garageLaden();
    oeffne('garage', fehler ? { fehler } : {}, 'auf');
};

Object.assign(aktionen, {
    async garageNeu() { const f = await garageLaden(); if (f) return hinweis('Garage', f); neuZeichnen(); },
    garageFahrzeug(id) { oeffne('garageFahrzeug', { id: Number(id) }); },
    async garageOrten(id) {
        const [ok, d] = await server('garageOrten', Number(id));
        if (!ok) return hinweis('Nicht gefunden', d || 'Standort unbekannt.');
        aktionen.wegpunkt(`${d.x}|${d.y}|${d.text}`);
    },
});
