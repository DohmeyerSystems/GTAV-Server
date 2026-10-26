'use strict';

// Sicherheit: Namen und Texte nur über textContent einsetzen.
const RESOURCE = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_multichar';
const $ = (id) => document.getElementById(id);

let state = null;      // Daten vom Client
let selected = null;   // ausgewählter Charakter
let gender = 0;
let busy = false;

function el(tag, className, text) {
    const node = document.createElement(tag);
    if (className) node.className = className;
    if (text !== undefined && text !== null) node.textContent = String(text);
    return node;
}

async function post(name, data = {}) {
    try {
        const res = await fetch(`https://${RESOURCE}/${name}`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json; charset=UTF-8' },
            body: JSON.stringify(data),
        });
        return await res.json();
    } catch (e) {
        return null;
    }
}

const asArray = (v) => (Array.isArray(v) ? v : Object.values(v || {}));
const money = (v) => '$' + Math.round(Number(v || 0)).toLocaleString('de-DE');
const initials = (c) => ((c.firstname || '?')[0] + (c.lastname || '?')[0]).toUpperCase();

function formatDate(iso) {
    const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(iso || '');
    return m ? `${m[3]}.${m[2]}.${m[1]}` : (iso || '–');
}

// ---------------------------------------------------------------------------
// Karten
// ---------------------------------------------------------------------------

function attachTilt(card) {
    card.addEventListener('mousemove', (e) => {
        const r = card.getBoundingClientRect();
        const x = (e.clientX - r.left) / r.width;
        const y = (e.clientY - r.top) / r.height;
        card.style.transform = `rotateY(${(x - 0.5) * 16}deg) rotateX(${(0.5 - y) * 14}deg) translateY(-8px)`;
        card.style.setProperty('--mx', `${x * 100}%`);
        card.style.setProperty('--my', `${y * 100}%`);
    });
    card.addEventListener('mouseleave', () => { card.style.transform = ''; });
}

function renderCards() {
    const box = $('cards');
    box.replaceChildren();
    const characters = asArray(state.characters);
    for (let i = 0; i < state.slots; i++) {
        const c = characters[i];
        const card = el('div', 'glass card' + (c ? '' : ' empty'));
        card.style.animationDelay = `${0.15 + i * 0.09}s`;
        card.appendChild(el('div', 'shine'));
        if (c) {
            card.appendChild(el('div', 'avatar', initials(c)));
            card.appendChild(el('div', 'slot-no', `#${i + 1}`));
            card.appendChild(el('div', 'name', `${c.firstname} ${c.lastname}`));
            card.appendChild(el('div', 'meta', c.einreiseOffen ? 'Einreise offen' : (c.job || 'Arbeitslos')));
            card.appendChild(el('div', 'money', money(Number(c.cash) + Number(c.bank))));
            if (selected && selected.citizenid === c.citizenid) card.classList.add('active');
            card.addEventListener('click', () => select(c));
            card.addEventListener('dblclick', () => play());
        } else {
            card.appendChild(el('div', 'plus', '+'));
            card.appendChild(el('div', 'name', 'Neuer Charakter'));
            card.appendChild(el('div', 'meta', 'Freier Slot'));
            card.addEventListener('click', openCreate);
        }
        attachTilt(card);
        box.appendChild(card);
    }
}

function select(c) {
    if (busy) return;
    const changed = !selected || selected.citizenid !== c.citizenid;
    selected = c;
    showDetails();
    renderCards();
    if (changed) post('select', { citizenid: c.citizenid });
}

function showDetails() {
    $('create').classList.add('hidden');
    const details = $('details');
    details.classList.remove('hidden');
    // Animation neu starten
    details.style.animation = 'none';
    void details.offsetWidth;
    details.style.animation = '';

    const c = selected;
    if (!c) {
        $('detail-chips').replaceChildren(el('span', 'chip', 'Noch kein Charakter'));
        $('detail-name').textContent = 'Willkommen!';
        $('detail-sub').textContent = 'Erstelle unten deinen ersten Charakter.';
        $('detail-stats').replaceChildren();
        $('btn-play').classList.add('hidden');
        $('btn-delete').classList.add('hidden');
        return;
    }
    const chips = [el('span', 'chip job', c.jobGrade ? `${c.job} · ${c.jobGrade}` : (c.job || 'Arbeitslos'))];
    if (c.einreiseOffen) chips.push(el('span', 'chip warn', 'Einreise nicht abgeschlossen'));
    $('detail-chips').replaceChildren(...chips);
    $('detail-name').textContent = `${c.firstname} ${c.lastname}`;
    $('detail-sub').textContent = `Bürger-ID ${c.citizenid}`;
    const stats = [
        ['Geburtsdatum', formatDate(c.birthdate)],
        ['Nationalität', c.nationality || '–'],
        ['Bargeld', money(c.cash)],
        ['Bank', money(c.bank)],
    ];
    $('detail-stats').replaceChildren(...stats.map(([k, v]) => {
        const box = el('div');
        box.append(el('dt', null, k), el('dd', null, v));
        return box;
    }));
    $('btn-play').classList.remove('hidden');
    $('btn-delete').classList.toggle('hidden', !state.allowDelete);
}

// ---------------------------------------------------------------------------
// Spielen / Erstellen / Löschen
// ---------------------------------------------------------------------------

async function play() {
    if (busy || !selected) return;
    busy = true;
    $('btn-play').classList.add('loading');
    $('fade').classList.add('on');
    const res = await post('play', { citizenid: selected.citizenid });
    if (!res || !res.ok) {
        busy = false;
        $('btn-play').classList.remove('loading');
        $('fade').classList.remove('on');
    }
}

function setGender(value) {
    gender = value;
    document.querySelectorAll('#f-gender button').forEach((b) => b.classList.toggle('active', Number(b.dataset.value) === value));
    $('f-gender').classList.toggle('right', value === 1);
}

function openCreate() {
    if (busy) return;
    selected = null;
    renderCards();
    $('details').classList.add('hidden');
    $('create').classList.remove('hidden');
    $('create-error').classList.add('hidden');
    setGender(0);
    post('previewNew', { gender: 0 });
    setTimeout(() => $('f-first').focus(), 50);
}

function showError(id, message) {
    const box = $(id);
    box.textContent = message;
    box.classList.remove('hidden');
    box.style.animation = 'none';
    void box.offsetWidth;
    box.style.animation = '';
}

async function create(e) {
    e.preventDefault();
    if (busy) return;
    busy = true;
    $('btn-create').classList.add('loading');
    $('create-error').classList.add('hidden');
    const res = await post('create', {
        firstname: $('f-first').value.trim(),
        lastname: $('f-last').value.trim(),
        birthdate: $('f-birth').value,
        gender,
        nationality: $('f-nation').value,
        backstory: $('f-story').value.trim(),
    });
    if (res && res.ok) {
        $('fade').classList.add('on');
        return;
    }
    busy = false;
    $('btn-create').classList.remove('loading');
    showError('create-error', (res && res.message) || 'Unbekannter Fehler');
}

function fullName(c) { return `${c.firstname} ${c.lastname}`; }

function openDelete() {
    if (!selected) return;
    $('delete-text').textContent = `„${fullName(selected)}“ verschwindet aus deiner Auswahl – mit Geld, Fahrzeugen und Besitz.\nTippe zur Bestätigung den vollen Namen ein.`;
    $('delete-input').value = '';
    $('delete-input').placeholder = fullName(selected);
    $('delete-ok').disabled = true;
    $('delete-error').classList.add('hidden');
    $('modal').classList.remove('hidden');
    setTimeout(() => $('delete-input').focus(), 50);
}

async function confirmDelete(e) {
    e.preventDefault();
    if (busy || !selected) return;
    busy = true;
    $('delete-ok').classList.add('loading');
    const res = await post('delete', { citizenid: selected.citizenid, name: $('delete-input').value });
    busy = false;
    $('delete-ok').classList.remove('loading');
    if (!res || !res.ok) return showError('delete-error', (res && res.message) || 'Löschen fehlgeschlagen.');
    $('modal').classList.add('hidden');
    state.characters = asArray(res.characters);
    state.slots = res.slots;
    selected = state.characters[0] || null;
    renderCards();
    showDetails();
}

// ---------------------------------------------------------------------------
// Bewegung: Partikel, Parallax, Ped drehen
// ---------------------------------------------------------------------------

const canvas = $('particles');
const ctx = canvas.getContext('2d');
let particles = [];
const mouse = { x: -9999, y: -9999 };

function resize() {
    canvas.width = window.innerWidth;
    canvas.height = window.innerHeight;
    const count = Math.round((canvas.width * canvas.height) / 26000);
    particles = Array.from({ length: count }, () => ({
        x: Math.random() * canvas.width,
        y: Math.random() * canvas.height,
        r: Math.random() * 1.8 + 0.4,
        vx: (Math.random() - 0.5) * 0.25,
        vy: -Math.random() * 0.35 - 0.05,
        hue: [255, 190, 330][Math.floor(Math.random() * 3)],
        a: Math.random() * 0.5 + 0.2,
    }));
}

function tick() {
    if (!$('app').classList.contains('hidden')) {
        ctx.clearRect(0, 0, canvas.width, canvas.height);
        for (const p of particles) {
            const dx = p.x - mouse.x, dy = p.y - mouse.y;
            const dist = Math.hypot(dx, dy);
            if (dist < 120) { p.x += (dx / dist) * 1.6; p.y += (dy / dist) * 1.6; } // weichen der Maus aus
            p.x += p.vx; p.y += p.vy;
            if (p.y < -10) { p.y = canvas.height + 10; p.x = Math.random() * canvas.width; }
            if (p.x < -10) p.x = canvas.width + 10; else if (p.x > canvas.width + 10) p.x = -10;
            ctx.beginPath();
            ctx.arc(p.x, p.y, p.r, 0, Math.PI * 2);
            ctx.fillStyle = `hsla(${p.hue}, 90%, 75%, ${p.a})`;
            ctx.shadowBlur = 8;
            ctx.shadowColor = `hsla(${p.hue}, 90%, 70%, .8)`;
            ctx.fill();
        }
    }
    requestAnimationFrame(tick);
}

window.addEventListener('resize', resize);
window.addEventListener('mousemove', (e) => {
    mouse.x = e.clientX;
    mouse.y = e.clientY;
    const nx = e.clientX / window.innerWidth - 0.5;
    const ny = e.clientY / window.innerHeight - 0.5;
    document.querySelectorAll('.layer, .plx').forEach((node) => {
        const depth = Number(node.dataset.depth || 0);
        node.style.transform = `translate(${nx * depth}px, ${ny * depth}px)`;
    });
});

// Ped drehen
let dragX = null;
$('rotate-zone').addEventListener('mousedown', (e) => { dragX = e.clientX; });
window.addEventListener('mouseup', () => { dragX = null; });
window.addEventListener('mousemove', (e) => {
    if (dragX === null) return;
    const delta = e.clientX - dragX;
    if (Math.abs(delta) < 4) return;
    dragX = e.clientX;
    post('rotate', { delta: delta * 0.6 });
});

// ---------------------------------------------------------------------------
// Öffnen / Schließen
// ---------------------------------------------------------------------------

function open(data) {
    state = data;
    state.characters = asArray(data.characters);
    busy = false;
    $('server-name').textContent = data.serverName || 'Aurelia-Life';
    $('fade').classList.remove('on');
    $('btn-play').classList.remove('loading');
    $('btn-create').classList.remove('loading');

    const nation = $('f-nation');
    nation.replaceChildren(...asArray(data.nationalities).map((n) => Object.assign(el('option', null, n), { value: n })));
    const birth = $('f-birth');
    if (data.dateBounds) {
        birth.min = data.dateBounds.min;
        birth.max = data.dateBounds.max;
        if (!birth.value) birth.value = data.dateBounds.max;
    }
    for (const id of ['f-first', 'f-last']) {
        $(id).minLength = data.nameMin || 2;
        $(id).maxLength = data.nameMax || 20;
    }
    const storyMax = Number(data.backstoryMax || 0);
    $('f-story-wrap').classList.toggle('hidden', storyMax <= 0);
    $('f-story').maxLength = storyMax;
    $('f-story-count').textContent = `${$('f-story').value.length}/${storyMax}`;

    selected = state.characters[0] || null;
    $('app').classList.remove('hidden');
    resize();
    renderCards();
    showDetails();
}

window.addEventListener('message', (event) => {
    const msg = event.data || {};
    if (msg.action === 'open') open(msg.data);
    else if (msg.action === 'close') $('app').classList.add('hidden');
});

$('btn-play').addEventListener('click', play);
$('btn-delete').addEventListener('click', openDelete);
$('btn-cancel').addEventListener('click', () => {
    selected = state.characters[0] || null;
    if (selected) post('select', { citizenid: selected.citizenid });
    renderCards();
    showDetails();
});
$('create-form').addEventListener('submit', create);
document.querySelectorAll('#f-gender button').forEach((b) => b.addEventListener('click', () => {
    const value = Number(b.dataset.value);
    if (value === gender) return;
    setGender(value);
    post('previewNew', { gender: value });
}));
$('f-story').addEventListener('input', () => { $('f-story-count').textContent = `${$('f-story').value.length}/${$('f-story').maxLength}`; });
$('delete-input').addEventListener('input', () => {
    const typed = $('delete-input').value.trim().toLowerCase().replace(/\s+/g, ' ');
    $('delete-ok').disabled = !selected || typed !== fullName(selected).toLowerCase().replace(/\s+/g, ' ');
});
$('delete-form').addEventListener('submit', confirmDelete);
$('delete-cancel').addEventListener('click', () => $('modal').classList.add('hidden'));
document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && !$('modal').classList.contains('hidden')) $('modal').classList.add('hidden');
    if (e.key === 'Enter' && !$('details').classList.contains('hidden') && $('modal').classList.contains('hidden') && document.activeElement === document.body) play();
});

resize();
tick();
