// Gemeinsame Hilfen für die Apps aus Phase 3: Foto aus der Mediathek wählen, Bilder in Beiträgen nachladen (0,3 MB, über WLAN automatisch)
'use strict';

const MEDIEN = {}; // [id] = data-URI
let fotoWahlFertig = null;

const kopfZurueck = (text, rechts = '') => `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck"><span class="chev"></span>${esc(text)}</button><span></span>${rechts || '<span></span>'}</div></div>`;
const zeitRelativ = (sek) => {
    const d = Math.max(0, Date.now() / 1000 - Number(sek));
    if (d < 60) return 'jetzt';
    if (d < 3600) return `${Math.floor(d / 60)} Min.`;
    if (d < 86400) return `${Math.floor(d / 3600)} Std.`;
    return zeitKurz(Number(sek));
};
const geld = (v) => `$ ${Math.floor(Number(v) || 0).toLocaleString('de-DE')}`;

// Bild eines Beitrags (Platzhalter, lädt beim Antippen bzw. über WLAN sofort)
function medienHtml(id, app) {
    if (!id) return '';
    if (MEDIEN[id]) return `<div class="medium" data-act="medienZeigen" data-arg="${id}|${app}"><img src="${MEDIEN[id]}"></div>`;
    return `<div class="medium leer-bild" data-act="medienZeigen" data-arg="${id}|${app}" data-medium="${id}" data-app="${app}">${I.bild}<span>${S.status.wlan ? 'Lädt …' : 'Foto laden · 0,3 MB'}</span></div>`;
}

async function medienEinzeln(id, app) {
    if (MEDIEN[id]) return MEDIEN[id];
    const [ok, bild] = await server('medium', Number(id), app);
    if (!ok || !bild) return null;
    MEDIEN[id] = bild;
    document.querySelectorAll(`.medium[data-medium="${id}"]`).forEach((el) => { el.classList.remove('leer-bild'); el.innerHTML = `<img src="${bild}">`; });
    return bild;
}

// Über WLAN alle sichtbaren Bilder nachladen
async function medienAuto(el) {
    if (!S.status.wlan) return;
    for (const m of el.querySelectorAll('.medium[data-medium]')) await medienEinzeln(m.dataset.medium, m.dataset.app);
}

ANSICHTEN.medienVoll = (p) => ({
    klasse: 'foto-ansicht', weiss: true, ohneHomebar: true,
    html: `<div class="kopf" style="background:#000"><div class="zeile"><button class="link" data-act="zurueck"><span class="chev"></span>Zurück</button><span></span><span></span></div></div>
        <div class="inhalt" style="background:#000;display:flex;align-items:center;justify-content:center;padding:0"><img src="${MEDIEN[p.id] || ''}" style="max-width:100%;max-height:100%"></div>`,
});

// Foto aus der eigenen Mediathek wählen → Promise mit Foto-ID oder null
async function fotoWaehlen() {
    if (!installiert('fotos')) { await hinweis('Fotos', 'Lade die Fotos-App im App Store, um Bilder anzuhängen.'); return null; }
    const [l] = await server('fotos');
    return new Promise((resolve) => { fotoWahlFertig = resolve; oeffne('fotoWahl', { liste: liste(l) }); });
}

ANSICHTEN.fotoWahl = (p) => ({
    html: `<div class="kopf"><div class="zeile"><button class="link" data-act="fotoWahlEnde">Abbrechen</button><span class="titel">Foto wählen</span><span></span></div></div>
        <div class="inhalt" style="padding:0 0.15em 2.6em">${p.liste.length ? `<div class="foto-raster">${p.liste.map((f) => `<div class="foto-kachel" data-act="fotoWahlEnde" data-arg="${f.id}">${f.vorschau ? `<img src="${f.vorschau}">` : `<div class="kachel-platz">${I.bild}</div>`}</div>`).join('')}</div>`
            : '<div class="leer"><b>Keine Fotos</b>Mach zuerst ein Foto mit der Kamera.</div>'}</div>`,
});

Object.assign(aktionen, {
    fotoWahlEnde(id) {
        const fertig = fotoWahlFertig; fotoWahlFertig = null;
        zurueck();
        if (fertig) fertig(id ? Number(id) : null);
    },
    async medienZeigen(arg) {
        const [id, app] = String(arg).split('|');
        const bild = await medienEinzeln(id, app);
        if (!bild) return hinweis('Foto', 'Konnte nicht geladen werden (Netz oder Datenvolumen).');
        oeffne('medienVoll', { id });
    },
    wegpunkt(arg) {
        const [x, y, text] = String(arg).split('|');
        post('wegpunkt', { x: Number(x), y: Number(y) });
        mitteilung({ app: 'karten', titel: 'Wegpunkt gesetzt', text: esc(text || 'Auf der Karte markiert.'), dauer: 3500 });
    },
});
