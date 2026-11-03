// Tablet (iPad) – Kern: Sperrbildschirm, Home (home.js aus ds_handy), App-Fenster mit Navigation, Kontrollzentrum,
// Dialoge und Mitteilungen. Apps registrieren sich in APPS (apps/*.js); Job-Apps kommen vom Client je nach Job.
'use strict';

const $ = (s, r = document) => r.querySelector(s);
const esc = (t) => String(t ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_tablet';
const post = (name, data = {}) => fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data) })
    .then((r) => r.json()).catch(() => null);
const liste = (x) => (Array.isArray(x) ? x : x && typeof x === 'object' ? Object.values(x) : []);
const zwei = (n) => String(n).padStart(2, '0');
const geld = (v) => `$${Math.floor(Number(v) || 0).toLocaleString('de-DE')}`;
const TAGE = ['Sonntag', 'Montag', 'Dienstag', 'Mittwoch', 'Donnerstag', 'Freitag', 'Samstag'];
const MONATE = ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'];

const S = { d: null, e: {}, offen: false, gesperrt: true, app: null, stapel: [], zeit: { h: 12, m: 0, tag: 1, monat: 0, wochentag: 1 }, wetter: null };
const APPS = {};     // [key] = { name, klasse, icon, ansicht(p) → { html, nachher(el), hell }, start?(p), extern?, badge?() }
const aktionen = {}; // data-act="name" data-arg="…" → aktionen[name](arg, element)

const SVG = (d, fill = true) => `<svg viewBox="0 0 24 24" ${fill ? 'fill="currentColor"' : 'fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"'}>${d}</svg>`;
const uhrText = () => `${zwei(S.zeit.h)}:${zwei(S.zeit.m)}`;
const datumText = () => `${TAGE[S.zeit.wochentag] || ''}, ${S.zeit.tag}. ${MONATE[(S.zeit.monat || 0) % 12]}`;

// ------------------------------------------------------------------ Einstellungen
async function einstellen(teil) {
    Object.assign(S.e, teil);
    anwenden();
    const r = await post('einstellungen', teil);
    if (r && typeof r === 'object') { S.e = r; anwenden(); }
}
function anwenden() {
    $('#wallpaper').className = `wp-${S.e.hintergrund || 1}`;
    $('#dimmer').style.opacity = String(Math.max(0, (100 - (S.e.helligkeit || 100)) / 100 * 0.75));
    $('#ipad').style.fontSize = `calc(min(1.05vw, 1.66vh) * ${(S.e.groesse || 100) / 100})`;
}

// ------------------------------------------------------------------ Dialog und Mitteilung
function dialog({ titel, text = '', knoepfe = [{ label: 'OK' }] }) {
    return new Promise((ok) => {
        const d = document.createElement('div');
        d.className = 'dialog';
        d.innerHTML = `<div class="kasten"><h3>${esc(titel)}</h3>${text ? `<p>${text}</p>` : ''}<div class="knoepfe">${knoepfe.map((k, i) => `<button data-i="${i}" style="${k.rot ? 'color:var(--rot)' : ''}">${esc(k.label)}</button>`).join('')}</div></div>`;
        $('#schirm').appendChild(d);
        d.querySelectorAll('button').forEach((b) => b.addEventListener('click', () => { d.remove(); ok(Number(b.dataset.i)); }));
    });
}
const hinweis = (titel, text) => dialog({ titel, text: esc(text || '') });
let bannerTimer = 0;
function banner(app, titel, text) {
    const a = APPS[app] || {};
    const b = $('#banner');
    b.innerHTML = `<div class="ico ${esc(a.klasse || 't-einstellungen')}">${a.icon || ''}</div><div><b>${esc(titel)}</b><span>${esc(text || '')}</span></div>`;
    b.classList.add('zeigen');
    clearTimeout(bannerTimer);
    bannerTimer = setTimeout(() => b.classList.remove('zeigen'), 3600);
}

// ------------------------------------------------------------------ Sperrbildschirm
function sperreZeigen() {
    S.gesperrt = true;
    const s = $('#sperre');
    const offen = liste(S.d && S.d.bills).length;
    s.innerHTML = `<div class="datum">${esc(datumText())}</div><div class="uhr">${uhrText()}</div>
        <div class="lw">${S.wetter && typeof wetterText === 'function' ? `<div><small>Los Santos</small><b>${esc(wetterText())}</b></div>` : ''}
            <div><small>Rechnungen</small><b>${offen ? `${offen} offen` : 'Alles bezahlt'}</b></div>
            ${S.d && S.d.character ? `<div><small>${esc(S.d.character.job.label || '')}</small><b>${S.d.character.job.onduty ? 'Im Dienst' : 'Außer Dienst'}</b></div>` : ''}</div>
        <div class="hinweis">Zum Entsperren nach oben wischen oder klicken</div>`;
    s.classList.remove('aus', 'weg');
    $('#home').classList.add('weg');
    $('#wallpaper').classList.remove('unscharf');
}
function entsperren() {
    if (!S.gesperrt) return;
    S.gesperrt = false;
    const s = $('#sperre');
    s.classList.add('weg');
    $('#home').classList.remove('weg');
    setTimeout(() => { if (!S.gesperrt) s.classList.add('aus'); }, 400);
}
(() => {
    const s = $('#sperre');
    let start = null;
    s.addEventListener('pointerdown', (e) => { start = e.clientY; });
    s.addEventListener('pointerup', (e) => { if (start !== null && (start - e.clientY > 40 || Math.abs(start - e.clientY) < 6)) entsperren(); start = null; });
})();

// ------------------------------------------------------------------ Home
let HOME = null;
const NATIV = ['profil', 'rechnungen', 'support', 'server', 'karte', 'immobilien', 'karriere', 'einstellungen', 'hud'];
const verfuegbar = () => [...NATIV.filter((k) => APPS[k]), ...liste(S.d && S.d.jobApps).map((a) => `job_${a.key}`).filter((k) => APPS[k])];
function homeInfo(k) {
    const a = APPS[k]; if (!a) return null;
    return { name: a.name, klasse: a.klasse, icon: a.icon, badge: a.badge ? a.badge() : 0 };
}
const homeStandard = () => {
    const jobs = liste(S.d && S.d.jobApps).map((a) => ({ t: 'app', k: `job_${a.key}` }));
    return { seiten: [[{ t: 'widget', w: 'uhr', g: 'klein' }, { t: 'widget', w: 'dienst', g: 'klein' }, ...jobs, { t: 'app', k: 'rechnungen' }, { t: 'app', k: 'immobilien' }, { t: 'app', k: 'support' }, { t: 'app', k: 'server' }, { t: 'app', k: 'karriere' }, { t: 'app', k: 'hud' }]],
        dock: ['profil', 'karte', 'rechnungen', 'einstellungen'].filter((k) => APPS[k]) };
};
const WIDGETS = {};  // apps/*.js füllen das
function homeAufbauen() {
    if (!HOME) {
        HOME = HomeScreen.erstellen({
            el: $('#home'), spalten: 6, zeilen: 4, dockMax: 6, dockMin: 4, layout: S.e.home || homeStandard(),
            apps: verfuegbar, info: homeInfo, widgets: WIDGETS, oeffnen: (k) => oeffneApp(k),
            speichern: (l) => einstellen({ home: l }),
            ordnerName: (a, b) => (/^job_/.test(a) || /^job_/.test(b) ? 'Arbeit' : 'Ordner'),
        });
        HOME.render();
    } else HOME.aktualisieren();
}

// ------------------------------------------------------------------ Apps öffnen, Navigation
function aktuell() { return S.stapel[S.stapel.length - 1] || { p: {} }; }
async function oeffneApp(k, p = {}) {
    const a = APPS[k]; if (!a) return;
    if (a.extern) return post('extern', { art: a.extern });
    S.app = k; S.stapel = [{ name: a.start_ansicht || k, p }];
    if (a.start) await a.start(p);
    if (S.app !== k) return;
    const f = $('#appfenster');
    f.classList.remove('aus', 'zu');
    f.style.animation = 'none'; void f.offsetWidth; f.style.animation = '';
    appRender();
}
const ANSICHTEN = {}; // [name] = (p) → { html, nachher, hell } – Unterseiten der Apps
function appRender() {
    if (!S.app) return;
    const top = aktuell();
    const fn = ANSICHTEN[top.name] || (APPS[S.app] && APPS[S.app].ansicht);
    if (!fn) return;
    const r = fn(top.p || {});
    const f = $('#appfenster');
    const scroll = [...f.querySelectorAll('.inhalt, .seitenleiste')].map((x) => x.scrollTop);
    f.className = r.hell === false || S.e.dunkel !== false ? '' : 'hell';
    f.innerHTML = `<div class="app">${r.html}</div>`;
    [...f.querySelectorAll('.inhalt, .seitenleiste')].forEach((x, i) => { if (top.behalten && scroll[i]) x.scrollTop = scroll[i]; });
    top.behalten = true;
    if (r.nachher) r.nachher(f);
}
function neuZeichnen() { appRender(); }
function oeffne(name, p = {}) { S.stapel.push({ name, p }); appRender(); }
function ersetze(name, p = {}) { S.stapel[S.stapel.length - 1] = { name, p }; appRender(); }
function zurueck() { if (S.stapel.length > 1) { S.stapel.pop(); aktuell().behalten = true; appRender(); } else heim(); }
function heim() {
    if (APPS[S.app] && APPS[S.app].schliessen) APPS[S.app].schliessen();
    const f = $('#appfenster');
    if (!S.app) { if (HOME && HOME.beenden()) return; return; }
    S.app = null; S.stapel = [];
    f.classList.add('zu');
    setTimeout(() => { if (!S.app) f.classList.add('aus'); }, 220);
    homeAufbauen();
}

// ------------------------------------------------------------------ Kontrollzentrum
function ccZeigen(an) {
    const cc = $('#cc');
    if (!an) return cc.classList.add('aus');
    const k = (id, label, icon, aktiv, breit) => `<div class="cc-kachel ${aktiv ? 'an' : ''} ${breit ? 'cc-breit' : ''}" data-act="${id}">${icon}<span>${esc(label)}</span></div>`;
    cc.innerHTML = `<div class="cc-raster" data-stopp="1">
        ${k('ccStreamer', 'Streamer-Modus', SVG('<path d="M3 5h18v12H3zM8 21h8M12 17v4"/>', false), S.e.streamer)}
        ${k('ccDunkel', S.e.dunkel === false ? 'Hell' : 'Dunkel', SVG('<path d="M20 15.3A8.5 8.5 0 0 1 8.7 4a8.5 8.5 0 1 0 11.3 11.3z"/>'), S.e.dunkel !== false)}
        <div class="cc-kachel cc-regler" data-regler="1"><i style="height:${S.e.helligkeit || 100}%"></i>${SVG('<circle cx="12" cy="12" r="4.5"/><path d="M11 1h2v3h-2zm0 19h2v3h-2zM1 11h3v2H1zm19 0h3v2h-3z"/>')}</div>
        ${k('ccSperren', 'Sperren', SVG('<path d="M7 10V7a5 5 0 0 1 10 0v3h1v11H6V10zm2 0h6V7a3 3 0 0 0-6 0z"/>'))}
        ${k('ccZu', 'Weglegen', SVG('<path d="M6 6l12 12M18 6 6 18"/>', false))}
        ${k('ccEinstellungen', 'Einstellungen', APPS.einstellungen ? APPS.einstellungen.icon : '', false, true)}</div>`;
    cc.classList.remove('aus');
    const regler = cc.querySelector('[data-regler]');
    const setzen = (e) => { const r = regler.getBoundingClientRect(); const v = Math.round(Math.max(25, Math.min(100, (1 - (e.clientY - r.top) / r.height) * 100))); regler.querySelector('i').style.height = `${v}%`; S.e.helligkeit = v; anwenden(); };
    regler.addEventListener('pointerdown', (e) => { setzen(e); regler.setPointerCapture(e.pointerId); regler.onpointermove = setzen; });
    regler.addEventListener('pointerup', () => { regler.onpointermove = null; einstellen({ helligkeit: S.e.helligkeit }); });
}
$('#cc').addEventListener('click', (e) => { if (!e.target.closest('[data-stopp]')) ccZeigen(false); });
Object.assign(aktionen, {
    cc() { ccZeigen(true); },
    home() { if (S.gesperrt) return entsperren(); if (S.app) return heim(); if (HOME) { if (!HOME.beenden()) HOME.seiteZurueck(); } },
    ccStreamer() { einstellen({ streamer: !S.e.streamer }); ccZeigen(true); if (S.app) appRender(); },
    ccDunkel() { einstellen({ dunkel: S.e.dunkel === false }); ccZeigen(true); if (S.app) appRender(); },
    ccSperren() { ccZeigen(false); heim(); sperreZeigen(); },
    ccZu() { ccZeigen(false); post('close'); },
    ccEinstellungen() { ccZeigen(false); oeffneApp('einstellungen'); },
    zurueck() { zurueck(); },
    heim() { heim(); },
});

// ------------------------------------------------------------------ Ereignisse
document.addEventListener('click', (e) => {
    const el = e.target.closest('[data-act]'); if (!el) return;
    const fn = aktionen[el.dataset.act]; if (!fn) return;
    e.stopPropagation();
    fn(el.dataset.arg, el);
});
document.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape' || !S.offen) return;
    if (document.querySelector('.dialog')) return document.querySelector('.dialog button').click();
    if (document.querySelector('.blatt')) return document.querySelector('.blatt [data-blatt="zu"]').click();
    if (!$('#cc').classList.contains('aus')) return ccZeigen(false);
    if (S.app) return zurueck();
    if (HOME && HOME.beenden()) return;
    post('close');
});

// Job-Apps, deren Oberfläche aus einer anderen Resource eingebettet wird: art → [resource, pfad]
const EINGEBETTET = { firma: ['ds_firmen', 'html/index.html'], mdt: ['ds_mdt', 'html/index.html'], admin: ['ds_admin', 'html/index.html'] };

function datenSetzen(d) {
    d.bills = liste(d.bills); d.reports = liste(d.reports); d.jobApps = liste(d.jobApps); d.keybinds = liste(d.keybinds); d.reportCategories = liste(d.reportCategories);
    if (d.character) d.character.licences = d.character.licences || {};
    S.d = d;
    for (const a of d.jobApps) {
        // Dienst-Apps (apps/dienst.js) laufen im Tablet, die übrigen öffnen vorerst ihre eigene Oberfläche
        APPS[`job_${a.key}`] = a.art === 'dienst' && typeof dienstApp === 'function' ? dienstApp(a)
            : a.art === 'werkstatt' && typeof werkstattApp === 'function' ? werkstattApp(a)
            : a.art === 'crew' && typeof crewApp === 'function' ? crewApp(a)
            : EINGEBETTET[a.art] && typeof einbettApp === 'function' ? einbettApp(a, ...EINGEBETTET[a.art])
            : { name: a.name, klasse: `t-${a.icon}`, icon: JOB_ICON[a.icon] || JOB_ICON.firma, extern: a.art };
    }
}
const JOB_ICON = {
    rettung: SVG('<path d="M9 3h6v6h6v6h-6v6H9v-6H3V9h6z"/>'), klinik: SVG('<path d="M9 3h6v6h6v6h-6v6H9v-6H3V9h6z"/>'),
    taxi: SVG('<path d="M5 11l1.5-4.5A2 2 0 0 1 8.4 5h7.2a2 2 0 0 1 1.9 1.5L19 11v6h-2v2h-2v-2H9v2H7v-2H5zm2 0h10l-1.2-3.5H8.2zm.5 2.5a1.2 1.2 0 1 0 0 2.4 1.2 1.2 0 0 0 0-2.4zm9 0a1.2 1.2 0 1 0 0 2.4 1.2 1.2 0 0 0 0-2.4zM10 2h4v2h-4z"/>'),
    autohaus: SVG('<path d="M4 15l1.6-5A2 2 0 0 1 7.5 8.6h9a2 2 0 0 1 1.9 1.4L20 15v4h-2.5v-2h-11v2H4zm2.3-1h11.4l-1.1-3.4H7.4zM7 15.5a1 1 0 1 0 0 2 1 1 0 0 0 0-2zm10 0a1 1 0 1 0 0 2 1 1 0 0 0 0-2z"/>'),
    immobilien: SVG('<path d="M12 3l9 7.5-1.3 1.5L18 10.6V20h-4.5v-5h-3v5H6v-9.4L4.3 12 3 10.5z"/>'),
    werkstatt: SVG('<path d="M21 6.5a5 5 0 0 1-6.8 4.7L7 18.4a2 2 0 0 1-2.8-2.8l7.2-7.2A5 5 0 0 1 17.5 3l-2.8 2.8.6 2.4 2.4.6z"/>'),
    mdt: SVG('<path d="M12 2 4 5v6c0 5 3.4 9.4 8 11 4.6-1.6 8-6 8-11V5zm0 4.5 1.4 2.9 3.1.4-2.3 2.2.6 3.1-2.8-1.5-2.8 1.5.6-3.1-2.3-2.2 3.1-.4z"/>'),
    firma: SVG('<path d="M4 21V5l8-3v5l8 3v11zm3-3h2v-2H7zm0-4h2v-2H7zm0-4h2V8H7zm8 8h2v-2h-2zm0-4h2v-2h-2z"/>'),
    crew: SVG('<path d="M12 2c3 0 6 2.5 6 6.5 0 2.4-1 4-2.5 5V16H8.5v-2.5C7 12.5 6 10.9 6 8.5 6 4.5 9 2 12 2zm-2.5 6a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3zm5 0a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3zM9 17h6v3H9z"/>'),
    admin: SVG('<path d="M12 2l8 3v6c0 5-3.4 9.4-8 11-4.6-1.6-8-6-8-11V5zm-1 13 6-6-1.4-1.4-4.6 4.6-2.1-2.1L7.5 11.5z"/>'),
};

window.addEventListener('message', (e) => {
    const m = e.data || {};
    if (m.quelle === 'ds_karte') return KARTE_NACHRICHT && KARTE_NACHRICHT(m);
    if (m.action === 'open') {
        datenSetzen(m.data);
        S.e = m.data.settings || {}; S.zeit = m.data.zeit || S.zeit;
        anwenden();
        S.offen = true;
        $('#ipad').classList.remove('zu');
        $('#statusleiste .sl-links #sl-datum').textContent = datumText();
        $('#sl-zeit').textContent = uhrText();
        homeAufbauen();
        if (m.app && APPS[m.app]) { entsperren(); oeffneApp(m.app, m.opts || {}); } else sperreZeigen();
        if (typeof widgetDatenLaden === 'function') widgetDatenLaden();
    } else if (m.action === 'update') {
        datenSetzen(m.data);
        if (m.data.settings) S.e = m.data.settings;
        if (S.app) appRender(); else homeAufbauen();
    } else if (m.action === 'close') {
        S.offen = false;
        ccZeigen(false);
        if (S.app) { if (APPS[S.app] && APPS[S.app].schliessen) APPS[S.app].schliessen(); S.app = null; S.stapel = []; $('#appfenster').classList.add('aus'); }
        if (HOME) HOME.beenden();
        $('#ipad').classList.add('zu');
    } else if (m.action === 'zeit') {
        S.zeit = { ...S.zeit, ...m.zeit };
        $('#sl-zeit').textContent = uhrText();
        if (S.gesperrt) { const u = $('#sperre .uhr'); if (u) u.textContent = uhrText(); }
    } else if (m.action === 'karte') {
        if (KARTE_NACHRICHT) KARTE_NACHRICHT({ intern: true, ...m });
    } else if (m.action === 'banner') banner(m.app, m.titel, m.text);
    else if (m.action === 'app' && APPS[m.app]) { ccZeigen(false); entsperren(); if (S.app) heim(); oeffneApp(m.app, m.opts || {}); }
});
let KARTE_NACHRICHT = null;
