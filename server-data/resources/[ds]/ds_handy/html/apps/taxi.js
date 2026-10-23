// Taxi: Fahrt zum eigenen Standort bestellen. Sind Taxifahrer im Dienst, geht die Anfrage an sie (Dienste-App), sonst kommt ein Taxi von Downtown Cab Co. (NPC).
'use strict';

APPS.taxi = { name: 'Taxi', klasse: 'g-taxi', icon: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M9 2h6v2.2h1.6a2 2 0 0 1 1.9 1.4L20 10a2 2 0 0 1 1 1.7V17a1 1 0 0 1-1 1h-1v1.5a1.5 1.5 0 0 1-3 0V18H8v1.5a1.5 1.5 0 0 1-3 0V18H4a1 1 0 0 1-1-1v-5.3A2 2 0 0 1 4 10l1.5-4.4a2 2 0 0 1 1.9-1.4H9zM7.2 6.2 6.1 10h11.8l-1.1-3.8zM6.5 12a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3zm11 0a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3z"/></svg>' };

const TAXI = { d: null };

ANSICHTEN.taxi = (p) => {
    if (p.fehler) return { html: `<div class="kopf"><h1>Taxi</h1></div><div class="leer"><b>Keine Verbindung</b>${esc(p.fehler)}</div>` };
    const d = TAXI.d || {}; const a = d.auftrag;
    let inhalt;
    if (a) {
        inhalt = `<div class="taxi-karte"><div class="taxi-symbol">${APPS.taxi.icon}</div>
            <b>${a.fahrer ? `${esc(a.fahrer)} ist unterwegs` : 'Suche Fahrer …'}</b>
            <span>${a.fahrer ? 'Bleib an deinem Standort, der Fahrer kommt zu dir.' : `Anfrage seit ${a.minuten} Min. an alle Fahrer im Dienst.`}</span></div>
            ${a.fahrerNummer ? `<button class="knopf gruen" data-act="anrufen" data-arg="${esc(a.fahrerNummer)}">Fahrer anrufen</button>` : ''}
            <button class="knopf grau" data-act="taxiNeu">Status aktualisieren</button>
            <button class="knopf rot" data-act="taxiStornieren">Fahrt stornieren</button>`;
    } else if (d.fahrer > 0) {
        inhalt = `<div class="taxi-karte"><div class="taxi-symbol">${APPS.taxi.icon}</div><b>${d.fahrer} Fahrer im Dienst</b><span>Abholung an deinem aktuellen Standort.</span></div>
            <div class="gruppe"><div class="reihe"><input id="taxi-hinweis" class="feld-voll" maxlength="140" placeholder="Hinweis, z. B. Ziel, Personen, Gepäck"></div></div>
            <button class="knopf" data-act="taxiRufen">Taxi bestellen</button>
            <div class="gruppe-fuss" style="margin-top:0.9em">Der Fahrer sieht deinen Namen, deine Nummer und den Abholort. Bezahlt wird beim Fahrer.</div>`;
    } else {
        inhalt = `<div class="taxi-karte"><div class="taxi-symbol">${APPS.taxi.icon}</div><b>Downtown Cab Co.</b><span>Gerade ist kein Taxifahrer im Dienst. Ein Taxi der Zentrale holt dich ab – Preis nach Strecke, bar oder Karte.</span></div>
            <button class="knopf" data-act="taxiNpc">Taxi rufen</button>`;
    }
    return { html: `<div class="kopf"><h1>Taxi</h1></div><div class="inhalt">${inhalt}</div>` };
};

async function taxiLaden() {
    const [ok, d] = await server('taxi');
    if (!ok) return d || 'Keine Verbindung.';
    TAXI.d = d || {};
    return null;
}

APP_OEFFNEN.taxi = async () => {
    const fehler = await taxiLaden();
    oeffne('taxi', fehler ? { fehler } : {}, 'auf');
};

Object.assign(aktionen, {
    async taxiNeu() { const f = await taxiLaden(); if (f) return hinweis('Taxi', f); neuZeichnen(); },
    async taxiRufen() {
        const [ok, n] = await server('taxiRufen', $('#taxi-hinweis').value.trim());
        if (!ok) return hinweis('Nicht möglich', n || 'Bitte später erneut versuchen.');
        await taxiLaden(); neuZeichnen();
    },
    async taxiStornieren() {
        const a = await alertBox({ titel: 'Fahrt stornieren?', knoepfe: [{ label: 'Nein' }, { label: 'Stornieren', rot: true }] });
        if (a.i !== 1) return;
        await server('taxiStornieren');
        await taxiLaden(); neuZeichnen();
    },
    async taxiNpc() {
        const r = await post('npcTaxi', {});
        if (!r || !r.ok) return hinweis('Taxi', (r && r.fehler) || 'Gerade nicht möglich.');
        post('schliessen');
    },
});

// Fahrer hat angenommen → Ansicht aktualisieren
const appMitteilungOhneTaxi = handler.appMitteilung;
handler.appMitteilung = (d) => {
    appMitteilungOhneTaxi(d);
    if (d.mitteilung && d.mitteilung.app === 'taxi' && aktuelleAnsicht === 'taxi') taxiLaden().then(() => aktuelleAnsicht === 'taxi' && neuZeichnen());
};
