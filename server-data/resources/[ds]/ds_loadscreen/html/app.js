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
if (handover.name) $('hello').textContent = `Hey ${handover.name} – die Stadt wird für dich vorbereitet …`;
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
    $('progress').setAttribute('aria-valuenow', String(pct));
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
// Mini-Spiel „Sterne fangen“ (ohne Hintergrund-Partikel)
// ---------------------------------------------------------------------------

const canvas = $('particles');
const ctx = canvas.getContext('2d');
let stars = [];
let bursts = [];
let score = 0;

function resize() {
    canvas.width = window.innerWidth;
    canvas.height = window.innerHeight;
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
    ctx.fillStyle = '#ffc145';
    ctx.fill();
    ctx.restore();
}

function frame() {
    ctx.clearRect(0, 0, canvas.width, canvas.height);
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
            return { x: s.x, y: s.y, vx: Math.cos(a) * v, vy: Math.sin(a) * v - 1, hue: [20, 40, 45][Math.floor(Math.random() * 3)] };
        }),
    });
    score++;
    const el = $('score');
    el.textContent = score;
    el.classList.remove('pop');
    void el.offsetWidth;
    el.classList.add('pop');
    const praise = ['Gut gefangen.', 'Stark.', 'Volltreffer.', 'Weiter so.', 'Sternenjäger.', 'Legendär.'];
    $('game-hint').textContent = score % 5 === 0 ? `${score} Sterne – ${praise[Math.min(praise.length - 1, score / 5 - 1)]}` : praise[score % 4];
});

window.addEventListener('resize', resize);

resize();
render();
frame();
