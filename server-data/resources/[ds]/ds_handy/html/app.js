// iFruit 18 – Oberfläche (Vanilla JS). Der Server prüft alles; hier wird nur angezeigt.
'use strict';

const $ = (s, r = document) => r.querySelector(s);
const esc = (t) => String(t ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_handy';
const post = (name, data = {}) => fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data) })
    .then((r) => r.json()).catch(() => null);
const server = async (name, ...args) => (await post('server', { name, args })) || [false];

const S = {
    geraet: null, cfg: { notruf: {}, datenpakete: [], vorwahlen: [] },
    inhalte: { kontakte: [], chats: [], anrufe: [] },
    entsperrt: false, status: { signal: 0, wlan: false, akku: 100, laden: false, uhr: { h: 12, m: 0, tag: 1, monat: 1, wochentag: 1 } },
    anruf: null, tel: { aktiv: null, gehalten: null, rein: null, raus: null }, offen: false, stapel: [], mitteilungen: [], lampe: false, verpasst: 0, letzterStapel: null,
    downloads: {}, // [key] = { start, dauer }
};

const TAGE = ['Sonntag', 'Montag', 'Dienstag', 'Mittwoch', 'Donnerstag', 'Freitag', 'Samstag'];
const MONATE = ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'];
const KLINGELTOENE = ['Wellen', 'Klassisch', 'Puls', 'Marimba'];
const BUCHST = { 2: 'ABC', 3: 'DEF', 4: 'GHI', 5: 'JKL', 6: 'MNO', 7: 'PQRS', 8: 'TUV', 9: 'WXYZ', 0: '+' };

// ------------------------------------------------------------------ Icons (SVG)
const I = {
    telefon: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M6.6 10.8a15.1 15.1 0 0 0 6.6 6.6l2.2-2.2c.3-.3.7-.4 1-.2 1.1.4 2.3.6 3.6.6.6 0 1 .4 1 1V20c0 .6-.4 1-1 1A17 17 0 0 1 3 4c0-.6.4-1 1-1h3.5c.6 0 1 .4 1 1 0 1.3.2 2.5.6 3.6.1.3 0 .7-.2 1l-2.3 2.2z"/></svg>',
    nachricht: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 3C6.5 3 2 6.7 2 11.2c0 2.6 1.5 4.9 3.8 6.4-.2 1.3-.8 2.5-1.8 3.4 2 0 3.8-.7 5.2-1.8 .9.2 1.8.3 2.8.3 5.5 0 10-3.7 10-8.3S17.5 3 12 3z"/></svg>',
    kontakt: '<svg viewBox="0 0 24 24" fill="currentColor"><circle cx="12" cy="8" r="4.2"/><path d="M3.5 20.5c.8-4 4.3-6.5 8.5-6.5s7.7 2.5 8.5 6.5z"/></svg>',
    zahnrad: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M19.4 13a7.5 7.5 0 0 0 0-2l2.1-1.6-2-3.5-2.5 1a7.6 7.6 0 0 0-1.7-1L15 3h-4l-.4 2.7c-.6.3-1.2.6-1.7 1l-2.5-1-2 3.5L6.6 11a7.5 7.5 0 0 0 0 2l-2.1 1.6 2 3.5 2.5-1c.5.4 1.1.7 1.7 1L11 21h4l.4-2.7c.6-.3 1.2-.6 1.7-1l2.5 1 2-3.5zM13 15.5a3.5 3.5 0 1 1 0-7 3.5 3.5 0 0 1 0 7z" transform="translate(-1 0)"/></svg>',
    stern: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 3l2.8 5.8 6.2.9-4.5 4.4 1.1 6.2L12 17.4 6.4 20.3l1.1-6.2L3 9.7l6.2-.9z"/></svg>',
    uhr: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/></svg>',
    tasten: '<svg viewBox="0 0 24 24" fill="currentColor"><circle cx="6" cy="5" r="2"/><circle cx="12" cy="5" r="2"/><circle cx="18" cy="5" r="2"/><circle cx="6" cy="11" r="2"/><circle cx="12" cy="11" r="2"/><circle cx="18" cy="11" r="2"/><circle cx="6" cy="17" r="2"/><circle cx="12" cy="17" r="2"/><circle cx="18" cy="17" r="2"/><circle cx="12" cy="22" r="1.6"/></svg>',
    loeschen: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M9 5h11a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H9l-7-7zm4.4 4L12 10.4l1.6 1.6-1.6 1.6 1.4 1.4 1.6-1.6 1.6 1.6 1.4-1.4-1.6-1.6 1.6-1.6L16.6 9 15 10.6z"/></svg>',
    senden: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><path d="M12 19V5M5 12l7-7 7 7"/></svg>',
    stift: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M4 20h4L19 9l-4-4L4 16z"/><path d="M14 6l4 4"/></svg>',
    plus: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"><path d="M12 5v14M5 12h14"/></svg>',
    schloss: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M7 10V7a5 5 0 0 1 10 0v3h1a1 1 0 0 1 1 1v9a1 1 0 0 1-1 1H6a1 1 0 0 1-1-1v-9a1 1 0 0 1 1-1zm2 0h6V7a3 3 0 0 0-6 0z"/></svg>',
    schlossOffen: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M7 10V7a5 5 0 0 1 9.6-2l-1.8.9A3 3 0 0 0 9 7v3h9a1 1 0 0 1 1 1v9a1 1 0 0 1-1 1H6a1 1 0 0 1-1-1v-9a1 1 0 0 1 1-1z"/></svg>',
    lampe: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M7 2h10v4l-2 4v11a1 1 0 0 1-1 1h-4a1 1 0 0 1-1-1V10L7 6zm5 11a1.3 1.3 0 1 0 0 2.6 1.3 1.3 0 0 0 0-2.6z"/></svg>',
    flugzeug: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M21 16v-2l-8-5V3.5a1.5 1.5 0 0 0-3 0V9l-8 5v2l8-2.5V19l-2 1.5V22l3.5-1 3.5 1v-1.5L13 19v-5.5z"/></svg>',
    wlan: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 20.5l3.2-3.9a5 5 0 0 0-6.4 0zM5.4 12.5l1.9 2.3a7.5 7.5 0 0 1 9.4 0l1.9-2.3a10.5 10.5 0 0 0-13.2 0zM2 8.4l1.9 2.3a12.8 12.8 0 0 1 16.2 0L22 8.4a15.8 15.8 0 0 0-20 0z"/></svg>',
    antenne: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M11 10.7a2 2 0 1 1 2 0V22h-2zM7.1 6.1l1.4 1.4a5 5 0 0 0 0 7l-1.4 1.4a7 7 0 0 1 0-9.8zm9.8 0a7 7 0 0 1 0 9.8l-1.4-1.4a5 5 0 0 0 0-7zM4.2 3.2l1.4 1.4a9 9 0 0 0 0 12.8l-1.4 1.4a11 11 0 0 1 0-15.6zm15.6 0a11 11 0 0 1 0 15.6l-1.4-1.4a9 9 0 0 0 0-12.8z"/></svg>',
    mond: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M20 15.3A8.5 8.5 0 0 1 8.7 4a8.5 8.5 0 1 0 11.3 11.3z"/></svg>',
    glocke: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 22a2.5 2.5 0 0 0 2.5-2.5h-5A2.5 2.5 0 0 0 12 22zm7-6V11a7 7 0 0 0-5.5-6.8V3.5a1.5 1.5 0 0 0-3 0v.7A7 7 0 0 0 5 11v5l-2 2v1h18v-1z"/></svg>',
    glockeAus: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 22a2.5 2.5 0 0 0 2.5-2.5h-5A2.5 2.5 0 0 0 12 22zM19 16v-5a7 7 0 0 0-5.5-6.8V3.5a1.5 1.5 0 0 0-3 0v.7c-1 .2-1.9.7-2.6 1.3L19 16.6zM3.3 2.3 2 3.6l3.3 3.3A7 7 0 0 0 5 11v5l-2 2v1h14.4l3 3 1.3-1.3z"/></svg>',
    sonne: '<svg viewBox="0 0 24 24" fill="currentColor"><circle cx="12" cy="12" r="4.5"/><path d="M11 1h2v3h-2zm0 19h2v3h-2zM1 11h3v2H1zm19 0h3v2h-3zM4.2 5.6l1.4-1.4 2.1 2.1-1.4 1.4zm12.1 12.1 1.4-1.4 2.1 2.1-1.4 1.4zM4.2 18.4l2.1-2.1 1.4 1.4-2.1 2.1zM16.3 6.3l2.1-2.1 1.4 1.4-2.1 2.1z"/></svg>',
    akku: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M3 7h15a2 2 0 0 1 2 2v1h1v4h-1v1a2 2 0 0 1-2 2H3a2 2 0 0 1-2-2V9a2 2 0 0 1 2-2zm1 2.5v5h9v-5z"/></svg>',
    hand: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zm1 15h-2v-2h2zm0-4h-2V7h2z"/></svg>',
    bild: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M4 4h16a1 1 0 0 1 1 1v14a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V5a1 1 0 0 1 1-1zm1 13h14l-4.5-6-3.5 4.5-2.5-3z"/></svg>',
    gesicht: '<svg viewBox="0 0 48 48" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round"><path d="M4 14V8a4 4 0 0 1 4-4h6M34 4h6a4 4 0 0 1 4 4v6M44 34v6a4 4 0 0 1-4 4h-6M14 44H8a4 4 0 0 1-4-4v-6M16 17v4M32 17v4M24 17v10h-2M17 33c4 3.5 10 3.5 14 0"/></svg>',
    sim: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M7 2h7l5 5v14a1 1 0 0 1-1 1H7a1 1 0 0 1-1-1V3a1 1 0 0 1 1-1zm2 10v6h6v-6z"/></svg>',
    info: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zm1 15h-2v-6h2zm0-8h-2V7h2z"/></svg>',
    lupe: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"><circle cx="10.5" cy="10.5" r="6.5"/><path d="M20 20l-4.8-4.8"/></svg>',
    haken: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg>',
    kreis: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2"><circle cx="12" cy="12" r="7"/></svg>',
    gruppe: '<svg viewBox="0 0 24 24" fill="currentColor"><circle cx="9" cy="8" r="3.4"/><path d="M2.5 19.5c.6-3.6 3.3-5.8 6.5-5.8s5.9 2.2 6.5 5.8z"/><circle cx="16.8" cy="9" r="2.6"/><path d="M16.2 13.7c3 .1 4.9 2 5.3 5.1h-4.6c-.2-1.9-.4-3.4-.7-5.1z"/></svg>',
    herz: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 20.5s-7.5-4.6-7.5-10.4A4.1 4.1 0 0 1 12 7.4a4.1 4.1 0 0 1 7.5 2.7c0 5.8-7.5 10.4-7.5 10.4z"/></svg>',
    herzLeer: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M12 20s-7.5-4.6-7.5-10.4A4.1 4.1 0 0 1 12 6.9a4.1 4.1 0 0 1 7.5 2.7C19.5 15.4 12 20 12 20z"/></svg>',
    pin: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 2a7 7 0 0 0-7 7c0 5 7 13 7 13s7-8 7-13a7 7 0 0 0-7-7zm0 9.5A2.5 2.5 0 1 1 12 6.5a2.5 2.5 0 0 1 0 5z"/></svg>',
    reinPfeil: '<svg viewBox="0 0 24 24" width="12" height="12" fill="currentColor"><path d="M17 5.4 15.6 4 7 12.6V8H5v8h8v-2H8.4z"/></svg>',
};

const APPS = {
    telefon: { name: 'Telefon', klasse: 'g-telefon', icon: I.telefon },
    nachrichten: { name: 'Nachrichten', klasse: 'g-nachrichten', icon: I.nachricht },
    kontakte: { name: 'Kontakte', klasse: 'g-kontakte', icon: I.kontakt },
    einstellungen: { name: 'Einstellungen', klasse: 'g-einstellungen', icon: I.zahnrad },
    appstore: { name: 'App Store', klasse: 'g-appstore', icon: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><path d="M9.5 4.5 16 16M14.5 4.5 8 16M5 16h14M6.5 19.5 5.5 21M17.5 19.5l1 1.5"/></svg>' },
    karten: { name: 'Karten', klasse: 'g-karten', icon: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 2a7 7 0 0 0-7 7c0 5 7 13 7 13s7-8 7-13a7 7 0 0 0-7-7zm0 9.5A2.5 2.5 0 1 1 12 6.5a2.5 2.5 0 0 1 0 5z"/></svg>' },
};

// ------------------------------------------------------------------ Hilfen
const zwei = (n) => String(n).padStart(2, '0');
const uhrText = () => `${zwei(S.status.uhr.h)}:${zwei(S.status.uhr.m)}`;
const datumText = () => `${TAGE[S.status.uhr.wochentag] || ''}, ${S.status.uhr.tag}. ${MONATE[(S.status.uhr.monat || 0) % 12]}`;
const E = () => (S.geraet && S.geraet.einstellungen) || {};
const meineNummer = () => S.geraet && S.geraet.sim && S.geraet.sim.nummer;
const liste = (x) => (Array.isArray(x) ? x : []);
// Apps aus dem App Store: installiert? (Lua schickt leere Tabellen evtl. als [])
const installiert = (k) => !!(E().apps && E().apps[k]);
const STORE_APP = (k) => !!liste(S.cfg.apps).find((a) => a.key === k);
const APP_OEFFNEN = {}; // [key] = () => {...} – eigene Startlogik einer App (apps/*.js)
const TASTEN = {};      // [ansicht] = (event) => true, wenn die Taste verarbeitet wurde
const BADGE = {};       // [app] = () => Zahl für das rote Abzeichen im Home-Bildschirm
// Home-Raster: App Store, dann die installierten Apps in Installationsreihenfolge, laufende Downloads am Ende
function homeApps() {
    const inst = Object.entries(E().apps || {}).filter(([k]) => APPS[k]).sort((a, b) => a[1] - b[1]).map(([k]) => k);
    return ['appstore', ...inst, ...Object.keys(S.downloads).filter((k) => !inst.includes(k))];
}
// Lua schickt leere Tabellen als {} – hier immer Listen
function setzeInhalte(inh) { if (inh) S.inhalte = { kontakte: liste(inh.kontakte), chats: liste(inh.chats), anrufe: liste(inh.anrufe), mailboxNeu: Number(inh.mailboxNeu) || 0, sperrliste: liste(inh.sperrliste) }; }

function nummerHuebsch(n) {
    n = String(n || '');
    if (/^0\d{10}$/.test(n)) return `${n.slice(0, 4)} ${n.slice(4)}`;
    return n;
}
function kontaktVon(nummer) { return S.inhalte.kontakte.find((k) => k.nummer === nummer); }
const istGruppe = (p) => /^g:\d+$/.test(String(p || ''));
const gruppeVon = (p) => S.inhalte.chats.find((c) => c.partner === p && c.gruppe);
const gesperrt = (n) => liste(S.inhalte.sperrliste).includes(n);
function nameVon(nummer) {
    if (!nummer) return 'Unbekannt';
    if (istGruppe(nummer)) { const g = gruppeVon(nummer); return g ? g.gruppe : 'Gruppe'; }
    if (S.cfg.notruf && S.cfg.notruf[nummer]) return `Notruf ${nummer}`;
    const k = kontaktVon(nummer);
    return k ? k.name : nummerHuebsch(nummer);
}
function initialen(name) {
    const t = String(name || '').trim().split(/\s+/).filter((w) => /^\p{L}/u.test(w));
    if (!t.length) return I.kontakt.replace('<svg', '<svg style="width:60%;height:60%"');
    return esc((t[0][0] + (t.length > 1 ? t[t.length - 1][0] : '')).toUpperCase());
}
function zeitKurz(sek) {
    const d = new Date(sek * 1000); const jetzt = new Date();
    if (d.toDateString() === jetzt.toDateString()) return `${zwei(d.getHours())}:${zwei(d.getMinutes())}`;
    const gestern = new Date(jetzt); gestern.setDate(jetzt.getDate() - 1);
    if (d.toDateString() === gestern.toDateString()) return 'Gestern';
    if (jetzt - d < 6 * 86400000) return TAGE[d.getDay()];
    return `${zwei(d.getDate())}.${zwei(d.getMonth() + 1)}.${String(d.getFullYear()).slice(2)}`;
}
function dauerText(s) { return `${Math.floor(s / 60)}:${zwei(s % 60)}`; }
function cent(c) { return `$ ${(c / 100).toFixed(2).replace('.', ',')}`; }
function mb(v) { return v >= 1024 ? `${(v / 1024).toFixed(1).replace('.', ',')} GB` : `${Math.round(v * 10) / 10} MB`.replace('.', ','); }

// ------------------------------------------------------------------ Töne (WebAudio, ohne Dateien)
let AC = null;
function ac() { if (!AC) AC = new (window.AudioContext || window.webkitAudioContext)(); if (AC.state === 'suspended') AC.resume(); return AC; }
function note(ziel, f, t, d, typ = 'sine', vol = 0.35) {
    const a = ac(); const o = a.createOscillator(); const g = a.createGain();
    o.type = typ; o.frequency.value = f;
    g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(vol, t + 0.012); g.gain.exponentialRampToValueAtTime(0.0001, t + d);
    o.connect(g); g.connect(ziel); o.start(t); o.stop(t + d + 0.05);
}
// Muster je Klingelton: [Länge in s, (ziel, t0) => Noten planen]
const MUSTER = [
    [2.4, (z, t) => { [659, 784, 988, 1175, 988, 784].forEach((f, i) => note(z, f, t + i * 0.16, 0.5)); [659, 784, 988, 1319].forEach((f, i) => note(z, f, t + 1.1 + i * 0.13, 0.55)); }],
    [3.0, (z, t) => { for (let i = 0; i < 22; i++) note(z, i % 2 ? 1520 : 1250, t + i * 0.045, 0.05, 'square', 0.12); for (let i = 0; i < 22; i++) note(z, i % 2 ? 1520 : 1250, t + 1.25 + i * 0.045, 0.05, 'square', 0.12); }],
    [1.6, (z, t) => { note(z, 880, t, 0.18, 'triangle', 0.4); note(z, 880, t + 0.25, 0.18, 'triangle', 0.4); note(z, 1320, t + 0.5, 0.3, 'triangle', 0.35); }],
    [2.2, (z, t) => { [523, 659, 784, 659, 880, 784].forEach((f, i) => { note(z, f, t + i * 0.18, 0.4, 'sine', 0.3); note(z, f * 2, t + i * 0.18, 0.15, 'sine', 0.08); }); }],
    [1.2, (z, t) => { for (let i = 0; i < 4; i++) note(z, 2093, t + i * 0.14, 0.09, 'square', 0.14); }], // 5: Wecker / Timer
];
const klingeln = {}; // [id] = { gain, timer }
function klingelnStart(id, ton, vol) {
    if (klingeln[id]) { klingeln[id].gain.gain.setTargetAtTime(vol, ac().currentTime, 0.1); return; }
    const a = ac(); const g = a.createGain(); g.gain.value = vol; g.connect(a.destination);
    const [laenge, plan] = MUSTER[(ton - 1) % MUSTER.length] || MUSTER[0];
    const spiel = () => plan(g, ac().currentTime + 0.05);
    spiel();
    klingeln[id] = { gain: g, timer: setInterval(spiel, laenge * 1000) };
}
function klingelnStop(id) {
    const k = klingeln[id]; if (!k) return;
    clearInterval(k.timer); k.gain.gain.setTargetAtTime(0, ac().currentTime, 0.05);
    setTimeout(() => k.gain.disconnect(), 400); delete klingeln[id];
}
let ton425 = null;
function freizeichen(art) { // 'frei' (1 s an, 4 s aus) | 'besetzt' (0,48/0,48) | null
    if (ton425) { clearInterval(ton425); ton425 = null; }
    if (!art) return;
    const z = ac().destination;
    const spiel = () => { const t = ac().currentTime + 0.02; if (art === 'frei') note(z, 425, t, 1.0, 'sine', 0.08); else note(z, 425, t, 0.48, 'sine', 0.08); };
    spiel(); ton425 = setInterval(spiel, art === 'frei' ? 5000 : 960);
}
function nachrichtenTon() { const z = ac().destination; const t = ac().currentTime + 0.02; note(z, 1318, t, 0.12, 'sine', 0.25); note(z, 1046, t + 0.13, 0.12, 'sine', 0.25); note(z, 1568, t + 0.26, 0.25, 'sine', 0.25); }
function vorhoeren(ton) { klingelnStart('vorschau', ton, 0.6); setTimeout(() => klingelnStop('vorschau'), 2500); }

// ------------------------------------------------------------------ Grundgerüst
const app = $('#app');
let aktuelleAnsicht = null;
let ansichtSchluessel = null; // Ansicht + Tab: Scroll nur innerhalb desselben Tabs behalten

function rendern(animation) {
    const top = S.stapel[S.stapel.length - 1];
    if (!top) return;
    const fn = ANSICHTEN[top.name];
    const res = fn(top.p || {});
    if (aktuelleAnsicht === 'karten' && top.name !== 'karten') { karteZeigen(false); if (!S.navi) post('karte', { an: false }); }
    // Neu zeichnen derselben Ansicht (z. B. Download fertig): Scrollposition behalten statt nach oben zu springen
    const schluessel = `${top.name}|${(top.p && top.p.tab) || ''}`;
    const scroll = !animation && ansichtSchluessel === schluessel ? scrollMerken(app.firstElementChild) : null;
    const el = document.createElement('div');
    el.className = `ansicht ${res.klasse || ''} ${animation || ''}`;
    el.innerHTML = res.html;
    app.innerHTML = '';
    app.appendChild(el);
    if (scroll) scrollSetzen(el, scroll);
    aktuelleAnsicht = top.name;
    ansichtSchluessel = schluessel;
    $('#wallpaper').classList.toggle('unscharf', !!res.unscharf);
    $('#statusleiste').classList.toggle('weiss', !!res.weiss);
    $('#homebar').style.display = res.ohneHomebar ? 'none' : '';
    if (res.nachher) res.nachher(el);
    island();
}
function scrollMerken(el) {
    if (!el) return null;
    const l = [];
    const alle = el.querySelectorAll('*');
    alle.forEach((x, i) => { if (x.scrollTop || x.scrollLeft) l.push({ i, k: x.className, top: x.scrollTop, left: x.scrollLeft }); });
    return l.length ? l : null;
}
function scrollSetzen(el, l) {
    const alle = el.querySelectorAll('*');
    for (const s of l) {
        // gleiche Stelle im neuen Inhalt, sonst erstes Element mit derselben Klasse
        let x = alle[s.i];
        if (!x || x.className !== s.k) x = [...alle].find((y) => y.className === s.k);
        if (x) { x.scrollTop = s.top; x.scrollLeft = s.left; }
    }
}
function oeffne(name, p = {}, animation = 'rein') { S.stapel.push({ name, p }); rendern(animation); }
function ersetze(name, p = {}, animation = '') { S.stapel[S.stapel.length - 1] = { name, p }; rendern(animation); }
function zurueck() { if (S.stapel.length > 1) { S.stapel.pop(); rendern('zurueck'); } }
function heim() { if (!S.entsperrt) return; S.stapel = [{ name: 'home' }]; rendern('zurueck'); }
function neuZeichnen() { rendern(''); }
function aktuell() { return S.stapel[S.stapel.length - 1] || {}; }

function hintergrund() {
    const wp = $('#wallpaper'); wp.className = `wp-${E().hintergrund || 1}` + (wp.classList.contains('unscharf') ? ' unscharf' : '');
    $('#bildschirm').classList.toggle('hell', E().dunkel === false);
    $('#dimmer').style.opacity = String(Math.max(0, (100 - (E().helligkeit || 100)) / 100 * 0.75));
}

function statusleiste() {
    const st = S.status; const e = E();
    $('#sl-zeit').textContent = uhrText();
    const balken = $('#sl-balken').children;
    const flug = e.flugmodus; const ohneSim = !S.geraet || !S.geraet.sim;
    for (let i = 0; i < 4; i++) balken[i].classList.toggle('an', !flug && !ohneSim && st.signal > i);
    $('#sl-balken').style.display = flug ? 'none' : '';
    $('#sl-netz').textContent = flug ? '' : ohneSim ? 'Keine SIM' : st.signal === 0 ? 'Kein Netz' : '';
    $('#sl-typ').innerHTML = flug ? I.flugzeug.replace('<svg', '<svg style="width:1.05em;height:1.05em;vertical-align:-0.15em"')
        : st.wlan ? I.wlan.replace('<svg', '<svg style="width:1.05em;height:1.05em;vertical-align:-0.15em"')
            : (!ohneSim && st.signal > 0 ? (st.signal >= 3 ? '5G' : 'LTE') : '');
    const akku = Math.max(0, Math.min(100, st.akku));
    const a = $('#sl-akku');
    a.querySelector('.akku-fuell').style.width = `${akku}%`;
    a.querySelector('b').textContent = Math.floor(akku);
    a.classList.toggle('niedrig', akku <= 20 && !st.laden);
    a.classList.toggle('laedt', !!st.laden);
}

// Dynamic Island: laufendes Gespräch, wenn der Anrufbildschirm nicht offen ist
let islandTimer = null;
function island() {
    const is = $('#island');
    const zeigen = S.anruf && aktuelleAnsicht !== 'anruf';
    is.classList.toggle('aktiv', !!zeigen);
    clearInterval(islandTimer);
    if (!zeigen) return;
    const upd = () => {
        const a = S.anruf; if (!a) return;
        is.querySelector('.is-links').innerHTML = `<span class="is-gruen" style="width:1em;display:inline-flex">${I.telefon}</span>${a.status === 'aktiv' ? dauerText(Math.floor((Date.now() - a.start) / 1000)) : '…'}`;
        is.querySelector('.is-rechts').innerHTML = '<span class="welle"><i></i><i></i><i></i><i></i></span>';
    };
    upd(); islandTimer = setInterval(upd, 1000);
}

// Hinweisdialog im Handy
function alertBox({ titel, text = '', knoepfe = [{ label: 'OK' }], eingabe = null }) {
    return new Promise((resolve) => {
        const hg = document.createElement('div'); hg.className = 'alert-hg';
        hg.innerHTML = `<div class="alert"><div class="a-text"><b>${esc(titel)}</b><span>${esc(text)}</span>${eingabe ? `<input type="${eingabe.typ || 'text'}" placeholder="${esc(eingabe.platzhalter || '')}" maxlength="${eingabe.max || 40}">` : ''}</div>
            <div class="a-knoepfe">${knoepfe.map((k, i) => `<button data-i="${i}" class="${k.rot ? 'rot' : ''}">${esc(k.label)}</button>`).join('')}</div></div>`;
        $('#bildschirm').appendChild(hg);
        const inp = hg.querySelector('input'); if (inp) setTimeout(() => inp.focus(), 50);
        hg.querySelectorAll('button').forEach((b) => b.addEventListener('click', () => {
            const i = Number(b.dataset.i); hg.remove(); resolve({ i, wert: inp ? inp.value : null });
        }));
    });
}
const hinweis = (titel, text) => alertBox({ titel, text });

// Mitteilung als Banner (im Handy oben, sonst außen unten rechts)
function mitteilung({ app = 'nachrichten', titel, text, ziel, dauer = 5000, anruf = false, stumm = false }) {
    const html = `<div class="app-mini ${APPS[app] ? APPS[app].klasse : 'g-telefon'}" style="display:flex;align-items:center;justify-content:center;color:#fff">${(APPS[app] || APPS.telefon).icon.replace('<svg', '<svg style="width:60%;height:60%"')}</div>
        <div class="m-text"><div class="m-kopf"><b>${esc(titel)}</b><span>jetzt</span></div><div class="m-body">${text}</div></div>`;
    const el = document.createElement('div'); el.className = 'mitteilung' + (anruf ? ' anruf-m' : '') + (!S.offen && stumm ? ' vibriert' : ''); el.innerHTML = html;
    const box = S.offen ? $('#banner') : $('#aussen');
    box.appendChild(el);
    while (box.children.length > 3) box.firstChild.remove();
    if (ziel && S.offen) el.addEventListener('click', () => { el.remove(); if (S.entsperrt) ziel(); });
    const weg = () => { el.classList.add('weg'); setTimeout(() => el.remove(), 400); };
    if (dauer) setTimeout(weg, dauer);
    return { el, weg };
}

// ------------------------------------------------------------------ Ansichten
const ANSICHTEN = {};

// Sperrbildschirm
ANSICHTEN.sperre = (p) => ({
    klasse: 'sperre transparent', weiss: true,
    html: `<div class="schloss ${p.offen ? 'offen' : ''}">${p.faceid ? `<span class="faceid">${I.gesicht}</span>` : (p.offen ? I.schlossOffen : I.schloss)}</div>
        <div class="datum">${esc(datumText())}</div>
        <div class="uhr">${uhrText()}</div>
        <div class="mitteilungen">${S.mitteilungen.slice(-4).reverse().map((m) => `<div class="mitteilung"><div class="app-mini ${APPS[m.app].klasse}" style="display:flex;align-items:center;justify-content:center;color:#fff">${APPS[m.app].icon.replace('<svg', '<svg style="width:60%;height:60%"')}</div>
            <div class="m-text"><div class="m-kopf"><b>${esc(m.titel)}</b><span>${esc(m.zeit)}</span></div><div class="m-body">${E().vorschau === false ? 'Mitteilung' : esc(m.text)}</div></div></div>`).join('')}</div>
        <div class="unten"><div class="rund-knopf ${S.lampe ? 'an' : ''}" data-act="lampe">${I.lampe}</div>
            <span class="hinweis">${p.offen ? 'Zum Öffnen nach oben wischen' : 'Tippen zum Entsperren'}</span>
            <div class="rund-knopf" data-act="notrufStart">${I.telefon}</div></div>`,
    nachher(el) {
        el.addEventListener('click', (e) => { if (!e.target.closest('[data-act]')) entsperrenStart(); });
    },
});

async function entsperrenStart() {
    const g = S.geraet; if (!g) return;
    if (!g.eingerichtet) return ersetze('einrichten', { schritt: 1 }, 'auf');
    const top = aktuell();
    if (top.name === 'sperre' && top.p.offen) return entsperrt(top.p.inhalte);
    if (g.faceId) {
        ersetze('sperre', { faceid: true });
        const [ok, inh] = await server('entsperren', null);
        await new Promise((r) => setTimeout(r, 650));
        if (ok) { ersetze('sperre', { offen: true, inhalte: inh }); setTimeout(() => { if (aktuell().name === 'sperre' && aktuell().p.offen) entsperrt(inh); }, 450); return; }
    }
    ersetze('code', { eingabe: '' }, 'auf');
}

function entsperrt(inhalte) {
    setzeInhalte(inhalte);
    S.entsperrt = true;
    S.mitteilungen = [];
    const zurueckZu = S.letzterStapel && S.letzterStapel.imei === S.geraet.imei ? S.letzterStapel.stapel : null;
    S.stapel = zurueckZu && zurueckZu.length ? zurueckZu : [{ name: 'home' }];
    if (S.anruf) S.stapel.push({ name: 'anruf', p: {} });
    rendern('auf');
}

// Code-Eingabe (Entsperren)
ANSICHTEN.code = (p) => {
    const laenge = (S.geraet && S.geraet.codeLaenge) || 6;
    return {
        klasse: 'code transparent', unscharf: true, weiss: true,
        html: `<h2>Code eingeben</h2><div class="info">${esc(p.info || '')}</div>
            <div class="punkte ${p.wackeln ? 'wackeln' : ''}">${Array.from({ length: laenge }, (_, i) => `<i class="${i < p.eingabe.length ? 'voll' : ''}"></i>`).join('')}</div>
            ${tastenfeld('ziffer')}
            <div class="fuss"><button data-act="notrufStart">Notruf</button><button data-act="${p.eingabe.length ? 'codeLoeschen' : 'sperreZurueck'}">${p.eingabe.length ? 'Löschen' : 'Abbrechen'}</button></div>`,
    };
};
function tastenfeld(act) {
    const t = [1, 2, 3, 4, 5, 6, 7, 8, 9];
    return `<div class="tasten">${t.map((z) => `<div class="taste-z" data-act="${act}" data-arg="${z}"><b>${z}</b><small>${BUCHST[z] || '&nbsp;'}</small></div>`).join('')}
        <div class="taste-z leer"></div><div class="taste-z" data-act="${act}" data-arg="0"><b>0</b></div><div class="taste-z leer"></div></div>`;
}

// Einrichtungsassistent
ANSICHTEN.einrichten = (p) => {
    if (p.schritt === 1) return {
        klasse: 'einrichten',
        html: `<div class="hallo">Hallo</div><p>Willkommen bei deinem neuen ${esc(S.cfg.modell || 'iFruit 18')}.<br>Richte jetzt Face ID und einen Code ein.</p>
            <div style="width:100%;margin-top:3em"><button class="knopf" data-act="einrichtenWeiter">Weiter</button></div>`,
    };
    const laenge = p.laenge || 6;
    return {
        klasse: 'code', weiss: true,
        html: `<h2>${p.schritt === 2 ? 'Code erstellen' : 'Code bestätigen'}</h2><div class="info">${esc(p.info || (p.schritt === 2 ? `Gib einen ${laenge}-stelligen Code ein.` : 'Gib den Code erneut ein.'))}</div>
            <div class="punkte ${p.wackeln ? 'wackeln' : ''}">${Array.from({ length: laenge }, (_, i) => `<i class="${i < (p.eingabe || '').length ? 'voll' : ''}"></i>`).join('')}</div>
            ${tastenfeld('einrichtenZiffer')}
            <div class="fuss"><button data-act="einrichtenLaenge">${p.schritt === 2 ? (laenge === 6 ? '4-stelliger Code' : '6-stelliger Code') : ''}</button><button data-act="einrichtenLoeschen">Löschen</button></div>`,
        nachher(el) { el.style.background = '#000'; },
    };
};

// App-Symbol während des Downloads (grau mit Fortschrittsring wie im App Store)
function iconLaedt(k) {
    const d = S.downloads[k]; const rest = Math.max(0, d.dauer - (Date.now() - d.start));
    return `<div class="app-icon laedt"><div class="ico ${APPS[k].klasse}">${APPS[k].icon}<div class="ring-klein"><svg viewBox="0 0 36 36"><circle cx="18" cy="18" r="15"/><circle class="fort" cx="18" cy="18" r="15" style="animation-duration:${d.dauer}ms;animation-delay:-${d.dauer - rest}ms"/></svg></div></div><span>Laden …</span></div>`;
}

// Home (home.js): Seiten, Dock, Ordner, Widgets, App-Mediathek; gedrückt halten = bearbeiten
let HOME = null; let HOME_IMEI = null;
const WD = { zeit: 0, wetter: null, termine: null, notizen: null }; // Widget-Daten (sparsam nachladen, kostet Datenvolumen)

function homeBadge(k) {
    if (k === 'telefon') return S.verpasst + (S.inhalte.mailboxNeu || 0);
    if (k === 'nachrichten') return S.inhalte.chats.reduce((s, c) => s + Number(c.ungelesen || 0), 0);
    return BADGE[k] ? BADGE[k]() : 0;
}
function homeInfo(k) {
    if (!APPS[k]) return null;
    if (S.downloads[k]) return { html: iconLaedt(k), name: APPS[k].name };
    return { name: APPS[k].name, klasse: APPS[k].klasse, icon: APPS[k].icon, badge: homeBadge(k) };
}
const homeVerfuegbar = () => ['telefon', 'nachrichten', 'kontakte', 'einstellungen', ...homeApps()];
const homeStandard = () => ({ seiten: [[{ t: 'widget', w: 'mobilfunk', g: 'mittel' }, ...homeApps().map((k) => ({ t: 'app', k }))]], dock: ['telefon', 'nachrichten', 'kontakte', 'einstellungen'] });
const appDa = (k) => installiert(k);

const WIDGETS_HANDY = {
    mobilfunk: { name: 'Mobilfunk', beschreibung: 'Nummer, Datenvolumen, Guthaben', groessen: ['mittel', 'klein'], oeffnen: () => aktionen.app('einstellungen'),
        render(g) {
            const sim = S.geraet && S.geraet.sim;
            const daten = !sim ? 'Keine SIM' : sim.unbegrenzt ? 'Unbegrenzt' : mb(sim.datenMb || 0);
            const tag = `<div class="wg-titel wg-rot">${esc(TAGE[S.status.uhr.wochentag] || '')}</div><div class="wg-gross">${S.status.uhr.tag}</div><div class="wg-klein">${esc(MONATE[(S.status.uhr.monat || 0) % 12])}</div>`;
            if (g === 'klein') return `<div class="wg-titel">Mobilfunk</div><div class="wg-gross" style="font-size:1.5em;margin-top:0.3em">${esc(daten)}</div><div class="wg-klein wg-unten">${esc(sim ? nummerHuebsch(sim.nummer) : '')}</div>`;
            return `<div style="display:flex;justify-content:space-between;height:100%"><div>${tag}</div><div style="text-align:right;display:flex;flex-direction:column;justify-content:space-between"><div class="wg-klein">${esc(sim ? nummerHuebsch(sim.nummer) : 'Keine SIM')}</div>
                <div><div style="font-size:1.35em;font-weight:500">${esc(daten)}</div><div class="wg-klein">${sim ? (sim.art === 'prepaid' ? `Guthaben ${esc(sim.guthabenText)}` : esc(sim.tarif)) : ''}</div></div></div></div>`;
        } },
    uhr: { name: 'Uhr', beschreibung: 'Uhrzeit und Datum', groessen: ['klein', 'mittel'], oeffnen: () => installiert('uhr') && aktionen.app('uhr'),
        render(g) {
            if (g === 'klein') return `<div class="wg-titel">${esc(TAGE[S.status.uhr.wochentag] || '')}</div><div class="wg-gross" style="font-size:2.6em;margin-top:auto">${uhrText()}</div><div class="wg-klein">${S.status.uhr.tag}. ${esc(MONATE[(S.status.uhr.monat || 0) % 12])}</div>`;
            return `<div class="wg-titel">Los Santos</div><div class="wg-gross" style="font-size:3.2em;margin-top:auto">${uhrText()}</div><div class="wg-klein">${esc(datumText())}</div>`;
        } },
    akku: { name: 'Batterie', beschreibung: 'Ladestand des Handys', groessen: ['klein'],
        render() {
            const a = Math.floor(Math.max(0, Math.min(100, S.status.akku)));
            const f = a <= 20 ? '#ff453a' : '#30d158';
            return `<div class="wg-titel">Batterie</div><svg viewBox="0 0 36 36" style="width:58%;margin:0.4em auto 0;display:block"><circle cx="18" cy="18" r="15" fill="none" stroke="rgba(255,255,255,0.15)" stroke-width="3.5"/>
                <circle cx="18" cy="18" r="15" fill="none" stroke="${f}" stroke-width="3.5" stroke-dasharray="${(a / 100) * 94.2} 94.2" transform="rotate(-90 18 18)" stroke-linecap="round"/></svg>
                <div class="wg-unten" style="text-align:center;font-weight:600">${a} %${S.status.laden ? ' ⚡' : ''}</div>`;
        } },
    wetter: { name: 'Wetter', beschreibung: 'Aktuelles Wetter in Los Santos', groessen: ['klein', 'mittel'], verfuegbar: () => appDa('wetter'), oeffnen: () => aktionen.app('wetter'),
        render(g) {
            const d = WD.wetter;
            if (!appDa('wetter')) return '<div class="wg-klein">Wetter-App im App Store laden.</div>';
            if (!d || typeof wTyp !== 'function') return '<div class="wg-titel">Wetter</div><div class="wg-klein" style="margin-top:auto">Lädt …</div>';
            const t = wTyp(d.wetter); const temp = temperatur(d.monat, d.h, d.wetter);
            const ico = W_ICON[nacht(d.h) && t[1] === 'sonne' ? 'mond' : t[1]] || '';
            if (g === 'klein') return `<div class="wg-titel">Los Santos</div><div class="wg-gross" style="font-size:2.4em">${temp}°</div><div style="width:1.8em;margin-top:auto">${ico}</div><div class="wg-klein">${esc(t[0])}</div>`;
            return `<div style="display:flex;justify-content:space-between;height:100%"><div><div class="wg-titel">Los Santos</div><div class="wg-gross" style="font-size:2.8em">${temp}°</div><div class="wg-klein">${esc(t[0])}</div></div>
                <div style="display:flex;gap:0.9em;align-items:flex-end">${liste(d.vorhersage).slice(0, 4).map((v) => { const x = v.ab ? new Date(v.ab * 1000) : null; const ty = wTyp(v.weather);
                    return `<div style="text-align:center;font-size:0.8em"><div>${x ? `${zwei(x.getHours())}:${zwei(x.getMinutes())}` : 'Jetzt'}</div><div style="width:1.6em;margin:0.2em auto">${W_ICON[ty[1]] || ''}</div><div>${esc(ty[0]).slice(0, 8)}</div></div>`; }).join('')}</div></div>`;
        } },
    kalender: { name: 'Kalender', beschreibung: 'Nächste Termine', groessen: ['klein', 'mittel'], verfuegbar: () => appDa('kalender'), oeffnen: () => aktionen.app('kalender'),
        render(g) {
            if (!appDa('kalender')) return '<div class="wg-klein">Kalender-App im App Store laden.</div>';
            const jetzt = Date.now() / 1000;
            const l = liste(WD.termine).filter((t) => t.beginn >= jetzt - 3600).sort((a, b) => a.beginn - b.beginn).slice(0, g === 'klein' ? 2 : 3);
            const kopf = `<div class="wg-titel wg-rot">${esc(TAGE[S.status.uhr.wochentag] || '')}</div><div class="wg-gross" style="font-size:${g === 'klein' ? 2 : 2.2}em">${S.status.uhr.tag}</div>`;
            const termine = l.length ? l.map((t) => { const d = new Date(t.beginn * 1000); return `<div class="wg-zeile"><span>${esc(t.titel)}</span><span>${zwei(d.getHours())}:${zwei(d.getMinutes())}</span></div>`; }).join('') : '<div class="wg-klein">Keine Termine</div>';
            return g === 'klein' ? `${kopf}<div class="wg-unten">${termine}</div>` : `<div style="display:flex;gap:1em;height:100%"><div>${kopf}</div><div style="flex:1;min-width:0;display:flex;flex-direction:column;justify-content:center">${termine}</div></div>`;
        } },
    notizen: { name: 'Notizen', beschreibung: 'Zuletzt bearbeitete Notizen', groessen: ['mittel', 'klein'], verfuegbar: () => appDa('notizen'), oeffnen: () => aktionen.app('notizen'),
        render(g) {
            if (!appDa('notizen')) return '<div class="wg-klein">Notizen-App im App Store laden.</div>';
            const l = liste(WD.notizen).slice(0, g === 'klein' ? 2 : 4);
            return `<div class="wg-titel wg-gelb">Notizen</div>${l.length ? l.map((n) => `<div class="wg-zeile" style="border-bottom:1px solid rgba(255,255,255,0.08)"><span>${esc(String(n.text || '').split('\n')[0] || 'Neue Notiz')}</span></div>`).join('') : '<div class="wg-klein" style="margin-top:auto">Keine Notizen</div>'}`;
        } },
};

// Widget-Daten nur laden, wenn das Widget auf dem Home-Bildschirm liegt (höchstens alle 5 Minuten)
async function widgetDatenLaden() {
    if (!HOME || Date.now() - WD.zeit < 300000) return;
    WD.zeit = Date.now();
    const benutzt = new Set(); HOME.layout().seiten.flat().forEach((e) => { if (e.t === 'widget') benutzt.add(e.w); });
    const auf = [];
    if (benutzt.has('wetter') && appDa('wetter')) auf.push(post('wetter').then((d) => { if (d && !d.fehler) WD.wetter = d; }));
    if (benutzt.has('kalender') && appDa('kalender')) auf.push(server('termine').then(([l]) => { WD.termine = liste(l); }));
    if (benutzt.has('notizen') && appDa('notizen')) auf.push(server('notizen').then(([l]) => { WD.notizen = liste(l); }));
    if (!auf.length) return;
    await Promise.all(auf);
    if (aktuelleAnsicht === 'home' && HOME && !HOME.bearbeiten()) HOME.render();
}

ANSICHTEN.home = () => ({
    klasse: 'home transparent', weiss: true,
    html: '<div class="hs hs-handy"></div>',
    nachher(el) {
        const r = el.querySelector('.hs');
        const imei = S.geraet && S.geraet.imei;
        if (!HOME || HOME_IMEI !== imei) {
            HOME_IMEI = imei; WD.zeit = 0;
            HOME = HomeScreen.erstellen({
                el: r, spalten: 4, zeilen: 6, dockMax: 4, dockMin: 4, layout: E().home || homeStandard(),
                apps: homeVerfuegbar, info: homeInfo, widgets: WIDGETS_HANDY, oeffnen: (k) => aktionen.app(k),
                speichern: (l) => { if (S.geraet && S.geraet.einstellungen) S.geraet.einstellungen.home = l; server('einstellung', 'home', l); },
            });
            HOME.render();
        } else HOME.einhaengen(r);
        widgetDatenLaden();
    },
});

// Telefon
ANSICHTEN.telefon = (p) => {
    const tab = p.tab || 'tasten';
    let inhalt = '';
    if (tab === 'tasten') {
        const k = p.nummer && kontaktVon(p.nummer);
        inhalt = `<div class="nummernanzeige">${esc(nummerHuebsch(p.nummer || ''))}</div><div class="nummer-kontakt">${k ? esc(k.name) : (p.nummer ? '<span data-act="kontaktNeu" data-arg="' + esc(p.nummer) + '" style="cursor:pointer">Nummer hinzufügen</span>' : '')}</div>
            <div class="zifferblock">${tastenfeld('waehlen').replace('<div class="taste-z leer"></div><div class="taste-z" data-act="waehlen" data-arg="0"><b>0</b></div><div class="taste-z leer"></div>',
            '<div class="taste-z" data-act="waehlen" data-arg="*"><b>*</b></div><div class="taste-z" data-act="waehlen" data-arg="0"><b>0</b><small>+</small></div><div class="taste-z" data-act="waehlen" data-arg="#"><b>#</b></div>')}
            <div class="reihe-unten"><span></span><div class="anruf-knopf" data-act="anrufen" data-arg="${esc(p.nummer || '')}">${I.telefon}</div><span class="loesch" data-act="waehlenLoeschen" style="${p.nummer ? '' : 'visibility:hidden'}">${I.loeschen}</span></div></div>`;
    } else if (tab === 'zuletzt') {
        const l = S.inhalte.anrufe;
        inhalt = `<div class="kopf"><h1>Anrufe</h1></div><div class="inhalt">${l.length ? `<div class="gruppe">${l.map((a) => {
            const verpasst = a.richtung === 'rein' && a.status !== 'angenommen';
            const art = a.richtung === 'raus' ? (a.status === 'angenommen' ? `Ausgehend · ${dauerText(a.dauer)}` : a.status === 'besetzt' ? 'Besetzt' : 'Nicht erreicht') : (verpasst ? 'Verpasst' : `Eingehend · ${dauerText(a.dauer)}`);
            return `<div class="reihe anrufzeile ${verpasst ? 'verpasst' : ''}" data-act="anrufen" data-arg="${esc(a.partner)}"><div class="label"><b>${esc(nameVon(a.partner))}</b><small>${esc(art)}</small></div><span class="wert">${esc(zeitKurz(a.zeit))}</span>
                ${a.partner !== 'Unbekannt' ? `<span class="info-i" data-act="kontaktZeigenNummer" data-arg="${esc(a.partner)}">i</span>` : ''}</div>`;
        }).join('')}</div>` : '<div class="leer"><b>Keine Anrufe</b></div>'}</div>`;
    } else if (tab === 'favoriten') {
        const f = S.inhalte.kontakte.filter((k) => Number(k.favorit) === 1);
        inhalt = `<div class="kopf"><h1>Favoriten</h1></div><div class="inhalt">${f.length ? `<div class="gruppe">${f.map((k) => `<div class="reihe mit-icon" data-act="anrufen" data-arg="${esc(k.nummer)}"><div class="avatar">${initialen(k.name)}</div><div class="label">${esc(k.name)}<small>mobil</small></div><span class="info-i" data-act="kontaktZeigen" data-arg="${k.id}">i</span></div>`).join('')}</div>`
            : '<div class="leer"><b>Keine Favoriten</b>Markiere Kontakte als Favorit, um sie hier schnell anzurufen.</div>'}</div>`;
    } else if (tab === 'mailbox') {
        inhalt = mailboxInhalt(p);
    } else {
        inhalt = kontaktListe(p.suche || '', 'kontakteTelefon');
    }
    const tabs = [['favoriten', 'Favoriten', I.stern], ['zuletzt', 'Anrufe', I.uhr], ['kontakte', 'Kontakte', I.kontakt], ['tasten', 'Ziffernblock', I.tasten],
        ['mailbox', 'Mailbox', '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M6.5 7a5 5 0 0 1 4 8h3a5 5 0 1 1 4 2h-11a5 5 0 0 1 0-10zm0 2a3 3 0 1 0 0 6 3 3 0 0 0 0-6zm11 0a3 3 0 1 0 0 6 3 3 0 0 0 0-6z"/></svg>']];
    return {
        klasse: '',
        html: `<div style="flex:1;display:flex;flex-direction:column;min-height:0">${inhalt}</div>
            <div class="tabs">${tabs.map(([k, l, ic]) => `<div class="tab ${k === tab ? 'an' : ''}" data-act="telefonTab" data-arg="${k}" style="position:relative">${ic}<span>${l}</span>${k === 'mailbox' && S.inhalte.mailboxNeu ? `<div class="badge" style="top:-0.2em;right:1.2em;font-size:0.9em">${S.inhalte.mailboxNeu}</div>` : ''}</div>`).join('')}</div>`,
        ohneHomebar: false,
    };
};

function kontaktListe(suche, act) {
    const q = suche.toLowerCase();
    const l = S.inhalte.kontakte.filter((k) => !q || k.name.toLowerCase().includes(q) || k.nummer.includes(q));
    const gruppen = {};
    l.forEach((k) => { const b = (k.name[0] || '#').toUpperCase(); (gruppen[b] = gruppen[b] || []).push(k); });
    const mein = meineNummer();
    return `<div class="kopf"><div class="zeile"><span></span><button class="link" data-act="kontaktNeu" style="font-size:1.6em">+</button></div><h1>Kontakte</h1>
        <div class="suche"><span class="ico-inline">${I.lupe}</span><input id="suche" placeholder="Suchen" value="${esc(suche)}" data-suche="${act}"></div></div>
        <div class="inhalt">${mein ? `<div class="gruppe"><div class="reihe mit-icon"><div class="avatar" style="width:3.2em;height:3.2em">${initialen(S.geraet.name)}</div><div class="label"><b style="font-weight:600">${esc(S.geraet.name)}</b><small>Meine Karte · ${esc(nummerHuebsch(mein))}</small></div></div></div>` : ''}
        ${Object.keys(gruppen).sort().map((b) => `<div class="buchstabe">${esc(b)}</div><div class="gruppe" style="margin-bottom:0.4em">${gruppen[b].map((k) => `<div class="reihe" data-act="kontaktZeigen" data-arg="${k.id}"><div class="label">${esc(k.name)}</div></div>`).join('')}</div>`).join('')}
        ${l.length ? `<div class="leer" style="padding:1.2em">${l.length} Kontakt${l.length === 1 ? '' : 'e'}</div>` : '<div class="leer"><b>Keine Kontakte</b>Tippe auf +, um einen Kontakt hinzuzufügen.</div>'}</div>`;
}

// Anrufbildschirm: apps/gespraech.js

// Notruf (auch ohne Entsperren / ohne SIM)
ANSICHTEN.notruf = (p) => {
    if (p.schritt === 'frage') return {
        klasse: 'anruf notruf', weiss: true,
        html: `<div class="avatar gross">!</div><div class="a-name">Notruf ${esc(p.nummer)}</div><div class="a-status">Leitstelle: „Notruf – Polizei oder Rettungsdienst?“</div>
            <div style="margin-top:auto;margin-bottom:3em;width:85%"><button class="knopf" data-act="notrufArt" data-arg="polizei" style="background:#0a84ff">Polizei</button><button class="knopf rot" data-act="notrufArt" data-arg="rettung">Rettungsdienst</button><button class="knopf grau" data-act="notrufAbbruch" style="color:#fff;background:rgba(255,255,255,0.15)">Auflegen</button></div>`,
    };
    if (p.schritt === 'text') return {
        klasse: 'anruf notruf', weiss: true,
        html: `<div class="notruf-box"><h2>${p.art === 'polizei' ? 'Polizei' : 'Rettungsdienst'} · ${esc(p.nummer)}</h2><div style="opacity:0.8">„Wo sind Sie und was ist passiert?“ – Dein Standort wird übermittelt.</div>
            <textarea id="notruf-text" maxlength="300" placeholder="z. B. Verkehrsunfall, eine Person verletzt"></textarea>
            <div style="margin-top:auto"><button class="knopf rot" data-act="notrufSenden">Absenden</button><button class="knopf grau" data-act="notrufAbbruch" style="color:#fff;background:rgba(255,255,255,0.15)">Auflegen</button></div></div>`,
        nachher(el) { setTimeout(() => el.querySelector('textarea').focus(), 100); },
    };
    return {
        klasse: 'code', weiss: true,
        html: `<h2 style="color:#ff453a">Notruf</h2><div class="nummernanzeige" style="margin-top:0.6em;color:#fff">${esc(p.nummer || '')}</div><div class="info">110 Polizei · 112 Rettungsdienst · 911</div>
            <div style="height:1.2em"></div>${tastenfeld('notrufZiffer')}
            <div style="display:flex;justify-content:center;margin-top:1.2em"><div class="anruf-knopf" data-act="notrufWaehlen">${I.telefon}</div></div>
            <div class="fuss"><span></span><button data-act="notrufZurueck">${p.nummer ? 'Löschen' : 'Abbrechen'}</button></div>`,
        nachher(el) { el.style.background = '#000'; },
    };
};

// Karten (ds_karte als iframe). Kostet mobile Daten, über WLAN nicht.
// Das iframe bleibt bestehen (nur ausgeblendet), damit eine laufende Navigation beim App-Wechsel oder mit weggestecktem Handy weiterläuft.
let karteFrame = null; let karteTimer = null;
function karteFrameHolen() {
    if (karteFrame) return karteFrame;
    const em = parseFloat(getComputedStyle($('#handy')).fontSize);
    karteFrame = document.createElement('iframe');
    karteFrame.className = 'karte-frame dauer';
    karteFrame.src = `https://cfx-nui-ds_karte/html/karte.html?oben=${Math.round(em * 3.2)}&unten=${Math.round(em * 1.2)}&dunkel=${E().dunkel === false ? 0 : 1}`;
    $('#bildschirm').insertBefore(karteFrame, $('#statusleiste'));
    return karteFrame;
}
function karteZeigen(an) { if (karteFrame) karteFrame.classList.toggle('sichtbar', !!an); }
function karteSenden(d) { if (karteFrame && karteFrame.contentWindow) karteFrame.contentWindow.postMessage(d, '*'); }
function karteWeg() { if (karteFrame) { karteFrame.remove(); karteFrame = null; } S.navi = false; clearInterval(karteTimer); }
ANSICHTEN.karten = (p) => {
    if (p.fehler) { karteZeigen(false); return { html: `<div class="leer" style="margin-top:6em"><b>Keine Internetverbindung</b>${esc(p.fehler)}</div>` }; }
    return { klasse: 'karten transparent', html: '', nachher() { karteFrameHolen(); karteZeigen(true); karteSenden({ typ: 'dunkel', an: E().dunkel !== false }); } };
};
async function kartenOeffnen() {
    const [ok, msg] = await server('karteDaten');
    S.stapel.push({ name: 'karten', p: ok ? {} : { fehler: msg || 'Keine mobilen Daten.' } }); rendern('auf');
    if (!ok) return;
    post('karte', { an: true });
    clearInterval(karteTimer);
    karteTimer = setInterval(async () => {
        if (!S.navi && (aktuelleAnsicht !== 'karten' || !S.offen)) { clearInterval(karteTimer); post('karte', { an: false }); return; }
        const [weiter, m] = await server('karteDaten');
        if (!weiter) {
            clearInterval(karteTimer); post('karte', { an: false }); S.navi = false; post('navi', { an: false }); naviAussen(null);
            if (aktuelleAnsicht === 'karten') ersetze('karten', { fehler: m || 'Datenvolumen aufgebraucht.' });
        }
    }, 60000);
}
window.addEventListener('message', (e) => {
    const d = e.data;
    if (!d || d.quelle !== 'ds_karte') return;
    if (d.typ === 'wegpunkt') post('wegpunkt', { x: d.x, y: d.y });
    else if (d.typ === 'plzWegpunkt') post('wegpunkt', { plz: d.plz });
    else if (d.typ === 'tippen') post('tippen', { an: d.an });
});

// Nachrichten
ANSICHTEN.nachrichten = () => {
    const l = S.inhalte.chats;
    return {
        html: `<div class="kopf"><div class="zeile"><span></span><button class="link" data-act="chatNeu" style="width:1.5em">${I.stift}</button></div><h1>Nachrichten</h1></div>
            <div class="inhalt">${!meineNummer() ? '<div class="leer"><b>Keine SIM-Karte</b>Lege eine SIM-Karte ein, um Nachrichten zu senden.</div>' : l.length ? `<div class="gruppe" style="background:transparent">${l.map((c) => `<div class="reihe chatzeile" data-act="chat" data-arg="${esc(c.partner)}">
                ${Number(c.ungelesen) > 0 ? '<span class="punkt-blau"></span>' : '<span class="punkt-leer"></span>'}<div class="avatar ${c.gruppe ? 'gruppe' : ''}">${c.gruppe ? I.gruppe : initialen(kontaktVon(c.partner) ? nameVon(c.partner) : '')}</div>
                <div class="label"><div style="display:flex;justify-content:space-between"><b>${esc(nameVon(c.partner))}</b><span class="zeit">${esc(zeitKurz(c.zeit))} ›</span></div><small>${esc(c.letzte)}</small></div></div>`).join('')}</div>`
                : '<div class="leer"><b>Keine Nachrichten</b></div>'}</div>`,
    };
};

ANSICHTEN.chat = (p) => {
    const neu = !p.partner;
    const sim = S.geraet.sim;
    const imsg = S.status.wlan || (sim && (sim.unbegrenzt || sim.datenMb >= 0.1));
    let bl = '';
    if (!neu) {
        const v = p.verlauf || [];
        let letzteZeit = null;
        const teile = [];
        v.slice().reverse().forEach((n) => {
            if (!letzteZeit || n.zeit - letzteZeit > 1800) teile.push(`<div class="zeitstempel">${esc(zeitKurz(n.zeit))}${zeitKurz(n.zeit).includes(':') ? '' : ` ${zwei(new Date(n.zeit * 1000).getHours())}:${zwei(new Date(n.zeit * 1000).getMinutes())}`}</div>`);
            letzteZeit = n.zeit;
            const ich = n.von === meineNummer();
            if (n.von === 'system') { teile.push(`<div class="zeitstempel">${esc(String(n.text).replace(/\b0\d{6,}\b/g, (x) => (x === meineNummer() ? 'Du' : nameVon(x))))}</div>`); return; }
            if (!ich && istGruppe(p.partner)) teile.push(`<div class="absender">${esc(nameVon(n.von))}</div>`);
            teile.push(`<div class="blase ${ich ? 'ich' : 'du'} ${n.art === 'sms' ? 'sms' : ''}">${esc(n.text)}</div>`);
        });
        const letzte = v[0];
        if (letzte && letzte.von === meineNummer()) teile.push(`<div class="zustellung">${letzte.art === 'sms' ? 'Als SMS gesendet' : 'Zugestellt'}</div>`);
        bl = teile.reverse().join('');
    }
    return {
        html: `<div class="chat-kopf"><button class="link" data-act="zurueck"><span class="chev"></span></button>
                <div class="mitte" ${!neu && istGruppe(p.partner) ? `data-act="gruppeInfo" data-arg="${esc(p.partner)}"` : ''}>${neu ? '<b style="font-size:1.3em;font-weight:600">Neue Nachricht</b>' : `<div class="avatar ${istGruppe(p.partner) ? 'gruppe' : ''}">${istGruppe(p.partner) ? I.gruppe : initialen(kontaktVon(p.partner) ? nameVon(p.partner) : '')}</div><span>${esc(nameVon(p.partner))} ›</span>`}</div>
                ${neu ? '<button class="link" data-act="zurueck">Abbrechen</button>' : istGruppe(p.partner) ? '<span></span>' : `<button class="link" data-act="anrufen" data-arg="${esc(p.partner)}" style="justify-content:flex-end"><span style="width:1.3em;display:inline-flex">${I.telefon}</span></button>`}</div>
            ${neu ? `<div class="an-feld">An: <input id="an" placeholder="Nummer" value="${esc(p.an || '')}" list="kontaktliste"><button class="link" data-act="kontaktWaehlen" style="width:1.4em">${I.plus}</button></div>
                <datalist id="kontaktliste">${S.inhalte.kontakte.map((k) => `<option value="${esc(k.nummer)}">${esc(k.name)}</option>`).join('')}</datalist>` : ''}
            <div class="verlauf" id="verlauf">${bl}</div>
            <div class="eingabe"><input id="text" maxlength="1000" placeholder="${imsg ? 'iMessage' : 'SMS'}" autocomplete="off"><div class="senden ${imsg ? '' : 'sms'}" data-act="senden">${I.senden}</div></div>`,
        nachher(el) {
            const t = el.querySelector('#text');
            t.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); aktionen.senden(); } });
            if (neu) setTimeout(() => el.querySelector('#an').focus(), 150);
        },
    };
};

// Kontakte
ANSICHTEN.kontakte = (p) => ({ html: kontaktListe(p.suche || '', 'kontakte') });

ANSICHTEN.kontakt = (p) => {
    const k = S.inhalte.kontakte.find((x) => String(x.id) === String(p.id));
    if (!k) return { html: '<div class="leer"><b>Kontakt gelöscht</b></div>' };
    return {
        html: `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck"><span class="chev"></span>Zurück</button><button class="link" data-act="kontaktBearbeiten" data-arg="${k.id}">Bearbeiten</button></div></div>
            <div class="inhalt"><div class="kontaktkarte"><div class="avatar gross">${initialen(k.name)}</div><h2>${esc(k.name)}</h2>
                <div class="aktionen"><div class="aktion" data-act="chat" data-arg="${esc(k.nummer)}">${I.nachricht}Nachricht</div><div class="aktion" data-act="anrufen" data-arg="${esc(k.nummer)}">${I.telefon}Anrufen</div></div></div>
            <div class="gruppe"><div class="feld" data-act="anrufen" data-arg="${esc(k.nummer)}" style="cursor:pointer"><label>mobil</label><span class="wert-b">${esc(nummerHuebsch(k.nummer))}</span></div>
                ${k.notiz ? `<div class="feld"><label>Notiz</label><span>${esc(k.notiz)}</span></div>` : ''}</div>
            <div class="gruppe"><div class="reihe blau" data-act="kontaktFavorit" data-arg="${k.id}">${Number(k.favorit) === 1 ? 'Aus Favoriten entfernen' : 'Zu Favoriten hinzufügen'}</div></div>
            <div class="gruppe"><div class="reihe rot" data-act="nummerSperren" data-arg="${esc(k.nummer)}">${gesperrt(k.nummer) ? 'Anrufer nicht mehr blockieren' : 'Anrufer blockieren'}</div></div>
            <div class="gruppe"><div class="reihe rot" data-act="kontaktLoeschen" data-arg="${k.id}">Kontakt löschen</div></div></div>`,
    };
};

ANSICHTEN.kontaktForm = (p) => {
    const k = p.id ? S.inhalte.kontakte.find((x) => String(x.id) === String(p.id)) || {} : { nummer: p.nummer || '' };
    return {
        html: `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck">Abbrechen</button><span class="titel">${p.id ? 'Bearbeiten' : 'Neuer Kontakt'}</span><button class="link" data-act="kontaktSpeichern" data-arg="${p.id || ''}" style="font-weight:600">Fertig</button></div></div>
            <div class="inhalt"><div class="kontaktkarte"><div class="avatar gross">${initialen(k.name || '')}</div></div>
            <div class="gruppe"><div class="feld"><label>Name</label><input id="k-name" maxlength="60" value="${esc(k.name || '')}" placeholder="Vorname Nachname"></div>
                <div class="feld"><label>mobil</label><input id="k-nummer" maxlength="20" value="${esc(k.nummer || '')}" placeholder="Telefonnummer"></div>
                <div class="feld"><label>Notiz</label><textarea id="k-notiz" maxlength="200" rows="2">${esc(k.notiz || '')}</textarea></div></div></div>`,
    };
};

// Einstellungen
const schalter = (key, an) => `<div class="schalter ${an ? 'an' : ''}" data-act="schalter" data-arg="${key}"></div>`;
const iconQ = (farbe, icon) => `<div class="icon-q" style="background:${farbe}">${icon}</div>`;

ANSICHTEN.einstellungen = () => {
    const e = E(); const sim = S.geraet.sim;
    return {
        html: `<div class="kopf"><h1>Einstellungen</h1></div><div class="inhalt">
            <div class="gruppe"><div class="profil"><div class="avatar">${initialen(S.geraet.name)}</div><div><b>${esc(S.geraet.name)}</b><small>iFruit-Konto · Kontakte gesichert</small></div></div></div>
            <div class="gruppe">
                <div class="reihe mit-icon" data-act="schalter" data-arg="flugmodus">${iconQ('#ff9f0a', I.flugzeug)}<div class="label">Flugmodus</div>${schalter('flugmodus', e.flugmodus)}</div>
                <div class="reihe mit-icon">${iconQ('#0a84ff', I.wlan)}<div class="label">WLAN</div><span class="wert">${S.status.wlan ? 'Zuhause' : 'Nicht verbunden'}</span></div>
                <div class="reihe mit-icon" data-act="seite" data-arg="mobilfunk">${iconQ('#30d158', I.antenne)}<div class="label">Mobilfunk</div><span class="wert">${sim ? '' : 'Keine SIM'}</span><span class="pfeil"></span></div>
            </div>
            <div class="gruppe">
                <div class="reihe mit-icon" data-act="seite" data-arg="toene">${iconQ('#ff375f', I.glocke)}<div class="label">Töne</div><span class="wert">${e.lautlos ? 'Lautlos' : esc(KLINGELTOENE[(e.klingelton || 1) - 1])}</span><span class="pfeil"></span></div>
                <div class="reihe mit-icon" data-act="schalter" data-arg="nichtStoeren">${iconQ('#5e5ce6', I.mond)}<div class="label">Nicht stören</div>${schalter('nichtStoeren', e.nichtStoeren)}</div>
            </div>
            <div class="gruppe">
                <div class="reihe mit-icon" data-act="seite" data-arg="allgemein">${iconQ('#8e8e93', I.zahnrad)}<div class="label">Allgemein</div><span class="pfeil"></span></div>
                <div class="reihe mit-icon" data-act="seite" data-arg="anzeige">${iconQ('#0a84ff', I.sonne)}<div class="label">Anzeige &amp; Helligkeit</div><span class="pfeil"></span></div>
                <div class="reihe mit-icon" data-act="seite" data-arg="hintergrund">${iconQ('#32ade6', I.bild)}<div class="label">Hintergrundbild</div><span class="pfeil"></span></div>
                <div class="reihe mit-icon" data-act="seite" data-arg="code">${iconQ('#30d158', I.gesicht)}<div class="label">Face ID &amp; Code</div><span class="pfeil"></span></div>
                <div class="reihe mit-icon" data-act="seite" data-arg="batterie">${iconQ('#30d158', I.akku)}<div class="label">Batterie</div><span class="wert">${Math.floor(S.status.akku)} %</span><span class="pfeil"></span></div>
            </div>
            <div class="gruppe">
                <div class="reihe mit-icon" data-act="seite" data-arg="telefonE">${iconQ('#30d158', I.telefon)}<div class="label">Telefon</div><span class="pfeil"></span></div>
            </div></div>`,
    };
};

function unterseite(titel, html) {
    return `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck"><span class="chev"></span>Einstellungen</button><span class="titel">${esc(titel)}</span><span></span></div></div><div class="inhalt" style="padding-top:0.8em">${html}</div>`;
}

const SEITEN = {
    mobilfunk() {
        const s = S.geraet.sim;
        if (!s) return unterseite('Mobilfunk', `<div class="leer"><b>Keine SIM-Karte</b>Kaufe im iFruit Store eine SIM-Karte (Personalausweis nötig) und benutze sie im Inventar, um sie einzulegen.</div>`);
        const v = Object.entries(s.verbrauch || {}).sort((a, b) => b[1] - a[1]);
        const gesamt = v.reduce((x, [, y]) => x + y, 0);
        return unterseite('Mobilfunk', `
            <div class="gruppe">
                <div class="reihe"><div class="label">Meine Nummer</div><span class="wert">${esc(nummerHuebsch(s.nummer))}</span></div>
                <div class="reihe"><div class="label">Tarif</div><span class="wert">${esc(s.tarif)}</span></div>
                ${s.art === 'prepaid' ? `<div class="reihe"><div class="label">Guthaben</div><span class="wert">${esc(s.guthabenText)}</span></div>` : ''}
                ${s.periodeBis ? `<div class="reihe"><div class="label">${s.art === 'vertrag' ? 'Nächste Abbuchung' : 'Paket läuft bis'}</div><span class="wert">${s.aboAktiv ? esc(s.periodeBis) : '<span style="color:var(--rot)">nicht bezahlt</span>'}</span></div>` : ''}
                <div class="reihe"><div class="label">Preise</div><span class="wert">${s.minute ? `${cent(s.minute)}/Min. · ${cent(s.sms)}/SMS` : 'Flat'}</span></div>
            </div>
            <div class="gruppe-titel">Datenvolumen</div>
            <div class="gruppe"><div class="reihe" style="display:block;padding:0.8em 1em">
                <div style="display:flex;justify-content:space-between"><span>${s.unbegrenzt ? 'Unbegrenzt' : `${esc(mb(s.datenMb))} übrig`}</span><span class="wert">${s.datenBis && !s.unbegrenzt ? `bis ${esc(s.datenBis)}` : ''}</span></div>
                ${s.unbegrenzt ? '' : `<div class="balken-gross"><i style="width:${Math.min(100, (s.datenMb / 8192) * 100)}%"></i></div>`}</div></div>
            ${s.art === 'prepaid' ? `<div class="gruppe-titel">Datenpaket buchen (vom Guthaben)</div><div class="gruppe">${S.cfg.datenpakete.map((d, i) => `<div class="reihe blau" data-act="datenpaket" data-arg="${i + 1}"><div class="label">${esc(d.label)}</div><span class="wert">$ ${d.preis}</span></div>`).join('')}</div>
                <div class="gruppe-titel">Guthaben aufladen (vom Bankkonto)</div><div class="gruppe">${[5, 10, 25, 50].map((b) => `<div class="reihe blau" data-act="aufladen" data-arg="${b}"><div class="label">$ ${b} aufladen</div></div>`).join('')}</div>` : ''}
            <div class="gruppe-titel">Mobile Daten nach App</div>
            <div class="gruppe">${v.length ? v.map(([app, m]) => `<div class="reihe"><div class="label">${esc(app)}</div><span class="wert">${esc(mb(m))}</span></div>`).join('') : '<div class="reihe"><div class="label" style="color:var(--text2)">Noch keine Nutzung</div></div>'}</div>
            <div class="gruppe-fuss" style="margin-top:-1em">Gesamt: ${esc(mb(gesamt))}. Über WLAN (zu Hause) wird kein Datenvolumen verbraucht. Ohne Datenvolumen werden Nachrichten als SMS gesendet.</div>`);
    },
    toene() {
        const e = E();
        return unterseite('Töne', `<div class="gruppe"><div class="reihe" data-act="schalter" data-arg="lautlos"><div class="label">Lautlos</div>${schalter('lautlos', e.lautlos)}</div></div>
            <div class="gruppe-fuss">Lautlos: Das Handy vibriert nur – Umstehende hören keinen Klingelton.</div>
            <div class="gruppe-titel">Klingelton</div>
            <div class="gruppe">${KLINGELTOENE.map((n, i) => `<div class="reihe" data-act="klingelton" data-arg="${i + 1}"><div class="label">${esc(n)}</div>${(e.klingelton || 1) === i + 1 ? `<span class="haken">${I.haken}</span>` : ''}</div>`).join('')}</div>`);
    },
    allgemein() {
        const g = S.geraet; const s = g.sim;
        return unterseite('Allgemein', `<div class="gruppe-titel">Info</div><div class="gruppe">
                <div class="reihe"><div class="label">Name</div><span class="wert">${esc(g.name)}s ${esc(g.modell)}</span></div>
                <div class="reihe"><div class="label">Modell</div><span class="wert">${esc(g.modell)} · ${esc(g.farbe || '')}</span></div>
                <div class="reihe"><div class="label">IMEI</div><span class="wert">${esc(g.imei)}</span></div>
                <div class="reihe"><div class="label">Rufnummer</div><span class="wert">${s ? esc(nummerHuebsch(s.nummer)) : '–'}</span></div>
                <div class="reihe"><div class="label">Netzbetreiber</div><span class="wert">${s ? 'LS Mobile' : '–'}</span></div></div>
            <div class="gruppe">${s ? '<div class="reihe rot" data-act="simEntnehmen">SIM-Karte entnehmen</div>' : '<div class="reihe aus"><div class="label">Keine SIM-Karte eingelegt</div></div>'}</div>
            <div class="gruppe-fuss">Zum Einlegen eine SIM-Karte im Inventar benutzen. Zurücksetzen auf Werkseinstellungen im iFruit Store.</div>`);
    },
    anzeige() {
        const e = E();
        return unterseite('Anzeige & Helligkeit', `<div class="gruppe-titel">Erscheinungsbild</div><div class="gruppe">
                <div class="reihe" data-act="dunkel" data-arg="0"><div class="label">Hell</div>${e.dunkel === false ? `<span class="haken">${I.haken}</span>` : ''}</div>
                <div class="reihe" data-act="dunkel" data-arg="1"><div class="label">Dunkel</div>${e.dunkel !== false ? `<span class="haken">${I.haken}</span>` : ''}</div></div>
            <div class="gruppe-titel">Helligkeit</div><div class="gruppe"><div class="reihe" style="gap:0.8em"><span style="width:1em;opacity:0.5">${I.sonne}</span><input class="regler" type="range" min="20" max="100" value="${e.helligkeit || 100}" id="helligkeit"><span style="width:1.4em">${I.sonne}</span></div></div>`);
    },
    hintergrund() {
        return unterseite('Hintergrundbild', `<div class="hintergruende">${[1, 2, 3, 4, 5, 6].map((n) => `<div class="wp-${n} ${(E().hintergrund || 1) === n ? 'an' : ''}" data-act="wallpaper" data-arg="${n}"></div>`).join('')}</div>`);
    },
    code() {
        return unterseite('Face ID & Code', `<div class="gruppe"><div class="reihe"><div class="label">Face ID</div><span class="wert">${S.geraet.faceId ? 'Eingerichtet' : 'Nur Besitzer'}</span></div>
            <div class="reihe blau" data-act="codeAendern">Code ändern</div></div>
            <div class="gruppe-fuss">Face ID entsperrt nur für den Besitzer. Andere brauchen den Code. Nach 5 Fehlversuchen ist das Handy 60 Sekunden gesperrt.</div>`);
    },
    batterie() {
        const a = Math.floor(S.status.akku);
        return unterseite('Batterie', `<div class="gruppe"><div class="reihe" style="display:block;padding:0.9em 1em"><div style="display:flex;justify-content:space-between"><span>Ladezustand</span><b>${a} %</b></div>
            <div class="balken-gross"><i style="width:${a}%;background:${a <= 20 ? 'var(--rot)' : 'var(--gruen)'}"></i></div></div>
            <div class="reihe"><div class="label">Status</div><span class="wert">${S.status.laden ? 'Wird geladen' : 'Akkubetrieb'}</span></div></div>
            <div class="gruppe-fuss">Laden: mit Ladekabel im Fahrzeug (Motor an) oder zu Hause, unterwegs mit einer Powerbank. Bildschirmzeit, Telefonate und die Taschenlampe brauchen Strom. Ist der Akku leer, bist du nicht erreichbar.</div>`);
    },
    telefonE() {
        const e = E();
        return unterseite('Telefon', `<div class="gruppe"><div class="reihe"><div class="label">Meine Nummer</div><span class="wert">${meineNummer() ? esc(nummerHuebsch(meineNummer())) : '–'}</span></div></div>
            <div class="gruppe"><div class="reihe" data-act="anonymUmschalten"><div class="label">Meine Anrufer-ID senden</div>${schalter('_anonym', !e.anonym)}</div></div>
            <div class="gruppe-fuss">Aus: Deine Nummer wird bei ausgehenden Anrufen als „Unbekannt“ angezeigt.</div>`);
    },
};
ANSICHTEN.seite = (p) => ({ html: SEITEN[p.seite](), nachher(el) {
    const r = el.querySelector('#helligkeit');
    if (r) {
        r.addEventListener('input', () => { E().helligkeit = Number(r.value); hintergrund(); });
        r.addEventListener('change', () => server('einstellung', 'helligkeit', Number(r.value)));
    }
} });

// Kontrollzentrum
function kontrollzentrum(an) {
    const kz = $('#kontrollzentrum');
    if (!an) { kz.classList.remove('offen'); return; }
    const e = E(); const st = S.status; const sim = S.geraet && S.geraet.sim;
    kz.innerHTML = `<div class="kz-raster">
        <div class="kz-block">
            <div class="kz-kreis ${e.flugmodus ? 'orange' : ''}" data-act="schalter" data-arg="flugmodus">${I.flugzeug}</div>
            <div class="kz-kreis ${sim && !e.flugmodus && st.signal > 0 ? 'gruen' : ''}">${I.antenne}</div>
            <div class="kz-kreis ${st.wlan ? 'blau' : ''}">${I.wlan}</div>
            <div class="kz-kreis ${e.lautlos ? 'weiss' : ''}" data-act="schalter" data-arg="lautlos">${e.lautlos ? I.glockeAus : I.glocke}</div>
        </div>
        <div class="kz-info"><b>${sim ? esc(nummerHuebsch(sim.nummer)) : 'Keine SIM'}</b><br>${e.flugmodus ? 'Flugmodus' : sim ? (st.signal > 0 ? `LS Mobile · ${st.signal >= 3 ? '5G' : 'LTE'}` : 'Kein Netz') : 'Nur Notrufe'}<br>${st.wlan ? 'WLAN: Zuhause' : 'WLAN: nicht verbunden'}</div>
        <div class="kz-kachel lila ${e.nichtStoeren ? 'an' : ''}" data-act="schalter" data-arg="nichtStoeren">${I.mond}</div>
        <div class="kz-kachel ${S.lampe ? 'an' : ''}" data-act="lampe">${I.lampe}</div>
        <div class="kz-hell" data-act="kzHell"><i style="width:${e.helligkeit || 100}%"></i>${I.sonne}</div>
    </div>`;
    kz.classList.add('offen');
}

// ------------------------------------------------------------------ Aktionen
async function einstellung(key, wert) {
    const alt = E()[key];
    E()[key] = wert; hintergrund(); statusleiste();
    const [ok] = await server('einstellung', key, wert);
    if (!ok) { E()[key] = alt; hintergrund(); statusleiste(); }
}

async function codeEingabe(z) {
    const p = aktuell().p;
    const laenge = S.geraet.codeLaenge || 6;
    if (p.eingabe.length >= laenge) return;
    p.eingabe += z; p.wackeln = false; p.info = '';
    neuZeichnen();
    if (p.eingabe.length < laenge) return;
    const [ok, res] = await server('entsperren', p.eingabe);
    if (ok) return entsperrt(res);
    p.eingabe = ''; p.wackeln = true; p.info = res === 'einrichten' ? '' : (res || 'Falscher Code.');
    neuZeichnen();
}

async function anrufStarten(nummer) {
    nummer = String(nummer || '').replace(/[^\d+*#]/g, '');
    if (!nummer || nummer === 'Unbekannt') return;
    if (S.cfg.notruf[nummer]) return notrufBeginnen(nummer);
    const t = S.tel;
    if (t.raus || (S.anruf && S.anruf.id === -1)) return hinweis('Anruf läuft', 'Du rufst bereits an.');
    if (t.rein) return hinweis('Eingehender Anruf', 'Nimm zuerst den Anruf an oder lehne ihn ab.');
    if (t.aktiv && t.gehalten) return hinweis('Zwei Gespräche', 'Beende zuerst eines der Gespräche.');
    const [ok, res, art] = await server('anrufen', nummer);
    if (ok && res && res.id) { // Freizeichen und Anzeige kommen mit dem Status vom Server
        if (aktuelleAnsicht !== 'anruf') anrufZeigen('auf');
        return;
    }
    if (art === 'besetzt' || art === 'nicht_erreichbar') {
        S.anruf = { id: -1, nummer, status: 'raus', info: art === 'besetzt' ? 'Besetzt' : 'Nicht erreichbar' };
        anrufZeigen('auf');
        if (art === 'besetzt') freizeichen('besetzt');
        setTimeout(() => {
            if (!S.anruf || S.anruf.id !== -1) return;
            freizeichen(null);
            if (!telEtwas()) return anrufVorbei(res);
            S.anruf = anrufAbleiten(); // laufendes Gespräch bleibt
            if (aktuelleAnsicht === 'anruf') neuZeichnen(); else island();
        }, art === 'besetzt' ? 4000 : 3200);
        return;
    }
    hinweis('Anruf nicht möglich', res || 'Fehler.');
}

function anrufVorbei(grund) {
    const war = S.anruf;
    if (!war) return;
    freizeichen(null);
    S.anrufEndeName = war ? (war.notruf ? war.name : nameVon(war.nummer)) : '';
    S.anrufEndeGrund = grund || 'Anruf beendet';
    S.anruf = null;
    island();
    if (aktuelleAnsicht === 'anruf') {
        neuZeichnen();
        setTimeout(() => {
            if (aktuelleAnsicht !== 'anruf' || S.anruf) return;
            S.stapel = S.stapel.filter((x) => x.name !== 'anruf');
            if (!S.stapel.length) S.stapel = [{ name: S.entsperrt ? 'home' : 'sperre' }];
            rendern('zurueck');
        }, 1400);
    } else {
        S.stapel = S.stapel.filter((x) => x.name !== 'anruf');
    }
    if (S.entsperrt) server('aktualisieren').then(([ok, inh, g]) => { if (ok) { setzeInhalte(inh); if (g) S.geraet = g; if (['telefon', 'home'].includes(aktuelleAnsicht)) neuZeichnen(); } });
}

function notrufBeginnen(nummer) {
    const art = S.cfg.notruf[nummer];
    if (art === 'frage') oeffne('notruf', { schritt: 'frage', nummer }, 'auf');
    else oeffne('notruf', { schritt: 'text', nummer, art }, 'auf');
}

async function chatOeffnen(partner, ersetzen) {
    const verlauf = await server('verlauf', partner);
    const v = Array.isArray(verlauf[0]) ? verlauf[0] : [];
    const c = S.inhalte.chats.find((x) => x.partner === partner); if (c) c.ungelesen = 0;
    (ersetzen ? ersetze : oeffne)('chat', { partner, verlauf: v });
}

const aktionen = {
    app(k) {
        if (STORE_APP(k) && !installiert(k)) return S.downloads[k] ? null : oeffne('storeApp', { key: k }, 'auf');
        if (APP_OEFFNEN[k]) return APP_OEFFNEN[k]();
        if (k === 'karten') return kartenOeffnen();
        S.stapel.push({ name: k === 'telefon' ? 'telefon' : k, p: {} }); if (k === 'telefon') S.verpasst = 0; rendern('auf'); },
    home() { if (aktuelleAnsicht === 'home' && HOME && HOME.beenden()) return; if (S.entsperrt) heim(); else entsperrenStart(); },
    zurueck,
    kontrollzentrum() { kontrollzentrum(!$('#kontrollzentrum').classList.contains('offen')); },
    kzSchliessen() { kontrollzentrum(false); },
    kzHell() { const h = E().helligkeit >= 100 ? 50 : E().helligkeit >= 50 ? 20 : 100; einstellung('helligkeit', h); kontrollzentrum(true); },
    islandTipp() { if (S.anruf && aktuelleAnsicht !== 'anruf') anrufZeigen('auf'); },
    lampe() { S.lampe = !S.lampe; post('lampe', { an: S.lampe }); if ($('#kontrollzentrum').classList.contains('offen')) kontrollzentrum(true); if (aktuelleAnsicht === 'sperre') neuZeichnen(); },
    sperreZurueck() { ersetze('sperre', {}, 'zurueck'); },
    ziffer(z) { codeEingabe(z); },
    codeLoeschen() { const p = aktuell().p; p.eingabe = p.eingabe.slice(0, -1); neuZeichnen(); },
    notrufStart() { oeffne('notruf', { nummer: '' }, 'auf'); },
    notrufZiffer(z) { const p = aktuell().p; if (p.nummer.length < 6) p.nummer += z; neuZeichnen(); },
    notrufZurueck() { const p = aktuell().p; if (p.nummer) { p.nummer = p.nummer.slice(0, -1); neuZeichnen(); } else zurueck(); },
    notrufWaehlen() {
        const n = aktuell().p.nummer;
        if (!S.cfg.notruf[n]) return hinweis('Nur Notrufe', 'Ohne Entsperren sind nur Notrufe möglich: 110, 112 oder 911.');
        S.stapel.pop(); notrufBeginnen(n);
    },
    notrufArt(art) { const p = aktuell().p; ersetze('notruf', { schritt: 'text', nummer: p.nummer, art }); },
    notrufAbbruch() { zurueck(); },
    async notrufSenden() {
        const p = aktuell().p; const text = ($('#notruf-text') || {}).value || '';
        const [ok, msg] = await server('notruf', p.art, text);
        if (!ok) return hinweis('Notruf', msg || 'Nicht möglich.');
        S.anrufEndeName = `Notruf ${p.nummer}`; S.anrufEndeGrund = msg;
        S.stapel.pop(); S.stapel.push({ name: 'anruf', p: {} }); rendern('');
        setTimeout(() => { if (aktuelleAnsicht === 'anruf' && !S.anruf) { S.stapel.pop(); if (!S.stapel.length) S.stapel = [{ name: 'sperre' }]; rendern('zurueck'); } }, 5000);
    },
    einrichtenWeiter() { ersetze('einrichten', { schritt: 2, eingabe: '', laenge: 6 }); },
    einrichtenLaenge() { const p = aktuell().p; if (p.schritt !== 2) return; p.laenge = p.laenge === 6 ? 4 : 6; p.eingabe = ''; neuZeichnen(); },
    einrichtenLoeschen() { const p = aktuell().p; p.eingabe = (p.eingabe || '').slice(0, -1); neuZeichnen(); },
    async einrichtenZiffer(z) {
        const p = aktuell().p; p.eingabe = (p.eingabe || '') + z; p.wackeln = false; p.info = '';
        if (p.eingabe.length < p.laenge) return neuZeichnen();
        if (p.schritt === 2) return ersetze('einrichten', { schritt: 3, laenge: p.laenge, erster: p.eingabe, eingabe: '' });
        if (p.eingabe !== p.erster) return ersetze('einrichten', { schritt: 2, laenge: p.laenge, eingabe: '', wackeln: true, info: 'Die Codes stimmen nicht überein.' });
        const [ok, res] = await server('einrichten', p.eingabe);
        if (!ok) return hinweis('Einrichtung', res || 'Nicht möglich.');
        S.geraet.eingerichtet = true; S.geraet.faceId = true; S.geraet.codeLaenge = p.eingabe.length;
        entsperrt(res);
        mitteilung({ app: 'einstellungen', titel: 'Face ID', text: 'Face ID ist eingerichtet. Dein Handy entsperrt sich jetzt, wenn du es ansiehst.' });
    },
    telefonTab(t) { const p = aktuell().p; p.tab = t; if (t !== 'tasten') p.nummer = p.nummer || ''; neuZeichnen(); },
    waehlen(z) { const p = aktuell().p; p.nummer = ((p.nummer || '') + z).slice(0, 20); neuZeichnen(); },
    waehlenLoeschen() { const p = aktuell().p; p.nummer = (p.nummer || '').slice(0, -1); neuZeichnen(); },
    anrufen(n) { anrufStarten(n || aktuell().p.nummer); },
    // annehmen, ablehnen, auflegen usw.: apps/gespraech.js
    chat(partner) { chatOeffnen(partner); },
    chatNeu() { oeffne('chat', {}); },
    async kontaktWaehlen() {
        if (!S.inhalte.kontakte.length) return hinweis('Keine Kontakte', 'Lege zuerst Kontakte an.');
        const an = $('#an'); if (an) an.focus();
    },
    async senden() {
        const t = $('#text'); const text = (t.value || '').trim(); if (!text) return;
        const p = aktuell().p;
        const an = p.partner || (($('#an') || {}).value || '').replace(/[^\d+]/g, '');
        if (!an) return hinweis('Empfänger fehlt', 'Gib eine Nummer ein.');
        t.value = '';
        const [ok, n] = await server('senden', an, text);
        if (!ok) { t.value = text; return hinweis('Nicht gesendet', n || 'Nachricht konnte nicht gesendet werden.'); }
        const c = S.inhalte.chats.find((x) => x.partner === an);
        if (c) { c.letzte = text; c.zeit = n.zeit; } else S.inhalte.chats.unshift({ partner: an, letzte: text, zeit: n.zeit, ungelesen: 0 });
        S.inhalte.chats.sort((a, b) => b.zeit - a.zeit);
        if (n.art === 'imsg' && S.geraet.sim && !S.status.wlan && !S.geraet.sim.unbegrenzt) S.geraet.sim.datenMb = Math.max(0, S.geraet.sim.datenMb - 0.1);
        if (p.partner) { p.verlauf = [n, ...(p.verlauf || [])]; neuZeichnen(); setTimeout(() => $('#text') && $('#text').focus(), 30); } else chatOeffnen(an, true);
    },
    kontaktNeu(nummer) { oeffne('kontaktForm', { nummer: nummer || '' }); },
    kontaktZeigen(id) { oeffne('kontakt', { id }); },
    kontaktZeigenNummer(n) { const k = kontaktVon(n); if (k) oeffne('kontakt', { id: k.id }); else oeffne('kontaktForm', { nummer: n }); },
    kontaktBearbeiten(id) { oeffne('kontaktForm', { id }); },
    async kontaktSpeichern(id) {
        const d = { id: id ? Number(id) : undefined, name: $('#k-name').value.trim(), nummer: $('#k-nummer').value.trim(), notiz: $('#k-notiz').value.trim() || undefined };
        const alt = id && S.inhalte.kontakte.find((x) => String(x.id) === String(id)); if (alt) d.favorit = Number(alt.favorit) === 1;
        const [ok, msg] = await server('kontakt', d);
        if (!ok) return hinweis('Kontakt', msg || 'Speichern nicht möglich.');
        await neuLaden(); zurueck();
    },
    async kontaktFavorit(id) {
        const k = S.inhalte.kontakte.find((x) => String(x.id) === String(id)); if (!k) return;
        const [ok] = await server('kontakt', { id: k.id, name: k.name, nummer: k.nummer, notiz: k.notiz || undefined, favorit: Number(k.favorit) !== 1 });
        if (ok) { k.favorit = Number(k.favorit) === 1 ? 0 : 1; neuZeichnen(); }
    },
    async kontaktLoeschen(id) {
        const r = await alertBox({ titel: 'Kontakt löschen?', text: 'Der Kontakt wird aus deinem iFruit-Konto gelöscht.', knoepfe: [{ label: 'Abbrechen' }, { label: 'Löschen', rot: true }] });
        if (r.i !== 1) return;
        await server('kontakt', { id: Number(id), loeschen: true });
        await neuLaden(); zurueck();
    },
    seite(s) { oeffne('seite', { seite: s }); },
    schalter(key) { if (key === '_anonym') return; einstellung(key, !E()[key]).then(() => { if ($('#kontrollzentrum').classList.contains('offen')) kontrollzentrum(true); else neuZeichnen(); }); },
    anonymUmschalten() { einstellung('anonym', !E().anonym).then(neuZeichnen); },
    klingelton(n) { einstellung('klingelton', Number(n)).then(neuZeichnen); vorhoeren(Number(n)); },
    dunkel(v) { einstellung('dunkel', v === '1').then(neuZeichnen); },
    wallpaper(n) { einstellung('hintergrund', Number(n)).then(neuZeichnen); },
    async codeAendern() {
        const a = await alertBox({ titel: 'Alter Code', eingabe: { typ: 'password', max: 6 }, knoepfe: [{ label: 'Abbrechen' }, { label: 'Weiter' }] }); if (a.i !== 1) return;
        const n = await alertBox({ titel: 'Neuer Code', text: '4 oder 6 Ziffern', eingabe: { typ: 'password', max: 6 }, knoepfe: [{ label: 'Abbrechen' }, { label: 'Sichern' }] }); if (n.i !== 1) return;
        const [ok, msg] = await server('codeAendern', a.wert, n.wert);
        if (ok) S.geraet.codeLaenge = n.wert.length;
        hinweis(ok ? 'Code geändert' : 'Fehler', msg || '');
    },
    async datenpaket(i) {
        const d = S.cfg.datenpakete[Number(i) - 1];
        const r = await alertBox({ titel: d.label, text: `$ ${d.preis} werden vom Guthaben abgebucht.`, knoepfe: [{ label: 'Abbrechen' }, { label: 'Buchen' }] }); if (r.i !== 1) return;
        const [ok, msg, sim] = await server('datenpaket', Number(i));
        if (ok && sim) S.geraet.sim = sim;
        hinweis(ok ? 'Gebucht' : 'Nicht möglich', msg || ''); if (ok) neuZeichnen();
    },
    async aufladen(b) {
        const r = await alertBox({ titel: `$ ${b} aufladen`, text: 'Der Betrag wird von deinem Bankkonto abgebucht.', knoepfe: [{ label: 'Abbrechen' }, { label: 'Aufladen' }] }); if (r.i !== 1) return;
        const [ok, msg, sim] = await server('aufladen', Number(b));
        if (ok && sim) S.geraet.sim = sim;
        hinweis(ok ? 'Aufgeladen' : 'Nicht möglich', msg || ''); if (ok) neuZeichnen();
    },
    async simEntnehmen() {
        const r = await alertBox({ titel: 'SIM-Karte entnehmen?', text: 'Ohne SIM sind nur Notrufe möglich.', knoepfe: [{ label: 'Abbrechen' }, { label: 'Entnehmen', rot: true }] }); if (r.i !== 1) return;
        const [ok, msg] = await server('simEntnehmen');
        if (!ok) hinweis('SIM-Karte', msg || 'Nicht möglich.');
    },
};

async function neuLaden() {
    const [ok, inh, g] = await server('aktualisieren');
    if (ok) { setzeInhalte(inh); if (g) S.geraet = g; }
}

// Klicks über data-act
document.addEventListener('click', (e) => {
    const el = e.target.closest('[data-act]'); if (!el) return;
    const fn = aktionen[el.dataset.act]; if (!fn) return;
    e.stopPropagation();
    if (el.dataset.act !== 'kontrollzentrum' && el.dataset.act !== 'schalter' && el.dataset.act !== 'lampe' && el.dataset.act !== 'kzHell' && !el.closest('#kontrollzentrum')) kontrollzentrum(false);
    fn(el.dataset.arg);
});

// Kontrollzentrum: Tipp auf freie Fläche schließt
$('#kontrollzentrum').addEventListener('click', (e) => { if (e.target.id === 'kontrollzentrum') kontrollzentrum(false); });

// Suche in Kontaktlisten
document.addEventListener('input', (e) => {
    if (e.target.id !== 'suche') return;
    const p = aktuell().p; p.suche = e.target.value;
    const pos = e.target.selectionStart; neuZeichnen();
    const s = $('#suche'); if (s) { s.focus(); s.setSelectionRange(pos, pos); }
});

// Tippen: Spielsteuerung aus, solange ein Textfeld aktiv ist
document.addEventListener('focusin', (e) => { if (e.target.matches('input:not([type=range]), textarea')) post('tippen', { an: true }); });
document.addEventListener('focusout', (e) => { if (e.target.matches('input:not([type=range]), textarea')) post('tippen', { an: false }); });

// Tastatur
document.addEventListener('keydown', (e) => {
    if (!S.offen) return;
    const tippt = document.activeElement && document.activeElement.matches('input, textarea');
    if (e.key === 'Escape') {
        if (tippt) { document.activeElement.blur(); return; }
        if ($('.alert-hg')) { $('.alert-hg').remove(); return; }
        if ($('#kontrollzentrum').classList.contains('offen')) return kontrollzentrum(false);
        return post('schliessen');
    }
    if (tippt) return;
    if (e.key.toLowerCase() === 'm') return post('schliessen');
    const v = aktuelleAnsicht;
    if (TASTEN[v] && TASTEN[v](e)) return;
    if (/^[0-9]$/.test(e.key)) {
        if (v === 'code') return codeEingabe(e.key);
        if (v === 'einrichten' && aktuell().p.schritt > 1) return aktionen.einrichtenZiffer(e.key);
        if (v === 'notruf' && !aktuell().p.schritt) return aktionen.notrufZiffer(e.key);
        if (v === 'telefon' && (aktuell().p.tab || 'tasten') === 'tasten') return aktionen.waehlen(e.key);
    }
    if (e.key === 'Backspace') {
        if (v === 'code') return aktionen.codeLoeschen();
        if (v === 'telefon') return aktionen.waehlenLoeschen();
        if (v === 'notruf' && !aktuell().p.schritt) return aktionen.notrufZurueck();
    }
    if (e.key === 'Enter' && v === 'telefon' && aktuell().p.nummer) return aktionen.anrufen();
});

// ------------------------------------------------------------------ Nachrichten vom Client (Lua)
const handler = {
    oeffnen(d) {
        const neuesGeraet = !S.geraet || S.geraet.imei !== d.geraet.imei;
        S.geraet = d.geraet; S.cfg = d.config || S.cfg; S.offen = true;
        S.status.akku = d.geraet.akku; S.status.signal = d.geraet.signal; S.status.wlan = d.geraet.wlan;
        if (neuesGeraet) { karteWeg(); S.letzterStapel = null; S.mitteilungen = []; S.inhalte = { kontakte: [], chats: [], anrufe: [] }; }
        $('#handy').className = `farbe-${d.geraet.farbe || 'Schwarz'}`;
        $('#aussen').innerHTML = '';
        S.entsperrt = false;
        hintergrund(); statusleiste();
        S.stapel = [{ name: 'sperre', p: {} }];
        if (S.anruf) { S.stapel.push({ name: 'anruf', p: {} }); rendern('auf'); return; }
        rendern('auf');
        if (S.geraet.faceId) setTimeout(() => { if (aktuelleAnsicht === 'sperre' && !aktuell().p.offen) entsperrenStart(); }, 350);
    },
    schliessen() {
        if (S.entsperrt) S.letzterStapel = { imei: S.geraet.imei, stapel: S.stapel.filter((x) => x.name !== 'anruf' && x.name !== 'notruf') };
        S.offen = false; S.entsperrt = false;
        kontrollzentrum(false);
        $('#handy').classList.add('zu');
        document.querySelectorAll('.alert-hg').forEach((x) => x.remove());
        if (document.activeElement) document.activeElement.blur();
    },
    status(d) {
        Object.assign(S.status, { signal: d.signal, wlan: d.wlan, akku: d.akku, laden: d.laden, uhr: d.uhr });
        statusleiste();
        if (aktuelleAnsicht === 'sperre') { const u = $('.sperre .uhr'); if (u) u.textContent = uhrText(); }
    },
    nachricht(d) {
        const n = d.nachricht;
        const partner = istGruppe(n.an) ? n.an : n.von;
        const top = aktuell();
        if (istGruppe(n.an) && !gruppeVon(n.an)) S.inhalte.chats.unshift({ partner: n.an, gruppe: n.gruppe || 'Gruppe', letzte: '', zeit: n.zeit, ungelesen: 0 });
        if (S.offen && S.entsperrt && aktuelleAnsicht === 'chat' && top.p.partner === partner) {
            top.p.verlauf = [n, ...(top.p.verlauf || [])];
            server('verlauf', partner); neuZeichnen();
        } else {
            const c = S.inhalte.chats.find((x) => x.partner === partner);
            if (c) { c.letzte = n.text; c.zeit = n.zeit; c.ungelesen = Number(c.ungelesen || 0) + (n.von === 'system' ? 0 : 1); } else S.inhalte.chats.unshift({ partner, letzte: n.text, zeit: n.zeit, ungelesen: 1 });
            S.inhalte.chats.sort((a, b) => b.zeit - a.zeit);
            if (E().nichtStoeren || n.von === 'system') return;
            const titel = istGruppe(partner) ? `${nameVon(partner)} · ${nameVon(n.von)}` : nameVon(n.von);
            S.mitteilungen.push({ app: 'nachrichten', titel, text: n.text, zeit: 'jetzt' });
            if (!(S.offen && aktuelleAnsicht === 'sperre')) mitteilung({ app: 'nachrichten', titel, text: esc(n.text), stumm: d.stumm, ziel: () => chatOeffnen(partner) });
            if (S.offen && ['home', 'nachrichten', 'sperre'].includes(aktuelleAnsicht)) neuZeichnen();
        }
        if (!d.stumm) nachrichtenTon();
    },
    // telefon, ton, video: apps/gespraech.js
    klingeln(d) { klingelnStart(d.id, d.ton || 1, d.lautstaerke); },
    klingelnAus(d) { klingelnStop(d.id); },
    karte(d) {
        if (!karteFrame || (aktuelleAnsicht !== 'karten' && !S.navi)) return;
        karteSenden({ typ: 'position', x: d.x, y: d.y, h: d.h });
        karteSenden({ typ: 'wegpunkt', x: d.wx, y: d.wy });
    },
    lampe(d) { S.lampe = !!d.an; },
};

window.addEventListener('message', (e) => {
    const d = e.data || {};
    if (handler[d.aktion]) handler[d.aktion](d);
    if (d.aktion === 'oeffnen') $('#handy').classList.remove('zu');
});
