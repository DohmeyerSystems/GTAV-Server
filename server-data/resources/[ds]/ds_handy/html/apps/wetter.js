// Wetter: aktuelles Spielwetter (Renewed-Weathersync) + Vorhersage. Temperatur aus Monat, Uhrzeit und Wetterlage (Klima von Los Angeles).
'use strict';

APPS.wetter = { name: 'Wetter', klasse: 'g-wetter', icon: '<svg viewBox="0 0 24 24"><circle cx="9" cy="9" r="4.2" fill="#ffd60a"/><path d="M8 19.5h9.5a3.5 3.5 0 0 0 .4-7 5 5 0 0 0-9.6 1.2A3 3 0 0 0 8 19.5z" fill="#fff"/></svg>' };

const W_ICON = {
    sonne: '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="5" fill="#ffd60a"/><g stroke="#ffd60a" stroke-width="1.8" stroke-linecap="round"><path d="M12 2v2.5M12 19.5V22M2 12h2.5M19.5 12H22M4.9 4.9l1.8 1.8M17.3 17.3l1.8 1.8M4.9 19.1l1.8-1.8M17.3 6.7l1.8-1.8"/></g></svg>',
    mond: '<svg viewBox="0 0 24 24"><path d="M19 15.5A8 8 0 0 1 8.5 5a8 8 0 1 0 10.5 10.5z" fill="#fff"/></svg>',
    wolke: '<svg viewBox="0 0 24 24"><path d="M7 19h10.5a4 4 0 0 0 .5-8 6 6 0 0 0-11.5 1.6A3.3 3.3 0 0 0 7 19z" fill="#fff"/></svg>',
    teilweise: '<svg viewBox="0 0 24 24"><circle cx="8.5" cy="8.5" r="4" fill="#ffd60a"/><path d="M8.5 20h9.5a3.5 3.5 0 0 0 .4-7 5 5 0 0 0-9.6 1.2A3 3 0 0 0 8.5 20z" fill="#fff"/></svg>',
    regen: '<svg viewBox="0 0 24 24"><path d="M7 15h10.5a4 4 0 0 0 .5-8 6 6 0 0 0-11.5 1.6A3.3 3.3 0 0 0 7 15z" fill="#fff"/><path d="M8 17.5l-1 3M12 17.5l-1 3M16 17.5l-1 3" stroke="#5ac8fa" stroke-width="1.8" stroke-linecap="round"/></svg>',
    gewitter: '<svg viewBox="0 0 24 24"><path d="M7 14h10.5a4 4 0 0 0 .5-8 6 6 0 0 0-11.5 1.6A3.3 3.3 0 0 0 7 14z" fill="#fff"/><path d="M12.5 14 10 18.5h3l-1.5 4" stroke="#ffd60a" stroke-width="1.8" fill="none" stroke-linejoin="round"/></svg>',
    nebel: '<svg viewBox="0 0 24 24" stroke="#fff" stroke-width="1.8" stroke-linecap="round"><path d="M4 8h16M2.5 12h19M4 16h16M7 20h10"/></svg>',
    schnee: '<svg viewBox="0 0 24 24"><path d="M7 14h10.5a4 4 0 0 0 .5-8 6 6 0 0 0-11.5 1.6A3.3 3.3 0 0 0 7 14z" fill="#fff"/><g fill="#fff"><circle cx="8" cy="18" r="1.1"/><circle cx="12" cy="20" r="1.1"/><circle cx="16" cy="18" r="1.1"/></g></svg>',
};
// Wetterlage → [Text, Symbol, Temperatur-Abweichung, Hintergrund]
const W_TYP = {
    EXTRASUNNY: ['Sonnig', 'sonne', 2, 'klar'], CLEAR: ['Klar', 'sonne', 1, 'klar'], NEUTRAL: ['Heiter', 'teilweise', 0, 'klar'],
    CLOUDS: ['Bewölkt', 'teilweise', -1, 'wolkig'], OVERCAST: ['Bedeckt', 'wolke', -2, 'grau'], CLEARING: ['Aufklarend', 'teilweise', -2, 'wolkig'],
    RAIN: ['Regen', 'regen', -4, 'regen'], THUNDER: ['Gewitter', 'gewitter', -5, 'regen'], SMOG: ['Dunstig', 'nebel', 1, 'grau'], FOGGY: ['Nebel', 'nebel', -3, 'grau'],
    SNOWLIGHT: ['Leichter Schneefall', 'schnee', -99, 'grau'], SNOW: ['Schnee', 'schnee', -99, 'grau'], BLIZZARD: ['Schneesturm', 'schnee', -99, 'grau'], XMAS: ['Schnee', 'schnee', -99, 'grau'],
    HALLOWEEN: ['Nebel', 'nebel', -3, 'grau'],
};
const W_MAX = [20, 21, 22, 23, 24, 26, 29, 30, 29, 27, 23, 20]; // Tageshöchstwerte Los Angeles je Monat
const W_MIN = [9, 10, 11, 13, 15, 17, 19, 19, 18, 15, 11, 9];
const wTyp = (w) => W_TYP[w] || W_TYP.CLEAR;
const nacht = (h) => h < 6 || h >= 20;

function temperatur(monat, stunde, wetter) {
    const t = W_TYP[wetter] || W_TYP.CLEAR;
    if (t[2] === -99) return Math.round(-1 + Math.cos(((stunde - 15) / 24) * 2 * Math.PI) * 2);
    const max = W_MAX[monat % 12] + t[2]; const min = W_MIN[monat % 12] + t[2] / 2;
    const anteil = (1 + Math.cos(((stunde - 15) / 24) * 2 * Math.PI)) / 2; // 1 um 15 Uhr, 0 um 3 Uhr
    return Math.round(min + (max - min) * anteil);
}

ANSICHTEN.wetter = (p) => {
    const d = p.d;
    if (!d) return { klasse: 'wetter-app w-grau', weiss: true, html: `<div class="leer" style="margin-top:6em;color:#fff"><b>Keine Verbindung</b>${esc(p.fehler || '')}</div>` };
    const t = wTyp(d.wetter); const n = nacht(d.h);
    const icon = n && t[1] === 'sonne' ? 'mond' : t[1];
    const vh = liste(d.vorhersage);
    const jetzt = temperatur(d.monat, d.h, d.wetter);
    const hoch = temperatur(d.monat, 15, d.wetter); const tief = temperatur(d.monat, 3, d.wetter);
    const wind = Math.round((Number(d.wind) || 0) * 3.6);
    return {
        klasse: `wetter-app w-${n ? 'nacht' : t[3]}`, weiss: true,
        html: `<div class="w-oben"><div class="w-ort">${esc(d.ort ? d.ort.split('·').pop().trim() : 'Los Santos')}</div><div class="w-temp">${jetzt}°</div>
                <div class="w-lage">${esc(t[0])}</div><div class="w-hoch">H: ${Math.max(hoch, jetzt)}°  T: ${Math.min(tief, jetzt)}°</div></div>
            <div class="inhalt">
                <div class="w-karte"><div class="w-titel">VORHERSAGE</div><div class="w-stunden">${vh.slice(0, 8).map((v, i) => {
                    const ty = wTyp(v.weather); const ic = i === 0 && n && ty[1] === 'sonne' ? 'mond' : ty[1];
                    const zeit = !v.ab ? 'Jetzt' : (() => { const x = new Date(v.ab * 1000); return `${zwei(x.getHours())}:${zwei(x.getMinutes())}`; })();
                    return `<div class="w-stunde"><span>${zeit}</span>${W_ICON[ic]}<small>${esc(ty[0])}</small></div>`;
                }).join('') || `<div class="w-stunde"><span>Jetzt</span>${W_ICON[icon]}<small>${esc(t[0])}</small></div>`}</div></div>
                <div class="w-kacheln"><div class="w-karte"><div class="w-titel">WIND</div><b>${wind} km/h</b></div>
                    <div class="w-karte"><div class="w-titel">NIEDERSCHLAG</div><b>${['regen', 'gewitter', 'schnee'].includes(t[1]) ? 'Ja' : 'Kein'}</b></div></div>
                <div class="gruppe-fuss" style="margin:0.6em 0 0;color:rgba(255,255,255,0.7)">Vorhersage nach echter Uhrzeit. Ohne WLAN ca. 0,1 MB je Abruf.</div>
            </div>`,
    };
};

APP_OEFFNEN.wetter = async () => {
    const [ok, msg] = await server('appDaten', 'wetter');
    if (!ok) return oeffne('wetter', { fehler: msg }, 'auf');
    const d = await post('wetter');
    oeffne('wetter', { d }, 'auf');
};
