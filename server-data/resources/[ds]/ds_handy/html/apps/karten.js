// Karten-App: gemerkte Orte, Standort teilen (iMessage/SMS), Navigation im Hintergrund mit Hinweis am Bildschirmrand.
'use strict';

const ORT_RE = /^\[ort:(-?[\d.]+),(-?[\d.]+)\|([^\]]*)\]$/;
let kartenZiel = null; // Ziel, das nach dem Laden der Karte gezeigt werden soll

async function orteSenden() {
    if (!installiert('karten')) return;
    const [l] = await server('orte');
    karteSenden({ typ: 'orte', liste: liste(l) });
}

// Karte mit einem Ziel öffnen (z. B. aus einer Standort-Nachricht)
async function karteMitZiel(x, y, text) {
    if (!installiert('karten')) return hinweis('Karten', 'Lade die Karten-App im App Store, um Standorte anzuzeigen.');
    kartenZiel = { typ: 'ziel', x, y, text };
    const schonDa = !!karteFrame;
    await kartenOeffnen();
    if (schonDa) { karteSenden(kartenZiel); kartenZiel = null; }
}

// Navi-Hinweis außerhalb des Handys (Handy weggesteckt)
function naviAussen(d) {
    let el = $('#navi-aussen');
    if (!d || S.offen) { if (el) el.remove(); return; }
    if (!el) { el = document.createElement('div'); el.id = 'navi-aussen'; document.body.appendChild(el); }
    el.innerHTML = `<svg viewBox="0 0 24 24"><path d="${esc(d.pfeil)}" fill="currentColor"/></svg><div><b>${esc(d.meter)}</b><span>${esc(d.text)}</span><small>${esc(d.rest || '')}</small></div>`;
}
let letzterHinweis = null;

window.addEventListener('message', async (e) => {
    const d = e.data;
    if (!d || d.quelle !== 'ds_karte') return;
    if (d.typ === 'bereit') {
        karteSenden({ typ: 'faehig', orte: true, teilen: true });
        orteSenden();
        if (kartenZiel) { karteSenden(kartenZiel); kartenZiel = null; }
    } else if (d.typ === 'ortMerken') {
        const [ok, msg] = await server('ortMerken', d.name, d.x, d.y);
        if (!ok && msg) hinweis('Karten', msg);
        orteSenden();
    } else if (d.typ === 'ortLoeschen') {
        server('ortLoeschen', d.id);
    } else if (d.typ === 'teilen') {
        const r = await alertBox({ titel: 'Standort senden', text: d.text, eingabe: { platzhalter: 'Nummer oder Kontaktname', max: 30 }, knoepfe: [{ label: 'Abbrechen' }, { label: 'Senden' }] });
        if (r.i !== 1 || !r.wert) return;
        const k = S.inhalte.kontakte.find((x) => x.name.toLowerCase() === r.wert.trim().toLowerCase());
        const an = k ? k.nummer : r.wert.replace(/[^\d+]/g, '');
        const text = `[ort:${d.x.toFixed(1)},${d.y.toFixed(1)}|${String(d.text || 'Standort').replace(/[\]|]/g, '').slice(0, 80)}]`;
        const [ok, n] = await server('senden', an, text);
        if (!ok) return hinweis('Nicht gesendet', n || 'Standort konnte nicht gesendet werden.');
        const c = S.inhalte.chats.find((x) => x.partner === an);
        if (c) { c.letzte = text; c.zeit = n.zeit; } else S.inhalte.chats.unshift({ partner: an, letzte: text, zeit: n.zeit, ungelesen: 0 });
        mitteilung({ app: 'nachrichten', titel: nameVon(an), text: 'Standort gesendet.', dauer: 3000 });
    } else if (d.typ === 'navi') {
        S.navi = !!d.an; post('navi', { an: S.navi });
        if (!S.navi) { letzterHinweis = null; naviAussen(null); }
        if (d.angekommen && !S.offen) mitteilung({ app: 'karten', titel: 'Karten', text: 'Du hast dein Ziel erreicht.', dauer: 5000 });
    } else if (d.typ === 'naviHinweis') {
        letzterHinweis = d;
        if (!S.offen) naviAussen(d);
    }
});

// Handy auf/zu: Hinweis außen zeigen bzw. ausblenden
const schliessenOhneNavi = handler.schliessen;
handler.schliessen = (d) => { schliessenOhneNavi(d); if (S.navi && letzterHinweis) naviAussen(letzterHinweis); };
const oeffnenOhneNavi = handler.oeffnen;
handler.oeffnen = (d) => { naviAussen(null); oeffnenOhneNavi(d); };

// Standort-Nachrichten: Karte im Chat, „Standort“ in Listen und Mitteilungen
aktionen.ortOeffnen = (arg) => { const [xy, text] = String(arg).split('|'); const [x, y] = xy.split(',').map(Number); karteMitZiel(x, y, text); };
const chatOhneOrt = ANSICHTEN.chat;
ANSICHTEN.chat = (p) => {
    const res = chatOhneOrt(p);
    res.html = res.html.replace(/<div class="blase (ich|du)[^"]*">\[ort:(-?[\d.]+),(-?[\d.]+)\|([^\]<]*)\]<\/div>/g, (_, wer, x, y, text) =>
        `<div class="blase ${wer} ort" data-act="ortOeffnen" data-arg="${x},${y}|${text}"><div class="ort-karte"><span class="ico-inline">${I.pin}</span></div><b>Standort</b><small>${text}</small></div>`);
    return res;
};
const kurzOrt = (t) => (ORT_RE.test(String(t || '')) ? 'Standort' : t);
const nachrichtenOhneOrt = ANSICHTEN.nachrichten;
ANSICHTEN.nachrichten = (p) => {
    const alt = S.inhalte.chats.map((c) => c.letzte);
    S.inhalte.chats.forEach((c) => { c.letzte = kurzOrt(c.letzte); });
    const res = nachrichtenOhneOrt(p);
    S.inhalte.chats.forEach((c, i) => { c.letzte = alt[i]; });
    return res;
};
const nachrichtOhneOrt = handler.nachricht;
handler.nachricht = (d) => {
    if (d.nachricht && ORT_RE.test(d.nachricht.text)) {
        const orig = mitteilung;
        mitteilung = (m) => orig({ ...m, text: m.text === esc(d.nachricht.text) ? 'Standort' : m.text }); // eslint-disable-line no-func-assign
        nachrichtOhneOrt(d);
        mitteilung = orig; // eslint-disable-line no-func-assign
        const m = S.mitteilungen[S.mitteilungen.length - 1]; if (m && m.text === d.nachricht.text) m.text = 'Standort';
        return;
    }
    nachrichtOhneOrt(d);
};
