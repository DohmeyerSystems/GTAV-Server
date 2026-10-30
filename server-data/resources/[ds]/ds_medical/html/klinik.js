// Klinik – Oberfläche: Hinweisleiste (Trage), Ultraschall (eFAST mit Schallkopf), Röntgenfilm, OP und Gips als Minispiel.
// Nutzt die Helfer aus app.js ($, esc, post, ton, ekgWert, ICON, handler, MODUS, alleZu).
'use strict';

Object.assign(ICON, {
    blut: '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 3s5 6 5 10a5 5 0 0 1-10 0c0-4 5-10 5-10z"/><path d="M10 14h4"/></svg>',
    beutel: '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="6" y="4" width="12" height="13" rx="3"/><path d="M12 17v4M9 9h6"/></svg>',
    schall: '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 4 5 18a14 14 0 0 0 14 0z"/><path d="M9 13a6 6 0 0 0 6 0"/></svg>',
    roentgen: '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="4" y="3" width="16" height="18" rx="2"/><path d="M12 6v12M8.5 9h7M8 12h8M8.5 15h7"/></svg>',
    op: '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 20 15 9l3 3L7 23"/><path d="m15 9 4-4a2 2 0 0 1 3 3l-4 4"/></svg>',
    zurueck: '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M10 6 4 12l6 6M4 12h16"/></svg>',
});

const KZONE = { kopf: 'Kopf', brust: 'Brust', bauch: 'Bauch', arm_l: 'Linker Arm', arm_r: 'Rechter Arm', bein_l: 'Linkes Bein', bein_r: 'Rechtes Bein' };
let KM = null; // aktive Klinik-Ansicht: { stop(), taste(e), runter(e), hoch(e), bewegen(e), rad(e) }

function klinikZu() {
    if (KM && KM.stop) KM.stop();
    KM = null;
    ['#us', '#roe', '#op'].forEach((s) => $(s).classList.add('aus'));
}
const alleZuApp = alleZu;
alleZu = function () { alleZuApp(); klinikZu(); };

function canvasVorbereiten(c) {
    c.width = c.clientWidth * 2; c.height = c.clientHeight * 2;
    return c.getContext('2d');
}

// ------------------------------------------------------------------ Hinweisleiste (Trage schieben)
handler.hinweis = (d) => {
    const el = $('#hinweis');
    if (!d.titel) { el.classList.add('aus'); return; }
    el.innerHTML = `<div class="kopf">${ICON[d.icon] || ICON.op}<b>${esc(d.titel)}</b></div>
        <div class="tasten">${(d.tasten || []).map((t) => `<span class="${t.rot ? 'rot' : ''}"><span class="taste">${esc(t.taste)}</span>${esc(t.label)}</span>`).join('')}</div>`;
    el.classList.remove('aus');
};

// ------------------------------------------------------------------ Ultraschall (eFAST)
const US_PUNKTE = {
    ruq: { label: 'RUQ', name: 'Rechter Oberbauch', x: 0.36, y: 0.52 },
    luq: { label: 'LUQ', name: 'Linker Oberbauch', x: 0.64, y: 0.5 },
    becken: { label: 'BECKEN', name: 'Becken', x: 0.5, y: 0.8 },
    herz: { label: 'HERZ', name: 'Subxiphoidal', x: 0.5, y: 0.42 },
    lunge_r: { label: 'LUNGE R', name: 'Lunge rechts', x: 0.37, y: 0.24 },
    lunge_l: { label: 'LUNGE L', name: 'Lunge links', x: 0.63, y: 0.24 },
};

function usBefundText(k, b) {
    if (k === 'herz') {
        const a = { normal: 'Herzaktion normal', schnell: 'Herzaktion schnell', flimmern: 'Kammerwand flimmert', schwach: 'kaum Wandbewegung', keine: 'keine Herzaktion' }[b.aktion];
        return [a + (b.erguss ? ' · Perikarderguss' : ''), b.aktion === 'normal' || b.aktion === 'schnell' ? (b.erguss ? 'pos' : 'neg') : 'pos'];
    }
    if (k.startsWith('lunge')) return [b.gleiten ? 'Lungengleiten vorhanden' : 'kein Lungengleiten', b.gleiten ? 'neg' : 'pos'];
    return [b.frei ? 'freie Flüssigkeit' : 'keine freie Flüssigkeit', b.frei ? 'pos' : 'neg'];
}

// Ultraschallbild: Sektor, Rauschen (Speckle), Organe je Punkt; q = Bildqualität 0–1, t = Zeit für Bewegung
function usBild(ctx, W, H, punkt, b, q, t, vital) {
    ctx.fillStyle = '#000'; ctx.fillRect(0, 0, W, H);
    const cx = W / 2; const cy = H * 0.04; const R = H * 0.92; const a = 0.62;
    ctx.save();
    ctx.beginPath(); ctx.moveTo(cx, cy); ctx.arc(cx, cy, R, Math.PI / 2 - a, Math.PI / 2 + a); ctx.closePath(); ctx.clip();
    ctx.fillStyle = '#0a0a0a'; ctx.fillRect(0, 0, W, H);
    const grau = (v, al = 1) => `rgba(${v},${v},${v},${al})`;
    const flaeche = (x, y, rx, ry, rot, hell) => { ctx.fillStyle = grau(hell); ctx.beginPath(); ctx.ellipse(x, y, rx, ry, rot, 0, 7); ctx.fill(); };
    const schwarz = (x, y, rx, ry, rot = 0) => flaeche(x, y, rx, ry, rot, 6);
    if (!punkt) { ctx.restore(); return; }
    if (punkt === 'ruq' || punkt === 'luq') {
        const s = punkt === 'ruq' ? -1 : 1;
        flaeche(cx + s * W * 0.12, H * 0.38, W * 0.34, H * 0.2, s * 0.35, 92);          // Leber / Milz
        flaeche(cx - s * W * 0.04, H * 0.64, W * 0.17, H * 0.09, s * -0.25, 70);        // Niere
        schwarz(cx - s * W * 0.04, H * 0.64, W * 0.07, H * 0.03, s * -0.25);             // Nierenbecken
        if (b.frei) { ctx.fillStyle = '#050505'; ctx.beginPath(); ctx.ellipse(cx, H * 0.53, W * 0.2, H * 0.025 * (b.menge || 1), s * -0.3, 0, 7); ctx.fill(); }
    } else if (punkt === 'becken') {
        flaeche(cx, H * 0.55, W * 0.32, H * 0.25, 0, 60);
        ctx.fillStyle = '#060606'; ctx.beginPath(); ctx.roundRect(cx - W * 0.13, H * 0.42, W * 0.26, H * 0.2, 40); ctx.fill(); // Blase
        if (b.frei) { schwarz(cx - W * 0.2, H * 0.66, W * 0.08, H * 0.04, 0.5); schwarz(cx + W * 0.2, H * 0.66, W * 0.08, H * 0.04, -0.5); }
    } else if (punkt === 'herz') {
        const hf = Math.max(30, vital.hf || 40) / 60;
        let k = 0;
        if (b.aktion === 'normal' || b.aktion === 'schnell') k = Math.max(0, Math.sin(t / 1000 * hf * Math.PI * 2)) * 0.14;
        else if (b.aktion === 'schwach') k = Math.max(0, Math.sin(t / 1000 * 0.7 * Math.PI * 2)) * 0.03;
        else if (b.aktion === 'flimmern') k = (Math.sin(t / 37) + Math.sin(t / 23)) * 0.015;
        flaeche(cx, H * 0.38, W * 0.3, H * 0.13, 0, 75); // Leberfenster
        if (b.erguss) { schwarz(cx, H * 0.62, W * 0.3, H * 0.2, 0); }
        flaeche(cx, H * 0.62, W * 0.26, H * 0.17, 0, 110); // Herzmuskel
        const s = 1 - k;
        schwarz(cx - W * 0.08, H * 0.56, W * 0.07 * s, H * 0.06 * s, 0.3); schwarz(cx + W * 0.08, H * 0.56, W * 0.07 * s, H * 0.06 * s, -0.3);
        schwarz(cx - W * 0.09, H * 0.7, W * 0.08 * s, H * 0.06 * s, -0.2); schwarz(cx + W * 0.09, H * 0.7, W * 0.07 * s, H * 0.05 * s, 0.2);
    } else {
        // Lunge: Rippen mit Schallschatten, Pleuralinie; „Seashore“ (Gleiten) oder starre Linien
        for (const x of [-0.24, 0.24]) {
            flaeche(cx + W * x, H * 0.24, W * 0.07, H * 0.025, 0, 170);
            ctx.fillStyle = 'rgba(0,0,0,0.92)'; ctx.fillRect(cx + W * x - W * 0.06, H * 0.26, W * 0.12, H);
        }
        const y = H * 0.33;
        for (let x = cx - W * 0.4; x < cx + W * 0.4; x += 3) {
            const v = b.gleiten ? 120 + Math.random() * 120 : 190;
            ctx.fillStyle = grau(v); ctx.fillRect(x, y, 3, 5);
        }
        if (!b.gleiten) for (let yy = y + 30; yy < H; yy += 28) { ctx.fillStyle = grau(55); ctx.fillRect(cx - W * 0.4, yy, W * 0.8, 3); }
    }
    // Speckle-Rauschen: weniger, je besser das Bild
    const n = 900 + (1 - q) * 4000;
    for (let i = 0; i < n; i++) {
        const v = Math.random() * (60 + (1 - q) * 120);
        ctx.fillStyle = grau(v, 0.35 + (1 - q) * 0.5);
        ctx.fillRect(Math.random() * W, Math.random() * H, 2, 2);
    }
    if (q < 1) { ctx.fillStyle = `rgba(0,0,0,${0.75 * (1 - q)})`; ctx.fillRect(0, 0, W, H); }
    ctx.restore();
    ctx.strokeStyle = 'rgba(255,255,255,0.25)'; ctx.lineWidth = 2;
    ctx.beginPath(); ctx.moveTo(cx, cy); ctx.arc(cx, cy, R, Math.PI / 2 - a, Math.PI / 2 + a); ctx.closePath(); ctx.stroke();
}

function ultraschall(d) {
    alleZu(); MODUS = 'klinik';
    const D = d.daten; const cfg = d.cfg;
    const S = { fertig: {}, aktiv: null, halt: 0, von: null, letzt: performance.now(), zeige: null, raf: 0, maus: { x: 0, y: 0, unten: false }, start: Date.now() };
    const el = $('#us');
    const rhythmus = { sinus: 'SINUS', tachy: 'TACHYKARDIE', vf: 'KAMMERFLIMMERN', pea: 'PEA', asystolie: 'ASYSTOLIE' }[D.vital.rhythmus] || '';
    const zeichnen = () => {
        const alle = cfg.punkte.every((k) => S.fertig[k]);
        el.innerHTML = `<div class="geraet-us">
            <div class="kopfzeile"><span class="pause"></span><div><b>Ultraschall</b><small>Sono · eFAST</small></div><span class="live">Live</span></div>
            <div class="schirm"><div class="z1"><span>SONO</span><span>NOTAUFNAHME</span><span>C5-2 · eFAST</span><span class="rechts">${new Date().toLocaleString('de-DE')}</span></div>
                <div class="z2"><canvas id="us-bild"></canvas>
                    <div class="seite"><div class="efast"><div class="t">eFAST <span>${Object.keys(S.fertig).length}/${cfg.punkte.length}</span></div>
                        ${cfg.punkte.map((k) => { const f = S.fertig[k]; const [, st] = f ? usBefundText(k, D.befund[k]) : ['', '']; return `<div class="p ${S.zeige === k ? 'an' : ''} ${f ? st : ''}" data-us="${k}"><i></i>${US_PUNKTE[k].label}<b>${f ? (st === 'pos' ? 'POS' : 'NEG') : '–'}</b></div>`; }).join('')}</div>
                        <div class="ekg"><div class="t"><span>EKG II</span><span class="${['vf', 'asystolie', 'pea'].includes(D.vital.rhythmus) ? 'alarm' : ''}">${rhythmus}</span></div><canvas id="us-ekg"></canvas><div class="hf">HF <b>${D.vital.hf || 0}</b></div></div></div></div>
                <div class="z3"><span>B</span><span>Tiefe 18 cm</span><span>Gain 51</span><span class="rechts" id="us-ort">${S.zeige ? US_PUNKTE[S.zeige].name.toUpperCase() : 'SCHALLKOPF AUFSETZEN'}</span></div></div>
            ${alle ? `<div class="plan"><div class="kopfzeile"><span class="strich"></span><div><b>Behandlungsplan</b><small>Aus diesem Befund, nach Dringlichkeit</small></div></div>
                ${D.plan.map((p, i) => `<div class="schritt ${p.prio}"><span class="nr">${p.prio === 'ok' ? '✓' : i + 1}</span><div><b>${esc(p.titel)}</b><p>${esc(p.text)}</p>${(p.material || []).map((m) => `<span class="chip">${esc(m)}</span>`).join('')}</div></div>`).join('')}</div>` : ''}
            </div>
            <div class="koerper-us"><svg viewBox="0 0 100 130" id="us-koerper"><path d="M30 6 Q50 -2 70 6 L78 30 Q82 70 76 100 Q70 124 50 126 Q30 124 24 100 Q18 70 22 30 Z" /></svg>
                ${cfg.punkte.map((k) => `<div class="ziel ${S.fertig[k] ? 'fertig' : ''}" style="left:${US_PUNKTE[k].x * 100}%;top:${US_PUNKTE[k].y * 100}%"><span>${US_PUNKTE[k].label}</span></div>`).join('')}
                <div class="sonde" id="us-sonde"></div>
                <div class="anleitung">${alle ? 'Alle Punkte geschallt. <span class="taste">Esc</span> zurück' : 'Schallkopf auf einen Punkt setzen und <b>linke Maustaste ruhig halten</b>, bis das Bild klar ist.'}</div></div>`;
        el.querySelectorAll('[data-us]').forEach((p) => p.addEventListener('click', () => { if (S.fertig[p.dataset.us]) { S.zeige = p.dataset.us; zeichnen(); } }));
        S.ctx = canvasVorbereiten($('#us-bild')); S.ekg = canvasVorbereiten($('#us-ekg'));
    };
    const naechster = (mx, my) => {
        const r = $('#us-koerper').getBoundingClientRect();
        let best = null; let bd = 1e9;
        for (const k of cfg.punkte) {
            const p = US_PUNKTE[k]; const x = r.left + p.x * r.width; const y = r.top + p.y * r.height;
            const dd = Math.hypot(mx - x, my - y);
            if (dd < bd) { bd = dd; best = k; }
        }
        return bd < r.width * 0.09 ? best : null;
    };
    const ekgPunkte = []; let tEkg = 0;
    const lauf = (t) => {
        S.raf = requestAnimationFrame(lauf);
        const dt = t - S.letzt; S.letzt = t;
        const so = $('#us-sonde'); if (so) { so.style.left = S.maus.x + 'px'; so.style.top = S.maus.y + 'px'; }
        let q = 1; let punkt = S.zeige;
        if (S.maus.unten) {
            const k = naechster(S.maus.x, S.maus.y);
            if (k && !S.fertig[k]) {
                if (S.aktiv !== k) { S.aktiv = k; S.halt = 0; S.von = { ...S.maus }; }
                if (Math.hypot(S.maus.x - S.von.x, S.maus.y - S.von.y) > 18) { S.halt = Math.max(0, S.halt - dt * 2); S.von = { ...S.maus }; } else S.halt += dt;
                q = Math.min(1, S.halt / (cfg.sekJePunkt * 1000)); punkt = k;
                const o = $('#us-ort'); if (o) o.textContent = `${US_PUNKTE[k].name.toUpperCase()} · ${Math.round(q * 100)} %`;
                if (q >= 1) { S.fertig[k] = true; S.zeige = k; S.aktiv = null; ton(880, 0.12, 0.06); zeichnen(); return; }
            }
        } else S.aktiv = null;
        if (S.ctx) usBild(S.ctx, S.ctx.canvas.width, S.ctx.canvas.height, punkt, punkt ? D.befund[punkt] : null, q, t, D.vital);
        if (S.ekg) {
            const c = S.ekg; const W = c.canvas.width; const H = c.canvas.height;
            for (let i = 0; i < Math.max(1, Math.round(dt * 0.12)); i++) { tEkg += 8; ekgPunkte.push(ekgWert(D.vital.rhythmus, D.vital.hf || (D.vital.rhythmus === 'pea' ? 38 : 0), tEkg)); if (ekgPunkte.length > W / 3) ekgPunkte.shift(); }
            c.clearRect(0, 0, W, H); c.strokeStyle = '#39e27a'; c.lineWidth = 2.5; c.beginPath();
            ekgPunkte.forEach((v, i) => { const y = H * (0.65 - v * 0.55); if (i) c.lineTo(i * 3, y); else c.moveTo(0, y); }); c.stroke();
        }
    };
    zeichnen();
    el.classList.remove('aus');
    S.raf = requestAnimationFrame(lauf);
    KM = {
        stop: () => cancelAnimationFrame(S.raf),
        taste: (e) => { if (e.key === 'Escape') { post('ultraschallZu'); } },
        bewegen: (e) => { S.maus.x = e.clientX; S.maus.y = e.clientY; },
        runter: (e) => { if (e.button === 0 && e.target.closest('.koerper-us')) S.maus.unten = true; },
        hoch: () => { S.maus.unten = false; },
    };
}

// ------------------------------------------------------------------ Röntgen
function knochen(ctx, pts, breite) {
    ctx.lineCap = 'round'; ctx.lineJoin = 'round';
    ctx.strokeStyle = 'rgba(214,226,240,0.85)'; ctx.lineWidth = breite; ctx.shadowColor = 'rgba(190,215,255,0.6)'; ctx.shadowBlur = breite * 0.6;
    ctx.beginPath(); pts.forEach(([x, y], i) => (i ? ctx.lineTo(x, y) : ctx.moveTo(x, y))); ctx.stroke();
    ctx.shadowBlur = 0; ctx.strokeStyle = 'rgba(120,135,155,0.55)'; ctx.lineWidth = breite * 0.4;
    ctx.beginPath(); pts.forEach(([x, y], i) => (i ? ctx.lineTo(x, y) : ctx.moveTo(x, y))); ctx.stroke();
}

function roentgenZeichnen(ctx, W, H, zone, funde) {
    ctx.fillStyle = '#05070b'; ctx.fillRect(0, 0, W, H);
    const g = ctx.createRadialGradient(W / 2, H / 2, 10, W / 2, H / 2, W * 0.7); g.addColorStop(0, 'rgba(60,80,110,0.35)'); g.addColorStop(1, 'rgba(0,0,0,0)');
    ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
    const X = (v) => v * W; const Y = (v) => v * H;
    let achse = [[X(0.5), Y(0.1)], [X(0.5), Y(0.9)]]; let breite = W * 0.07;
    if (zone === 'kopf') {
        ctx.strokeStyle = 'rgba(214,226,240,0.8)'; ctx.lineWidth = W * 0.035; ctx.shadowColor = 'rgba(190,215,255,0.6)'; ctx.shadowBlur = 20;
        ctx.beginPath(); ctx.ellipse(X(0.5), Y(0.4), X(0.3), Y(0.3), 0, 0, 7); ctx.stroke();
        ctx.beginPath(); ctx.ellipse(X(0.5), Y(0.72), X(0.18), Y(0.12), 0, 0.1, Math.PI - 0.1); ctx.stroke();
        ctx.shadowBlur = 0; ctx.fillStyle = 'rgba(0,0,0,0.75)';
        ctx.beginPath(); ctx.ellipse(X(0.4), Y(0.5), X(0.07), Y(0.05), 0, 0, 7); ctx.fill(); ctx.beginPath(); ctx.ellipse(X(0.6), Y(0.5), X(0.07), Y(0.05), 0, 0, 7); ctx.fill();
        achse = [[X(0.3), Y(0.3)], [X(0.7), Y(0.3)]]; breite = W * 0.035;
    } else if (zone === 'brust') {
        for (let i = 0; i < 9; i++) knochen(ctx, [[X(0.5), Y(0.18 + i * 0.075)], [X(0.22), Y(0.24 + i * 0.075)], [X(0.16), Y(0.34 + i * 0.075)]], W * 0.022);
        for (let i = 0; i < 9; i++) knochen(ctx, [[X(0.5), Y(0.18 + i * 0.075)], [X(0.78), Y(0.24 + i * 0.075)], [X(0.84), Y(0.34 + i * 0.075)]], W * 0.022);
        knochen(ctx, [[X(0.2), Y(0.13)], [X(0.46), Y(0.16)]], W * 0.028); knochen(ctx, [[X(0.8), Y(0.13)], [X(0.54), Y(0.16)]], W * 0.028);
        for (let i = 0; i < 11; i++) { ctx.fillStyle = 'rgba(214,226,240,0.7)'; ctx.fillRect(X(0.47), Y(0.12 + i * 0.075), X(0.06), Y(0.055)); }
        ctx.fillStyle = 'rgba(200,215,235,0.12)'; ctx.beginPath(); ctx.ellipse(X(0.56), Y(0.62), X(0.15), Y(0.13), 0.3, 0, 7); ctx.fill();
        achse = [[X(0.2), Y(0.5)], [X(0.8), Y(0.5)]]; breite = W * 0.03;
    } else if (zone === 'bauch') {
        for (let i = 0; i < 5; i++) { ctx.fillStyle = 'rgba(214,226,240,0.72)'; ctx.fillRect(X(0.45), Y(0.08 + i * 0.1), X(0.1), Y(0.08)); }
        knochen(ctx, [[X(0.45), Y(0.62)], [X(0.25), Y(0.55)], [X(0.15), Y(0.68)], [X(0.3), Y(0.82)], [X(0.45), Y(0.86)]], W * 0.04);
        knochen(ctx, [[X(0.55), Y(0.62)], [X(0.75), Y(0.55)], [X(0.85), Y(0.68)], [X(0.7), Y(0.82)], [X(0.55), Y(0.86)]], W * 0.04);
        ctx.fillStyle = 'rgba(214,226,240,0.75)'; ctx.beginPath(); ctx.arc(X(0.27), Y(0.9), X(0.05), 0, 7); ctx.fill(); ctx.beginPath(); ctx.arc(X(0.73), Y(0.9), X(0.05), 0, 7); ctx.fill();
        achse = [[X(0.5), Y(0.1)], [X(0.5), Y(0.55)]]; breite = W * 0.1;
    } else if (zone.startsWith('arm')) {
        knochen(ctx, [[X(0.5), Y(0.05)], [X(0.5), Y(0.48)]], W * 0.075);
        knochen(ctx, [[X(0.46), Y(0.52)], [X(0.43), Y(0.95)]], W * 0.045); knochen(ctx, [[X(0.56), Y(0.52)], [X(0.58), Y(0.95)]], W * 0.04);
        achse = [[X(0.5), Y(0.05)], [X(0.5), Y(0.48)]];
    } else {
        knochen(ctx, [[X(0.5), Y(0.03)], [X(0.52), Y(0.46)]], W * 0.09);
        ctx.fillStyle = 'rgba(214,226,240,0.7)'; ctx.beginPath(); ctx.ellipse(X(0.52), Y(0.5), X(0.05), Y(0.03), 0, 0, 7); ctx.fill();
        knochen(ctx, [[X(0.5), Y(0.54)], [X(0.49), Y(0.97)]], W * 0.07); knochen(ctx, [[X(0.6), Y(0.56)], [X(0.61), Y(0.96)]], W * 0.03);
        achse = [[X(0.5), Y(0.03)], [X(0.52), Y(0.46)]];
    }
    for (const f of funde) {
        const [[ax, ay], [bx, by]] = achse;
        const t = f.lage.y; const px = ax + (bx - ax) * t; const py = ay + (by - ay) * t;
        if (f.art === 'bruch') {
            const nx = -(by - ay); const ny = bx - ax; const n = Math.hypot(nx, ny) || 1; const ux = nx / n; const uy = ny / n;
            ctx.strokeStyle = '#05070b'; ctx.lineWidth = 4 + f.stufe * 2; ctx.beginPath();
            for (let i = -4; i <= 4; i++) { const s = i / 4 * breite * 0.75; ctx.lineTo(px + ux * s + (i % 2) * 6, py + uy * s + (i % 2 ? 7 : -7)); }
            ctx.stroke();
            if (f.stufe >= 3 && !f.gips) { ctx.strokeStyle = 'rgba(214,226,240,0.5)'; ctx.lineWidth = breite * 0.6; ctx.beginPath(); ctx.moveTo(px + 14, py + 10); ctx.lineTo(px + 26, py + 60); ctx.stroke(); }
        } else {
            const x = X(f.lage.x); const y = Y(f.lage.y);
            ctx.save(); ctx.translate(x, y); ctx.rotate(f.lage.w / 30);
            ctx.shadowColor = '#fff'; ctx.shadowBlur = 25; ctx.fillStyle = '#fbfdff';
            ctx.beginPath(); ctx.ellipse(0, 0, 9, 16, 0, 0, 7); ctx.fill();
            ctx.shadowBlur = 0; for (let i = 0; i < 5; i++) { ctx.fillRect(Math.sin(i * 2.3) * 26, Math.cos(i * 1.7) * 26, 4, 4); }
            ctx.restore();
        }
        if (f.gips) { ctx.fillStyle = 'rgba(190,200,215,0.18)'; ctx.fillRect(0, py - H * 0.18, W, H * 0.36); }
    }
}

function roentgen(d) {
    alleZu(); MODUS = 'klinik';
    const D = d.daten; const el = $('#roe');
    const text = D.funde.length ? D.funde.map((f) => (f.art === 'bruch' ? `Fraktur${f.stufe >= 3 ? ', disloziert' : ''}${f.gips ? ' (Gips)' : ''}` : 'Metalldichter Fremdkörper (Projektil)')).join(' · ') : 'Kein Frakturnachweis, kein Fremdkörper';
    el.innerHTML = `<div class="film"><div class="kopfzeile"><b>${esc(D.name)}</b><span>${esc(KZONE[D.zone])} · a.-p.</span><span>${esc(D.zeit)}</span></div>
        <canvas id="roe-bild"></canvas><div class="befund"><span>Befund</span>${esc(text)}</div>
        <div class="fuss"><span class="rechts"><span class="taste">Esc</span> schließen</span></div></div>`;
    el.classList.remove('aus');
    const ctx = canvasVorbereiten($('#roe-bild'));
    roentgenZeichnen(ctx, ctx.canvas.width, ctx.canvas.height, D.zone, D.funde);
    KM = { taste: (e) => { if (e.key === 'Escape' || e.key === 'Enter') post('roentgenZu'); } };
}

// ------------------------------------------------------------------ OP und Gips
const WERKZEUG = {
    sonde: { label: 'Sonde', icon: '<path d="M5 19 17 7M17 7l2-2"/>' },
    jod: { label: 'Jod-Tupfer', icon: '<path d="M6 18 15 9"/><circle cx="17" cy="7" r="3"/>' },
    skalpell: { label: 'Skalpell', icon: '<path d="M4 20 14 10l3 3-8 7z"/><path d="m14 10 5-5"/>' },
    sauger: { label: 'Sauger', icon: '<path d="M5 19 13 11M13 11c2-2 5-3 6-6"/><path d="M5 19h3"/>' },
    pinzette: { label: 'Pinzette', icon: '<path d="M8 4l3 16M16 4l-3 16"/>' },
    tupfer: { label: 'Tupfer', icon: '<rect x="5" y="5" width="14" height="14" rx="2"/><path d="M5 12h14M12 5v14"/>' },
    naht: { label: 'Nahtset', icon: '<path d="M4 12h16"/><path d="M7 8l2 8M12 8l2 8M17 8l2 8"/>' },
    verband: { label: 'Verband', icon: '<rect x="4" y="9" width="16" height="7" rx="3" transform="rotate(-30 12 12)"/>' },
    hand: { label: 'Reponieren', icon: '<path d="M7 11V6a1.5 1.5 0 0 1 3 0v4M10 10V4.5a1.5 1.5 0 0 1 3 0V10M13 10V5.5a1.5 1.5 0 0 1 3 0V12M16 11a1.5 1.5 0 0 1 3 0v3a6 6 0 0 1-6 6h-1a6 6 0 0 1-5-3l-2-4a1.5 1.5 0 0 1 2.5-1.5L9 13"/>' },
    watte: { label: 'Polsterung', icon: '<path d="M5 15c0-3 3-4 4-4 0-3 3-5 6-3 2-1 5 1 4 4 2 1 1 5-2 5H8c-2 0-3-1-3-2z"/>' },
    gips: { label: 'Gipsbinde', icon: '<circle cx="12" cy="12" r="7"/><circle cx="12" cy="12" r="2.5"/>' },
};
const ABLAUF = {
    projektil: [['sonde', 'Projektil orten'], ['jod', 'Desinfizieren'], ['skalpell', 'Einschneiden'], ['sauger', 'Absaugen'], ['pinzette', 'Projektil entfernen'], ['tupfer', 'Blutung stillen'], ['naht', 'Wunde nähen'], ['verband', 'Verband anlegen']],
    durchschuss: [['sonde', 'Wundkanal prüfen'], ['jod', 'Desinfizieren'], ['sauger', 'Absaugen'], ['tupfer', 'Blutung stillen'], ['naht', 'Wunde nähen'], ['verband', 'Verband anlegen']],
    wunde: [['jod', 'Desinfizieren'], ['sauger', 'Wunde säubern'], ['tupfer', 'Blutung stillen'], ['naht', 'Wunde nähen'], ['verband', 'Verband anlegen']],
    gips: [['hand', 'Bruch reponieren'], ['watte', 'Polstern'], ['gips', 'Gips wickeln'], ['hand', 'Aushärten lassen']],
};
const ANLEITUNG = {
    'sonde:Projektil orten': 'Projektil orten: Sonde mit gedrückter Maustaste über die Haut führen – der Ton wird höher, je näher du kommst. Am Fundort 1 s ruhig halten. X zeigt das Röntgenbild.',
    'sonde:Wundkanal prüfen': 'Wundkanal prüfen: Sonde in den Einschuss halten (gedrückt, 1 s ruhig).',
    jod: 'Desinfizieren: mit gedrückter Maustaste das ganze OP-Feld einfärben.',
    skalpell: 'Einschneiden: am Anfang der gestrichelten Linie ansetzen und sauber bis zum Ende ziehen.',
    sauger: 'Absaugen: Blutlachen mit gedrückter Maustaste wegsaugen, bis das Feld frei ist.',
    pinzette: 'Projektil greifen und langsam aus dem Schnitt ziehen – zu schnell, und es rutscht weg.',
    tupfer: 'Blutung stillen: jede Blutungsstelle mit dem Tupfer drücken (gedrückt halten).',
    naht: 'Nähen: Einstichpunkte der Reihe nach anklicken.',
    verband: 'Verband: mit gedrückter Maustaste die Wunde vollständig abdecken.',
    'hand:Bruch reponieren': 'Reponieren: Bruchstück greifen und an den Knochen anlegen. Mausrad dreht.',
    watte: 'Polstern: die Extremität mit gedrückter Maustaste vollständig polstern.',
    gips: 'Gips wickeln: mit gedrückter Maustaste Kreise um die Extremität ziehen.',
    'hand:Aushärten lassen': 'Aushärten: nichts anfassen, bis der Gips fest ist.',
};

function op(d) {
    alleZu(); MODUS = 'klinik';
    const D = d.daten; const cfg = d.cfg; const art = D.art;
    const schritte = ABLAUF[art] || ABLAUF.wunde;
    const el = $('#op');
    el.innerHTML = `<div class="monitor"><canvas id="op-ekg"></canvas>
            <div class="wert"><label>HF</label><b id="op-hf" class="gruen">–</b><small>bpm</small></div>
            <div class="wert"><label>SpO₂</label><b id="op-spo2" class="blau">–</b><small>%</small></div>
            <div class="wert"><label>NIBP</label><b id="op-rr" class="gelb">–</b><small>mmHg</small></div>
            <div class="wert"><label>Blutverlust</label><b id="op-ml" class="rot">0</b><small>ml</small></div></div>
        <canvas id="op-feld"></canvas>
        <div class="ablauf"><div class="t">${art === 'gips' ? 'Gips' : 'Ablauf'}</div><div id="op-schritte"></div></div>
        <div class="text" id="op-text"></div>
        <div class="werkzeuge" id="op-werkzeuge"></div>
        <div class="abbruch"><span class="taste">Esc</span> 2× abbrechen</div>`;
    el.classList.remove('aus');
    const ctx = canvasVorbereiten($('#op-feld')); const ekg = canvasVorbereiten($('#op-ekg'));
    const W = ctx.canvas.width; const H = ctx.canvas.height; const sk = W / innerWidth;
    const cx = W / 2; const cy = H * 0.53; const rx = W * 0.2; const ry = H * 0.27;
    const S = { schritt: 0, ml: 0, werkzeug: schritte[0][0], maus: { x: 0, y: 0, unten: false, vx: 0, vy: 0 }, lachen: [], blutet: D.blutet, film: false,
        raf: 0, letzt: performance.now(), meldung: '', meldungBis: 0, ende: false, esc: 0, zellen: new Set(), fortschritt: 0, punkte: [], greift: false, start: Date.now() };
    // feste Geometrie: Fundort, Schnittlinie, Naht-Punkte
    const ziel = { x: cx + (D.lage.x - 0.5) * rx * 1.1, y: cy + (D.lage.y - 0.5) * ry * 1.1 };
    const wunde = { x: cx, y: cy };
    const schnitt = { ax: cx - rx * 0.42, ay: cy + ry * 0.06, bx: cx + rx * 0.42, by: cy - ry * 0.06 };
    const knochenOff = { x: 40 + D.stufe * 18, y: 26 + D.stufe * 10, w: 0.28 + D.stufe * 0.06 };
    const meldung = (t, ms = 2500) => { S.meldung = t; S.meldungBis = performance.now() + ms; };
    const blut = (ml) => { S.ml += ml; };
    const aktuell = () => schritte[S.schritt];

    const leisteZeichnen = () => {
        $('#op-schritte').innerHTML = schritte.map(([, l], i) => `<div class="${i < S.schritt ? 'fertig' : i === S.schritt ? 'an' : ''}"><i></i>${esc(l)}</div>`).join('');
        const benutzt = [...new Set(schritte.map(([w]) => w))];
        const alle = art === 'gips' ? benutzt : ['sonde', 'jod', 'skalpell', 'sauger', 'pinzette', 'tupfer', 'naht', 'verband'];
        $('#op-werkzeuge').innerHTML = alle.map((w, i) => `<button data-w="${w}" class="${S.werkzeug === w ? 'an' : ''}"><span class="nr">${i + 1}</span><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${WERKZEUG[w].icon}</svg>${esc(WERKZEUG[w].label)}</button>`).join('')
            + (art !== 'gips' ? `<button data-w="film" class="${S.film ? 'an' : ''}"><span class="nr">X</span><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><rect x="4" y="3" width="16" height="18" rx="2"/><path d="M12 6v12M8.5 9h7M8 12h8"/></svg>Röntgenbild</button>` : '');
        $('#op-werkzeuge').querySelectorAll('[data-w]').forEach((b) => b.addEventListener('click', () => waehle(b.dataset.w)));
        const a = aktuell(); $('#op-text').textContent = a ? (ANLEITUNG[`${a[0]}:${a[1]}`] || ANLEITUNG[a[0]] || a[1]) : '';
        S.werkzeugListe = alle;
    };
    const waehle = (w) => {
        if (w === 'film') { if (!D.geroentgt) meldung('Kein Röntgenbild – Patient wurde nicht geröntgt.'); else S.film = !S.film; leisteZeichnen(); return; }
        S.werkzeug = w; leisteZeichnen();
    };
    const weiter = () => {
        S.schritt++; S.zellen = new Set(); S.fortschritt = 0; S.punkte = []; S.greift = false; S.loslassen = S.maus.unten;
        ton(760, 0.1, 0.06);
        const a = aktuell();
        if (!a) return fertig(true);
        if (a[0] === 'sauger') for (let i = 0; i < 4; i++) S.lachen.push({ x: wunde.x + (Math.random() - 0.5) * rx * 0.7, y: wunde.y + (Math.random() - 0.5) * ry * 0.4, r: 26 + Math.random() * 24 });
        if (a[0] === 'tupfer') for (let i = 0; i < 3; i++) S.punkte.push({ x: schnitt.ax + (schnitt.bx - schnitt.ax) * (0.25 + i * 0.25), y: schnitt.ay + (schnitt.by - schnitt.ay) * (0.25 + i * 0.25) + (i % 2 ? 10 : -10), h: 0, zu: false });
        if (a[0] === 'naht') for (let i = 0; i < 10; i++) { const t = 0.1 + Math.floor(i / 2) * 0.2; S.punkte.push({ x: schnitt.ax + (schnitt.bx - schnitt.ax) * t, y: schnitt.ay + (schnitt.by - schnitt.ay) * t + (i % 2 ? 22 : -22), zu: false }); }
        if (art === 'gips' && S.schritt === 3) S.fortschritt = 0;
        leisteZeichnen();
    };
    const fertig = (erfolg) => {
        if (S.ende) return; S.ende = true;
        cancelAnimationFrame(S.raf);
        post('opFertig', { erfolg, blutverlust: Math.round(S.ml) });
    };
    // Abdeckung (Desinfektion, Polster, Verband): Raster im Feld
    const decken = (fx, fy, fw, fh, pinsel) => {
        const n = 14; let gesamt = 0;
        for (let i = 0; i < n; i++) for (let j = 0; j < n; j++) {
            const x = fx + (i + 0.5) / n * fw; const y = fy + (j + 0.5) / n * fh;
            if (S.maus.unten && Math.hypot(S.maus.x - x, S.maus.y - y) < pinsel) S.zellen.add(i * n + j);
            gesamt++;
        }
        return S.zellen.size / gesamt;
    };
    const feldR = { x: cx - rx * 0.75, y: cy - ry * 0.55, w: rx * 1.5, h: ry * 1.1 };
    let letzterTon = 0; let ekgT = 0; const ekgP = [];

    const logik = (dt, t) => {
        const a = aktuell(); if (!a) return;
        const [w, l] = a;
        // Blutung: offenes Wundgebiet, Lachen wachsen nach
        const offenGebiet = art !== 'gips' && (S.schritt >= schritte.findIndex(([x]) => x === 'sauger')) && !['naht', 'verband'].includes(w);
        if (offenGebiet || (S.blutet && art !== 'gips' && w !== 'verband')) {
            S.ml += cfg.blutungMl * (S.lachen.length ? 0.25 + S.lachen.length * 0.2 : 0.12) * dt / 1000;
            if (offenGebiet && Math.random() < dt / 2600 && S.lachen.length < 6) S.lachen.push({ x: wunde.x + (Math.random() - 0.5) * rx * 0.7, y: wunde.y + (Math.random() - 0.5) * ry * 0.4, r: 10 });
            S.lachen.forEach((p) => { p.r = Math.min(60, p.r + dt * 0.004); });
        }
        if (D.vital.blut >= 15 && D.vital.blut - S.ml / 50 < 15) { meldung('Der Patient dekompensiert!', 4000); return fertig(false); }
        if (S.loslassen) return; // nach jedem Schritt erst die Maustaste loslassen
        if (!S.maus.unten && w !== 'hand') { if (w === 'sonde') S.fortschritt = 0; return; }
        if (w !== S.werkzeug) { if (S.maus.unten && !S.falsch) { S.falsch = true; meldung(`Falsches Instrument – jetzt: ${WERKZEUG[w].label}`); blut(20); } return; }
        S.falsch = false;
        const m = S.maus;
        if (w === 'sonde') {
            const dd = Math.hypot(m.x - (art === 'projektil' ? ziel.x : wunde.x), m.y - (art === 'projektil' ? ziel.y : wunde.y));
            const nah = Math.max(0, 1 - dd / (rx * 0.9));
            if (t - letzterTon > 520 - nah * 420) { ton(300 + nah * 900, 0.05, 0.05); letzterTon = t; }
            if (dd < 16 * sk && Math.hypot(m.vx, m.vy) < 3) { S.fortschritt += dt; if (S.fortschritt > 1000) { meldung(art === 'projektil' ? 'Projektil getastet.' : 'Wundkanal frei.'); weiter(); } } else S.fortschritt = 0;
        } else if (w === 'jod' || w === 'verband') {
            const r = w === 'verband' ? { x: schnitt.ax - 30, y: cy - ry * 0.25, w: (schnitt.bx - schnitt.ax) + 60, h: ry * 0.5 } : feldR;
            if (decken(r.x, r.y, r.w, r.h, (w === 'verband' ? 46 : 34) * sk) > 0.86) weiter();
        } else if (w === 'skalpell') {
            const dx = schnitt.bx - schnitt.ax; const dy = schnitt.by - schnitt.ay; const len = Math.hypot(dx, dy);
            const tt = ((m.x - schnitt.ax) * dx + (m.y - schnitt.ay) * dy) / (len * len);
            const abw = Math.abs((m.x - schnitt.ax) * dy - (m.y - schnitt.ay) * dx) / len;
            if (!S.greift) { if (tt < 0.08 && abw < 18 * sk) { S.greift = true; S.fortschritt = 0; } return; }
            if (abw > 20 * sk) { S.greift = false; S.fortschritt = 0; blut(70); meldung('Abgerutscht – neu ansetzen.'); ton(180, 0.15, 0.08, 'square'); return; }
            S.fortschritt = Math.max(S.fortschritt, tt);
            if (S.fortschritt >= 0.95) { S.geschnitten = true; weiter(); }
        } else if (w === 'sauger') {
            S.lachen.forEach((p) => { if (Math.hypot(m.x - p.x, m.y - p.y) < p.r + 10) p.r -= dt * 0.06; });
            S.lachen = S.lachen.filter((p) => p.r > 6);
            S.fortschritt += dt;
            if (!S.lachen.length && S.fortschritt > 2500) weiter();
        } else if (w === 'pinzette') {
            const pz = S.pz || (S.pz = { x: ziel.x, y: ziel.y });
            if (!S.greift) { if (Math.hypot(m.x - pz.x, m.y - pz.y) < 18 * sk) { S.greift = true; ton(500, 0.05, 0.05); } return; }
            if (Math.hypot(m.vx, m.vy) > 9 * sk) { S.greift = false; S.pz = null; blut(60); meldung('Abgerutscht – das Projektil ist zurückgefallen.'); ton(180, 0.15, 0.08, 'square'); return; }
            pz.x = m.x; pz.y = m.y;
            if (Math.hypot(pz.x - ziel.x, pz.y - ziel.y) > rx * 0.65) { S.raus = true; meldung('Projektil entfernt.'); weiter(); }
        } else if (w === 'tupfer') {
            const p = S.punkte.find((q) => !q.zu && Math.hypot(m.x - q.x, m.y - q.y) < 22 * sk);
            if (p) { p.h += dt; if (p.h > 1300) { p.zu = true; ton(640, 0.06, 0.05); S.lachen.splice(0, 2); } }
            if (S.punkte.every((q) => q.zu)) { S.blutet = false; S.lachen = []; weiter(); }
        }
    };
    const klick = () => {
        const a = aktuell(); if (!a || a[0] !== S.werkzeug) return;
        if (a[0] === 'naht') {
            const i = S.punkte.findIndex((q) => !q.zu); const p = S.punkte[i];
            if (p && Math.hypot(S.maus.x - p.x, S.maus.y - p.y) < 16 * sk) { p.zu = true; ton(700 + i * 30, 0.04, 0.05); if (i === S.punkte.length - 1) weiter(); }
            else { blut(10); meldung('Daneben – der nächste Einstich ist markiert.'); }
        }
    };
    // Gips: Reposition (Bruchstück ziehen + drehen), Polster, Wickeln (Kreise), Aushärten (stillhalten)
    const gipsLogik = (dt) => {
        const a = aktuell(); if (!a) return;
        const m = S.maus;
        if (S.schritt === 0) {
            if (S.werkzeug !== 'hand') return;
            const fx = cx + knochenOff.x * sk; const fy = cy + 70 * sk + knochenOff.y * sk;
            if (m.unten && !S.greift && Math.hypot(m.x - fx, m.y - fy) < 60 * sk) { S.greift = true; S.gv = { x: m.x, y: m.y, ox: knochenOff.x, oy: knochenOff.y }; }
            if (!m.unten) S.greift = false;
            if (S.greift) { knochenOff.x = S.gv.ox + (m.x - S.gv.x) / sk; knochenOff.y = S.gv.oy + (m.y - S.gv.y) / sk; }
            if (!m.unten && Math.abs(knochenOff.x) < 7 && Math.abs(knochenOff.y) < 7 && Math.abs(knochenOff.w) < 0.06) { meldung('Achse stimmt.'); weiter(); }
        } else if (S.schritt === 1) {
            if (S.werkzeug === 'watte' && decken(cx - 70 * sk, cy - ry * 0.9, 140 * sk, ry * 1.8, 40 * sk) > 0.85) weiter();
        } else if (S.schritt === 2) {
            if (S.werkzeug !== 'gips' || !m.unten) { S.wa = null; return; }
            const w = Math.atan2(m.y - cy, m.x - cx);
            if (S.wa != null) { let d = w - S.wa; if (d > Math.PI) d -= 2 * Math.PI; if (d < -Math.PI) d += 2 * Math.PI; S.fortschritt += Math.abs(d); }
            S.wa = w;
            if (S.fortschritt > Math.PI * 2 * 5) weiter();
        } else {
            S.fortschritt += dt;
            if (m.unten) { S.fortschritt = Math.max(0, S.fortschritt - 1500); meldung('Nicht bewegen – der Gips ist noch weich.'); }
            if (S.fortschritt > 7000) fertig(true);
        }
    };

    const zeichnen = (t) => {
        ctx.clearRect(0, 0, W, H);
        if (art === 'gips') {
            // Durchleuchtung: Knochen mit Bruchstück
            ctx.fillStyle = 'rgba(8,12,18,0.92)'; ctx.beginPath(); ctx.ellipse(cx, cy, rx, ry, 0, 0, 7); ctx.fill();
            knochen(ctx, [[cx, cy - ry * 0.85], [cx, cy + 50 * sk]], 46 * sk);
            ctx.save(); ctx.translate(cx + knochenOff.x * sk, cy + 70 * sk + knochenOff.y * sk); ctx.rotate(knochenOff.w);
            knochen(ctx, [[0, 0], [0, ry * 0.75]], 46 * sk); ctx.restore();
            if (S.schritt >= 1) { ctx.fillStyle = `rgba(240,240,235,${Math.min(0.55, S.zellen.size / 196 * 0.6)})`; ctx.fillRect(cx - 70 * sk, cy - ry * 0.9, 140 * sk, ry * 1.8); }
            if (S.schritt >= 2) { const p = Math.min(1, S.fortschritt / (Math.PI * 10)); ctx.fillStyle = `rgba(250,250,250,${0.15 + p * 0.7})`; ctx.fillRect(cx - 80 * sk, cy - ry * 0.95, 160 * sk, ry * 1.9 * (S.schritt === 2 ? p : 1)); }
            if (S.schritt === 3) { ctx.fillStyle = '#fff'; ctx.font = `${28 * sk}px Outfit`; ctx.textAlign = 'center'; ctx.fillText(`${Math.round(Math.min(1, S.fortschritt / 7000) * 100)} % fest`, cx, cy + ry + 40 * sk); }
        } else {
            // Haut, Desinfektion, Wunde, Schnitt, Blut
            const g = ctx.createRadialGradient(cx, cy, 10, cx, cy, rx); g.addColorStop(0, '#f2cdb3'); g.addColorStop(1, '#e8b998');
            ctx.fillStyle = g; ctx.beginPath(); ctx.ellipse(cx, cy, rx, ry, 0, 0, 7); ctx.fill();
            const n = 14;
            if (S.schritt > schritte.findIndex(([x]) => x === 'jod') || aktuell()[0] === 'jod') {
                const fertigJod = S.schritt > schritte.findIndex(([x]) => x === 'jod');
                ctx.fillStyle = 'rgba(176,92,22,0.42)';
                if (fertigJod) { ctx.beginPath(); ctx.ellipse(cx, cy, rx * 0.78, ry * 0.58, 0, 0, 7); ctx.fill(); }
                else for (const z of S.zellen) { const i = Math.floor(z / n); const j = z % n; ctx.fillRect(feldR.x + i / n * feldR.w, feldR.y + j / n * feldR.h, feldR.w / n + 1, feldR.h / n + 1); }
            }
            const rg = ctx.createRadialGradient(wunde.x, wunde.y, 2, wunde.x, wunde.y, 40 * sk); rg.addColorStop(0, '#3a0606'); rg.addColorStop(0.35, '#8e1a12'); rg.addColorStop(1, 'rgba(160,40,30,0)');
            ctx.fillStyle = rg; ctx.beginPath(); ctx.arc(wunde.x, wunde.y, 40 * sk, 0, 7); ctx.fill();
            if (art === 'projektil' && aktuell() && aktuell()[0] === 'skalpell') {
                ctx.setLineDash([12, 10]); ctx.strokeStyle = 'rgba(30,60,120,0.8)'; ctx.lineWidth = 3;
                ctx.beginPath(); ctx.moveTo(schnitt.ax, schnitt.ay); ctx.lineTo(schnitt.bx, schnitt.by); ctx.stroke(); ctx.setLineDash([]);
            }
            const geschnitten = S.geschnitten || art !== 'projektil';
            const sp = S.schritt > schritte.findIndex(([x]) => x === 'skalpell') ? 1 : (aktuell()[0] === 'skalpell' && S.greift ? S.fortschritt : 0);
            if (art === 'projektil' && sp > 0) {
                ctx.strokeStyle = '#5a0a08'; ctx.lineWidth = 9 * sk; ctx.lineCap = 'round';
                ctx.beginPath(); ctx.moveTo(schnitt.ax, schnitt.ay); ctx.lineTo(schnitt.ax + (schnitt.bx - schnitt.ax) * sp, schnitt.ay + (schnitt.by - schnitt.ay) * sp); ctx.stroke();
            } else if (art === 'wunde') {
                ctx.strokeStyle = '#5a0a08'; ctx.lineWidth = 7 * sk; ctx.lineCap = 'round'; ctx.beginPath(); ctx.moveTo(schnitt.ax, schnitt.ay); ctx.lineTo(schnitt.bx, schnitt.by); ctx.stroke();
            }
            for (const p of S.lachen) { const bg = ctx.createRadialGradient(p.x, p.y, 1, p.x, p.y, p.r * sk); bg.addColorStop(0, 'rgba(120,8,8,0.95)'); bg.addColorStop(1, 'rgba(140,15,10,0)'); ctx.fillStyle = bg; ctx.beginPath(); ctx.arc(p.x, p.y, p.r * sk, 0, 7); ctx.fill(); }
            const a = aktuell();
            if (a && a[0] === 'pinzette' && geschnitten) { const pz = S.pz || ziel; ctx.fillStyle = '#b8b2a6'; ctx.strokeStyle = '#4a463e'; ctx.lineWidth = 2; ctx.beginPath(); ctx.ellipse(pz.x, pz.y, 7 * sk, 11 * sk, 0.5, 0, 7); ctx.fill(); ctx.stroke(); }
            if (a && (a[0] === 'tupfer' || a[0] === 'naht')) {
                S.punkte.forEach((p, i) => {
                    if (a[0] === 'tupfer') { if (!p.zu) { ctx.fillStyle = `rgba(220,20,20,${0.5 + Math.sin(t / 150) * 0.3})`; ctx.beginPath(); ctx.arc(p.x, p.y, (10 + p.h / 130) * sk, 0, 7); ctx.fill(); } }
                    else {
                        const naechst = S.punkte.findIndex((q) => !q.zu) === i;
                        ctx.fillStyle = p.zu ? '#1d2f5a' : naechst ? '#ff7a45' : 'rgba(30,40,70,0.55)'; ctx.beginPath(); ctx.arc(p.x, p.y, (naechst ? 7 : 5) * sk, 0, 7); ctx.fill();
                        if (p.zu && i > 0 && S.punkte[i - 1].zu) { ctx.strokeStyle = '#1d2f5a'; ctx.lineWidth = 2.5; ctx.beginPath(); ctx.moveTo(S.punkte[i - 1].x, S.punkte[i - 1].y); ctx.lineTo(p.x, p.y); ctx.stroke(); }
                    }
                });
            }
            if (a && a[0] === 'verband') {
                ctx.fillStyle = 'rgba(250,250,248,0.92)';
                for (const z of S.zellen) { const r = { x: schnitt.ax - 30, y: cy - ry * 0.25, w: (schnitt.bx - schnitt.ax) + 60, h: ry * 0.5 }; const i = Math.floor(z / n); const j = z % n; ctx.fillRect(r.x + i / n * r.w, r.y + j / n * r.h, r.w / n + 1, r.h / n + 1); }
            }
            if (S.film && D.geroentgt && art === 'projektil' && aktuell()[0] === 'sonde') {
                ctx.strokeStyle = 'rgba(100,210,255,0.9)'; ctx.lineWidth = 2; ctx.setLineDash([6, 6]); ctx.beginPath(); ctx.arc(ziel.x, ziel.y, 26 * sk, 0, 7); ctx.stroke(); ctx.setLineDash([]);
                ctx.fillStyle = 'rgba(100,210,255,0.9)'; ctx.font = `${20 * sk}px Outfit`; ctx.fillText('Projektil (Röntgen)', ziel.x + 32 * sk, ziel.y);
            }
        }
        // Instrument am Mauszeiger
        ctx.strokeStyle = '#30353f'; ctx.lineWidth = 7 * sk; ctx.lineCap = 'round';
        ctx.beginPath(); ctx.moveTo(S.maus.x, S.maus.y); ctx.lineTo(S.maus.x + 30 * sk, S.maus.y + 110 * sk); ctx.stroke();
        ctx.fillStyle = '#c9cdd4'; ctx.beginPath(); ctx.arc(S.maus.x, S.maus.y, 4 * sk, 0, 7); ctx.fill();
        if (S.meldung && performance.now() < S.meldungBis) { ctx.fillStyle = 'rgba(14,16,22,0.9)'; ctx.font = `600 ${24 * sk}px Outfit`; const tw = ctx.measureText(S.meldung).width; ctx.fillRect(cx - tw / 2 - 18, H * 0.12 - 30 * sk, tw + 36, 46 * sk); ctx.fillStyle = '#fff'; ctx.textAlign = 'center'; ctx.fillText(S.meldung, cx, H * 0.12); ctx.textAlign = 'left'; }
    };
    const vital = () => {
        const v = D.vital; const verlustPz = S.ml / 50;
        const stillstand = !v.hf;
        const hf = stillstand ? 0 : Math.round(v.hf + verlustPz * 1.4);
        const sys = stillstand ? 0 : Math.max(40, Math.round(v.sys - verlustPz * 1.6)); const dia = Math.round(sys * 0.62);
        const spo2 = stillstand ? 0 : Math.max(70, Math.round(v.spo2 - verlustPz * 0.35));
        $('#op-hf').textContent = hf || '– –'; $('#op-spo2').textContent = spo2 || '– –'; $('#op-rr').textContent = sys ? `${sys}/${dia}` : '– –'; $('#op-ml').textContent = Math.round(S.ml);
        return hf;
    };
    const lauf = (t) => {
        S.raf = requestAnimationFrame(lauf);
        const dt = Math.min(100, t - S.letzt); S.letzt = t;
        if (art === 'gips') gipsLogik(dt); else logik(dt, t);
        if (S.ende) return;
        S.maus.vx *= 0.6; S.maus.vy *= 0.6;
        zeichnen(t);
        const hf = vital();
        const c = ekg; const EW = c.canvas.width; const EH = c.canvas.height;
        for (let i = 0; i < Math.max(1, Math.round(dt * 0.12)); i++) { ekgT += 8; ekgP.push(ekgWert(D.vital.rhythmus, hf, ekgT)); if (ekgP.length > EW / 3) ekgP.shift(); }
        c.clearRect(0, 0, EW, EH); c.strokeStyle = '#39e27a'; c.lineWidth = 2.5; c.beginPath();
        ekgP.forEach((v, i) => { const y = EH * (0.65 - v * 0.55); if (i) c.lineTo(i * 3, y); else c.moveTo(0, y); }); c.stroke();
    };
    leisteZeichnen();
    S.raf = requestAnimationFrame(lauf);
    KM = {
        stop: () => cancelAnimationFrame(S.raf),
        taste: (e) => {
            if (e.key === 'Escape') {
                if (Date.now() - S.esc < 2000) { S.ende = true; cancelAnimationFrame(S.raf); post('opFertig', { abbruch: true, blutverlust: Math.round(S.ml) }); }
                else { S.esc = Date.now(); meldung('Nochmal Esc: OP abbrechen'); }
                return;
            }
            if (e.key === 'x' || e.key === 'X') return waehle('film');
            const n = Number(e.key); if (n >= 1 && S.werkzeugListe[n - 1]) waehle(S.werkzeugListe[n - 1]);
        },
        bewegen: (e) => { const x = e.clientX * sk; const y = e.clientY * sk; S.maus.vx = x - S.maus.x; S.maus.vy = y - S.maus.y; S.maus.x = x; S.maus.y = y; },
        runter: (e) => { if (e.button === 0 && e.target.id === 'op-feld') { S.maus.unten = true; klick(); } },
        hoch: () => { S.maus.unten = false; S.loslassen = false; },
        rad: (e) => { if (art === 'gips' && S.schritt === 0) knochenOff.w += e.deltaY > 0 ? 0.03 : -0.03; },
    };
}

handler.ultraschall = ultraschall;
handler.roentgen = roentgen;
handler.op = op;

document.addEventListener('keydown', (e) => { if (MODUS === 'klinik' && KM && KM.taste) { KM.taste(e); e.preventDefault(); } });
document.addEventListener('mousemove', (e) => { if (MODUS === 'klinik' && KM && KM.bewegen) KM.bewegen(e); });
document.addEventListener('mousedown', (e) => { if (MODUS === 'klinik' && KM && KM.runter) KM.runter(e); });
document.addEventListener('mouseup', (e) => { if (MODUS === 'klinik' && KM && KM.hoch) KM.hoch(e); });
document.addEventListener('wheel', (e) => { if (MODUS === 'klinik' && KM && KM.rad) KM.rad(e); });
