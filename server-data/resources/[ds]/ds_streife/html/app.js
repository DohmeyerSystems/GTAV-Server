// Streife: Scanner-Panel (vorn/hinten, letzte Treffer) und laufende Verkehrskontrolle. Treffer-Ton per WebAudio.
'use strict';

const $ = (s) => document.querySelector(s);
const esc = (v) => String(v ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const liste = (v) => (Array.isArray(v) ? v : v && typeof v === 'object' ? Object.values(v) : []);
const taste = (k) => String(k || '').replace('NUMPAD', 'NUM');

function zeile(seite, e) {
    if (!e) return `<span class="seite">${seite}</span><span class="schild leer">—</span><span class="info"><span class="modell">kein Fahrzeug</span></span>`;
    const t = e.res ? liste(e.res.treffer) : null;
    const chip = !t ? '<span class="chip">Abfrage …</span>'
        : t.length ? `<span class="chip ${esc(t[0].stufe)}" title="${esc(t.map((x) => x.text).join(', '))}">${esc(t[0].text)}${t.length > 1 ? ` +${t.length - 1}` : ''}</span>`
        : `<span class="chip ok">${e.res.register ? 'Keine Auffälligkeit' : 'Kein Eintrag'}</span>`;
    return `<span class="seite">${seite}</span><span class="schild">${esc(e.plate)}</span><span class="info"><span class="modell">${esc(e.modell)}</span>${chip}</span>`;
}

function stufeVon(e) { const t = e && e.res ? liste(e.res.treffer) : []; return t.length ? t[0].stufe : ''; }

function zeitRel(t) {
    const s = Math.max(0, Date.now() / 1000 - Number(t || 0));
    return s < 60 ? 'jetzt' : s < 3600 ? `${Math.floor(s / 60)} Min.` : `${Math.floor(s / 3600)} Std.`;
}

const mmss = (s) => `${String(Math.floor(s / 60)).padStart(2, '0')}:${String(s % 60).padStart(2, '0')}`;
let kontrolleSeit = null, kontrolleBasis = 0;

const sicht = { scanner: false, kontrolle: false, radar: false };
function panelSichtbar() { $('#panel').classList.toggle('hidden', !(sicht.scanner || sicht.kontrolle)); }

function radar(m) {
    sicht.radar = !!m.an;
    $('#radar').classList.toggle('hidden', !m.an);
    panelSichtbar();
    if (!m.an) return;
    $('#r-eigen').textContent = m.eigen ?? 0;
    for (const k of ['vorn', 'hinten']) {
        const d = m[k] || {};
        const z = $(`#r-${k}`);
        z.textContent = d.ziel ?? '--'; z.classList.toggle('leer', d.ziel == null);
        $(`#r-${k}-max`).textContent = d.max ?? '--';
        $(`#r-${k}-kz`).textContent = d.plate || '\u00a0';
    }
    const sp = $('#r-sperre');
    sp.classList.toggle('hidden', !m.sperre);
    if (m.sperre) sp.innerHTML = `Festgehalten: <b>${esc(m.sperre.plate)}</b> · <b>${esc(m.sperre.kmh)} km/h</b> (${esc(m.sperre.seite)})`;
    if (m.tasten) { $('#k-radar').textContent = taste(m.tasten.an); $('#k-fest').textContent = taste(m.tasten.festhalten); }
}

function stand(m) {
    sicht.scanner = !!m.an; sicht.kontrolle = !!m.kontrolle;
    panelSichtbar();
    $('#scanner').classList.toggle('hidden', !m.an);
    if (m.tasten) { $('#k-scanner').textContent = taste(m.tasten.scanner); $('#k-abfrage').textContent = taste(m.tasten.abfrage); $('#k-kontrolle').textContent = taste(m.tasten.kontrolle); }
    if (m.an) {
        $('#z-vorn').innerHTML = zeile('Vorn', m.vorn); $('#z-vorn').className = `zeile ${stufeVon(m.vorn)}`;
        $('#z-hinten').innerHTML = zeile('Hinten', m.hinten); $('#z-hinten').className = `zeile ${stufeVon(m.hinten)}`;
        const tr = liste(m.treffer).slice(0, 3);
        $('#treffer').innerHTML = tr.length ? `<div class="tr-kopf">Letzte Treffer</div>${tr.map((x) => `<div class="tr"><span class="p ${esc(x.stufe)}"></span><span class="kz">${esc(x.plate)}</span>
            <span class="t" title="${esc(liste(x.texte).join(', '))}">${esc(liste(x.texte).join(', '))}</span><span class="z">${esc(zeitRel(x.zeit))}</span></div>`).join('')}` : '';
    }
    $('#kontrolle').classList.toggle('hidden', !m.kontrolle);
    if (m.kontrolle) {
        $('#k-info').textContent = `${m.kontrolle.plate}${m.kontrolle.modell ? ` · ${m.kontrolle.modell}` : ''}`;
        $('#k-ende').textContent = taste(m.tasten && m.tasten.kontrolle);
        kontrolleSeit = Date.now(); kontrolleBasis = Number(m.kontrolle.seit) || 0;
        $('#k-zeit').textContent = mmss(kontrolleBasis);
    } else kontrolleSeit = null;
}

setInterval(() => { if (kontrolleSeit) $('#k-zeit').textContent = mmss(kontrolleBasis + Math.floor((Date.now() - kontrolleSeit) / 1000)); }, 1000);

// Treffer-Ton: rot = zwei hohe Doppeltöne, sonst ein kurzer Ton
let ctx;
function ton(stufe, laut) {
    if (!laut) return;
    ctx = ctx || new (window.AudioContext || window.webkitAudioContext)();
    if (ctx.state === 'suspended') ctx.resume();
    const folge = stufe === 'rot' ? [[1320, 0], [990, 0.16], [1320, 0.32], [990, 0.48]] : [[880, 0], [880, 0.14]];
    for (const [f, t0] of folge) {
        const t = ctx.currentTime + t0;
        const o = ctx.createOscillator(); o.type = 'square'; o.frequency.value = f;
        const g = ctx.createGain(); g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(laut * 0.25, t + 0.01); g.gain.linearRampToValueAtTime(0, t + 0.12);
        o.connect(g).connect(ctx.destination); o.start(t); o.stop(t + 0.13);
    }
}

window.addEventListener('message', (e) => {
    const m = e.data || {};
    if (m.aktion === 'stand') stand(m);
    else if (m.aktion === 'radar') radar(m);
    else if (m.aktion === 'alarm') {
        const s = $('#scanner');
        s.classList.remove('alarm-rot', 'alarm-orange'); void s.offsetWidth;
        s.classList.add(m.stufe === 'rot' ? 'alarm-rot' : 'alarm-orange');
        ton(m.stufe, Number(m.ton) || 0);
    }
});
