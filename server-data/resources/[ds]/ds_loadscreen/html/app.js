'use strict';

// Ladebildschirm: Fortschritt aus den FiveM-Ladeereignissen, Tipps, Mini-Spiel "Sterne fangen".
const $ = (id) => document.getElementById(id);

const TIPS = [
    'Mit <kbd>F6</kbd> öffnest du dein Spieler-Tablet – mit Rechnungen, Support und allen Tasten.',
    'Ohne Führerschein? Nimm ein Taxi mit <kbd>/taxi</kbd>, den Bus oder miete am Flughafen einen Roller.',
    'Im Arbeitsamt (Rathaus Rockford Hills) findest du deinen ersten Job – Müllabfuhr, Pakete, Bus oder LKW.',
    'Schnall dich an! <kbd>B</kbd> – ohne Gurt fliegst du bei einem Unfall durch die Scheibe.',
    'Mit der <kbd>Linken Alt-Taste</kbd> interagierst du mit Personen, Türen und Kofferräumen.',
    'Der Führerschein: erst die Theorie, dann die praktische Prüfung – Fahrschule in Strawberry.',
    'Bewusstlos? Mit <kbd>G</kbd> rufst du den Rettungsdienst.',
    'Problem oder Frage? Schreib dem Team über den Support im Tablet (<kbd>F6</kbd>).',
    'Dein Auto: <kbd>L</kbd> auf-/abschließen, <kbd>G</kbd> Motor, <kbd>Z</kbd> öffnet das Fahrzeugmenü.',
];

const STAGES = [
    { at: 0, label: 'Verbindung wird aufgebaut' },
    { at: 0.12, label: 'Daten werden geladen' },
    { at: 0.45, label: 'Los Santos wird aufgebaut' },
    { at: 0.8, label: 'Skripte werden gestartet' },
    { at: 0.99, label: 'Fast geschafft – gleich geht’s los!' },
];

// ---------------------------------------------------------------------------
// Begrüßung (Handover-Daten vom Server)
// ---------------------------------------------------------------------------

const handover = window.nuiHandoverData || {};
if (handover.name) $('hello').textContent = `Hey ${handover.name}, willkommen bei`;
if (handover.server) $('server').textContent = handover.server;

// ---------------------------------------------------------------------------
// Fortschritt
// ---------------------------------------------------------------------------

let shown = 0;     // angezeigter Wert (steigt nur)
let target = 0;    // von FiveM gemeldet
let lastEvent = Date.now();

function render() {
    const pct = Math.min(100, Math.round(shown * 100));
    $('fill').style.width = `${pct}%`;
    $('car').style.left = `${pct}%`;
    $('percent').textContent = `${pct}%`;
    let index = 0;
    STAGES.forEach((s, i) => { if (shown >= s.at) index = i; });
    $('stage').textContent = STAGES[index].label;
    document.querySelectorAll('#steps span').forEach((span) => {
        const step = Number(span.dataset.step);
        span.classList.toggle('done', step < index);
        span.classList.toggle('now', step === index);
    });
}

function setTarget(value) {
    target = Math.max(target, Math.min(1, value));
    lastEvent = Date.now();
}

// Weich auf den Zielwert zulaufen; bei langen Pausen leicht "kriechen", damit es nie stillsteht
setInterval(() => {
    const idle = Date.now() - lastEvent > 2500;
    const goal = idle ? Math.min(target + 0.06, 0.97) : target;
    if (shown < goal) shown = Math.min(goal, shown + Math.max(0.002, (goal - shown) * 0.08));
    render();
}, 60);

const handlers = {
    startInitFunctionOrder: () => setTarget(0.05),
    startDataFileEntries: () => setTarget(0.15),
    onDataFileEntry: () => setTarget(target + 0.004),
    endDataFileEntries: () => setTarget(0.45),
    performMapLoadFunction: () => setTarget(0.6),
    loadProgress: (data) => setTarget(0.1 + (Number(data.loadFraction) || 0) * 0.85),
    onLogLine: () => setTarget(target + 0.002),
};

window.addEventListener('message', (event) => {
    const data = event.data || {};
    const fn = handlers[data.eventName];
    if (fn) fn(data);
});

// ---------------------------------------------------------------------------
// Tipps
// ---------------------------------------------------------------------------

let tipIndex = Math.floor(Math.random() * TIPS.length);
const dots = $('dots');
TIPS.forEach(() => dots.appendChild(document.createElement('i')));

function showTip() {
    const tip = $('tip');
    tip.classList.add('out');
    setTimeout(() => {
        tip.innerHTML = TIPS[tipIndex]; // feste Texte aus dieser Datei, keine Spielerdaten
        tip.classList.remove('out');
        [...dots.children].forEach((d, i) => d.classList.toggle('on', i === tipIndex));
        tipIndex = (tipIndex + 1) % TIPS.length;
    }, 400);
}
showTip();
setInterval(showTip, 7000);
$('tip-card').addEventListener('click', showTip);

// ---------------------------------------------------------------------------
// Partikel + Mini-Spiel + Parallax
// ---------------------------------------------------------------------------

const canvas = $('particles');
const ctx = canvas.getContext('2d');
let dust = [];
let stars = [];
let bursts = [];
let score = 0;
const mouse = { x: -9999, y: -9999 };

function resize() {
    canvas.width = window.innerWidth;
    canvas.height = window.innerHeight;
    dust = Array.from({ length: Math.round((canvas.width * canvas.height) / 18000) }, () => ({
        x: Math.random() * canvas.width, y: Math.random() * canvas.height,
        r: Math.random() * 1.6 + 0.3, vx: (Math.random() - 0.5) * 0.2, vy: -Math.random() * 0.3 - 0.05,
        hue: [255, 190, 330][Math.floor(Math.random() * 3)], a: Math.random() * 0.5 + 0.2,
    }));
}

function spawnStar() {
    if (stars.length >= 4) return;
    stars.push({
        x: canvas.width * (0.08 + Math.random() * 0.84),
        y: canvas.height * (0.08 + Math.random() * 0.5),
        r: 0, max: 10 + Math.random() * 6, life: 0, ttl: 480 + Math.random() * 300, spin: Math.random() * Math.PI,
    });
}
setInterval(spawnStar, 1400);

function drawStar(s) {
    const spikes = 5;
    const outer = s.r, inner = s.r * 0.45;
    ctx.save();
    ctx.translate(s.x, s.y);
    ctx.rotate(s.spin);
    ctx.beginPath();
    for (let i = 0; i < spikes * 2; i++) {
        const rad = i % 2 === 0 ? outer : inner;
        const angle = (i * Math.PI) / spikes;
        ctx.lineTo(Math.cos(angle) * rad, Math.sin(angle) * rad);
    }
    ctx.closePath();
    ctx.fillStyle = '#ffe08a';
    ctx.shadowBlur = 24;
    ctx.shadowColor = '#ffd36b';
    ctx.fill();
    ctx.restore();
}

function frame() {
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    for (const p of dust) {
        const dx = p.x - mouse.x, dy = p.y - mouse.y;
        const dist = Math.hypot(dx, dy);
        if (dist < 110) { p.x += (dx / dist) * 1.5; p.y += (dy / dist) * 1.5; }
        p.x += p.vx; p.y += p.vy;
        if (p.y < -10) { p.y = canvas.height + 10; p.x = Math.random() * canvas.width; }
        ctx.beginPath();
        ctx.arc(p.x, p.y, p.r, 0, Math.PI * 2);
        ctx.fillStyle = `hsla(${p.hue}, 90%, 78%, ${p.a})`;
        ctx.shadowBlur = 6;
        ctx.shadowColor = `hsla(${p.hue}, 90%, 70%, .8)`;
        ctx.fill();
    }
    stars = stars.filter((s) => {
        s.life++;
        s.spin += 0.02;
        const fadeIn = Math.min(1, s.life / 30), fadeOut = Math.min(1, (s.ttl - s.life) / 40);
        s.r = s.max * Math.min(fadeIn, fadeOut) * (1 + Math.sin(s.life / 8) * 0.12);
        if (s.r > 0) drawStar(s);
        return s.life < s.ttl;
    });
    bursts = bursts.filter((b) => {
        b.life++;
        for (const q of b.parts) {
            q.x += q.vx; q.y += q.vy; q.vy += 0.08;
            ctx.beginPath();
            ctx.arc(q.x, q.y, 2.2 * (1 - b.life / 45), 0, Math.PI * 2);
            ctx.fillStyle = `hsla(${q.hue}, 95%, 70%, ${1 - b.life / 45})`;
            ctx.fill();
        }
        return b.life < 45;
    });
    requestAnimationFrame(frame);
}

canvas.addEventListener('mousedown', (e) => {
    const hit = stars.findIndex((s) => Math.hypot(s.x - e.clientX, s.y - e.clientY) < s.max + 14);
    if (hit === -1) return;
    const s = stars.splice(hit, 1)[0];
    bursts.push({
        life: 0,
        parts: Array.from({ length: 22 }, () => {
            const a = Math.random() * Math.PI * 2, v = 2 + Math.random() * 3;
            return { x: s.x, y: s.y, vx: Math.cos(a) * v, vy: Math.sin(a) * v - 1, hue: [45, 190, 300][Math.floor(Math.random() * 3)] };
        }),
    });
    score++;
    const el = $('score');
    el.textContent = score;
    el.classList.remove('pop');
    void el.offsetWidth;
    el.classList.add('pop');
    const praise = ['Nice!', 'Stark!', 'Volltreffer!', 'Weiter so!', 'Sternenjäger!', 'Legendär!'];
    $('game-hint').textContent = score % 5 === 0 ? `🏆 ${score} Sterne – ${praise[Math.min(praise.length - 1, score / 5 - 1)]}` : praise[score % 4];
});

window.addEventListener('mousemove', (e) => {
    mouse.x = e.clientX;
    mouse.y = e.clientY;
    const nx = e.clientX / window.innerWidth - 0.5, ny = e.clientY / window.innerHeight - 0.5;
    document.querySelectorAll('.plx').forEach((node) => {
        const depth = Number(node.dataset.depth || 0);
        node.style.transform = `translate(${nx * depth}px, ${ny * depth * 0.5}px)`;
    });
});
window.addEventListener('resize', resize);

resize();
render();
frame();
