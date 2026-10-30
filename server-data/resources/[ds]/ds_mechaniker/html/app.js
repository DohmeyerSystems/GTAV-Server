// Werkstatt: Minispiele und Checkliste der Arbeitsschritte (das Werkstatt-Tablet ist eine App in ds_tablet). Nur textContent.
const resource = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_mechaniker';
const $ = (id) => document.getElementById(id);

function post(name, data) {
    return fetch(`https://${resource}/${name}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(data || {}),
    }).then((r) => r.json()).catch(() => null);
}

function el(tag, cls, text) {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined && text !== null) e.textContent = text;
    return e;
}

/* ---------------- Minispiel: Muttern über Kreuz ---------------- */

let mini = null; // { typ, ... }

function miniEnde(result) {
    if (!mini) return;
    if (mini.raf) cancelAnimationFrame(mini.raf);
    mini = null;
    $('mini').classList.add('hidden');
    post('mini', result);
}

function miniStatus(text, kind) {
    const s = $('mini-status');
    s.textContent = text || '';
    s.className = kind || '';
}

function shake() {
    const c = document.querySelector('.mini-card');
    c.classList.remove('shake');
    void c.offsetWidth;
    c.classList.add('shake');
}

function startKreuz(d) {
    const n = d.muttern || 5;
    mini = { typ: 'kreuz', n, folge: [], richtung: 0 };
    $('mini-hint').textContent = 'Zieh die Radmuttern über Kreuz an: nach jeder Mutter die gegenüberliegende – nie die direkt daneben. Klicken oder Zifferntasten.';
    const wheel = $('wheel');
    wheel.querySelectorAll('.nut').forEach((x) => x.remove());
    for (let i = 0; i < n; i++) {
        const a = (-90 + (360 / n) * i) * Math.PI / 180;
        const nut = el('button', 'nut', String(i + 1));
        nut.style.left = 140 + Math.cos(a) * 82 + 'px';
        nut.style.top = 140 + Math.sin(a) * 82 + 'px';
        nut.addEventListener('click', () => kreuzKlick(i));
        wheel.append(nut);
    }
    miniStatus(`0 / ${n} fest`);
}

function kreuzKlick(i) {
    if (!mini || mini.typ !== 'kreuz' || mini.fertig) return;
    const { n, folge } = mini;
    const nuts = $('wheel').querySelectorAll('.nut');
    if (folge.includes(i)) return;
    if (folge.length) {
        const prev = folge[folge.length - 1];
        const diff = (i - prev + n) % n;
        const erlaubt = n === 4 ? [2] : n === 6 ? [3, 2, 4] : [2, n - 2];
        const ok = erlaubt.includes(diff) && (!mini.richtung || mini.richtung === diff || n !== 5);
        if (!ok) {
            mini.fertig = true;
            nuts[i].classList.add('falsch');
            shake();
            miniStatus('Falsche Reihenfolge – das Rad sitzt schief!', 'bad');
            setTimeout(() => miniEnde({ ok: false }), 1100);
            return;
        }
        if (!mini.richtung) mini.richtung = diff;
    }
    folge.push(i);
    nuts[i].classList.add('fest');
    miniStatus(`${folge.length} / ${n} fest`, folge.length === n ? 'good' : '');
    if (folge.length === n) {
        mini.fertig = true;
        setTimeout(() => miniEnde({ ok: true }), 700);
    }
}

/* ---------------- Minispiel: Einfüllen bis zur Markierung ---------------- */

function startFuellen(d) {
    const max = Number(d.max) || 5;
    let band;
    let level = 0.04;
    if (d.start && typeof d.start === 'object') {
        band = { min: d.start.min, max: d.start.max };
        level = d.start.stand;
    } else {
        const min = 0.6 + Math.random() * 0.1;
        band = { min, max: min + 0.1 + Math.random() * 0.05 };
    }
    mini = { typ: 'fuellen', max, band, level, flow: 0, holding: false, holdTime: 0, last: performance.now() };
    $('mini-hint').textContent = 'Halten zum Einfüllen. Es läuft nach dem Loslassen noch etwas nach – rechtzeitig aufhören! Dann den Messstab prüfen.';
    $('tube').classList.toggle('kuehl', /kühl/i.test(d.label || ''));
    $('einheit').textContent = d.einheit || 'L';
    $('soll').textContent = `${d.label}: Sollmenge ${(band.min * max).toFixed(1).replace('.', ',')} – ${(band.max * max).toFixed(1).replace('.', ',')} ${d.einheit || 'L'}`;
    const b = $('band');
    b.style.bottom = band.min * 100 + '%';
    b.style.height = (band.max - band.min) * 100 + '%';
    miniStatus('');
    mini.raf = requestAnimationFrame(fuellenLoop);
}

function fuellenLoop(t) {
    if (!mini || mini.typ !== 'fuellen') return;
    const dt = Math.min(0.05, (t - mini.last) / 1000);
    mini.last = t;
    if (mini.holding) {
        mini.holdTime += dt;
        mini.flow = Math.min(0.2, 0.035 + mini.holdTime * 0.13);
    } else {
        mini.flow *= Math.pow(0.02, dt); // Nachlauf klingt ab
        if (mini.flow < 0.002) mini.flow = 0;
    }
    mini.level += mini.flow * dt;
    $('level').style.height = Math.min(100, mini.level * 100) + '%';
    $('liter').textContent = (mini.level * mini.max).toFixed(1).replace('.', ',');
    if (mini.level >= 1) {
        shake();
        miniStatus('Übergelaufen!', 'bad');
        const b = mini.band;
        mini.holding = false;
        setTimeout(() => miniEnde({ ok: false, ablassen: { stand: b.min - 0.12, min: b.min, max: b.max } }), 900);
        mini.typ = 'ende';
        return;
    }
    mini.raf = requestAnimationFrame(fuellenLoop);
}

function giessen(an) {
    if (!mini || mini.typ !== 'fuellen') return;
    mini.holding = an;
    if (an) mini.holdTime = 0;
    $('btn-pour').classList.toggle('on', an);
}

function messstab() {
    if (!mini || mini.typ !== 'fuellen') return;
    if (mini.holding || mini.flow > 0.004) return miniStatus('Warte, bis nichts mehr nachläuft.', 'bad');
    const { level, band } = mini;
    if (level < band.min) return miniStatus('Messstab: unter MIN – noch nachfüllen.', 'bad');
    if (level > band.max) {
        shake();
        miniStatus('Messstab: über MAX – zu viel!', 'bad');
        mini.typ = 'ende';
        setTimeout(() => miniEnde({ ok: false, ablassen: { stand: band.min - 0.12, min: band.min, max: band.max } }), 900);
        return;
    }
    miniStatus('Messstab: zwischen MIN und MAX – perfekt.', 'good');
    mini.typ = 'ende';
    setTimeout(() => miniEnde({ ok: true }), 800);
}

const pour = $('btn-pour');
pour.addEventListener('mousedown', () => giessen(true));
document.addEventListener('mouseup', () => giessen(false));
$('btn-check').addEventListener('click', messstab);

/* ---------------- Minispiel: Ring (statt Skillcheck) ----------------
   Der Zeiger dreht, bis man drückt. Treffer im grünen Bereich = nächste Runde,
   daneben = Fehler, `zeit` Sekunden ohne Eingabe = Fehler. */

const RING = { easy: { breite: 60, tempo: 140 }, medium: { breite: 44, tempo: 190 }, hard: { breite: 30, tempo: 240 } };

function ringBogen(von, breite) {
    const p = (w) => { const r = (w - 90) * Math.PI / 180; return `${100 + Math.cos(r) * 80} ${100 + Math.sin(r) * 80}`; };
    return `M ${p(von)} A 80 80 0 ${breite > 180 ? 1 : 0} 1 ${p(von + breite)}`;
}

function ringRunde() {
    const r = mini.runden[mini.runde];
    const art = RING[r] || RING.medium;
    mini.breite = art.breite;
    mini.tempo = art.tempo * (mini.runde % 2 ? -1 : 1); // jede zweite Runde andersherum
    // Ziel nicht direkt vor dem Zeiger
    mini.ziel = (mini.winkel + 90 + Math.random() * 180) % 360;
    $('ring-ziel').setAttribute('d', ringBogen(mini.ziel, mini.breite));
    $('ring-ziel').classList.remove('treffer');
    mini.seit = performance.now();
    miniStatus(`${mini.runde} / ${mini.runden.length} gesetzt`);
}

function startRing(d) {
    mini = { typ: 'ring', runden: Array.isArray(d.runden) && d.runden.length ? d.runden : ['medium'], runde: 0, winkel: 0, zeit: (d.zeit || 60) * 1000, last: performance.now() };
    $('mini-hint').textContent = 'Drück [Leertaste] oder [E], wenn der Zeiger im grünen Bereich ist. Keine Eile – der Zeiger dreht weiter. Daneben drücken zählt als Fehler.';
    ringRunde();
    mini.raf = requestAnimationFrame(ringLoop);
}

function ringLoop(t) {
    if (!mini || mini.typ !== 'ring') return;
    const dt = Math.min(0.05, (t - mini.last) / 1000);
    mini.last = t;
    if (!mini.pause) mini.winkel = (mini.winkel + mini.tempo * dt + 360) % 360;
    $('ring-zeiger').setAttribute('transform', `rotate(${mini.winkel} 100 100)`);
    const rest = Math.ceil((mini.zeit - (t - mini.seit)) / 1000);
    const z = $('ring-zeit');
    z.textContent = rest <= 15 ? `Noch ${Math.max(0, rest)} s` : '';
    z.className = 'ring-zeit' + (rest <= 15 ? ' warn' : '');
    if (rest <= 0 && !mini.fertig) {
        mini.fertig = true;
        shake();
        miniStatus('Zu lange gezögert!', 'bad');
        setTimeout(() => miniEnde({ ok: false, zeit: true }), 900);
        return;
    }
    mini.raf = requestAnimationFrame(ringLoop);
}

function ringDruck() {
    if (!mini || mini.typ !== 'ring' || mini.fertig || mini.pause) return;
    const im = ((mini.winkel - mini.ziel + 360) % 360) <= mini.breite;
    if (!im) {
        mini.fertig = true;
        shake();
        miniStatus('Daneben – verkantet!', 'bad');
        setTimeout(() => miniEnde({ ok: false }), 900);
        return;
    }
    $('ring-ziel').classList.add('treffer');
    mini.runde += 1;
    if (mini.runde >= mini.runden.length) {
        mini.fertig = true;
        miniStatus(`${mini.runde} / ${mini.runden.length} gesetzt`, 'good');
        setTimeout(() => miniEnde({ ok: true }), 600);
        return;
    }
    mini.pause = true; // kurz zeigen, dann nächste Runde
    setTimeout(() => { if (mini && mini.typ === 'ring') { mini.pause = false; ringRunde(); } }, 350);
}
$('ring').addEventListener('mousedown', ringDruck);

function startMini(d) {
    $('mini-title').textContent = d.titel || 'Arbeitsschritt';
    $('mini-kreuz').classList.toggle('hidden', d.typ !== 'kreuz');
    $('mini-fuellen').classList.toggle('hidden', d.typ !== 'fuellen');
    $('mini-ring').classList.toggle('hidden', d.typ !== 'ring');
    $('mini').classList.remove('hidden');
    if (d.typ === 'kreuz') startKreuz(d);
    else if (d.typ === 'ring') startRing(d);
    else startFuellen(d);
}

/* ---------------- Checkliste ---------------- */

let schritte = [];
function renderSchritte(aktuell) {
    const list = $('st-list');
    list.replaceChildren();
    const von = Math.max(0, aktuell - 3);
    const bis = Math.min(schritte.length, von + 7);
    for (let i = von; i < bis; i++) {
        const li = el('li', i < aktuell - 1 ? 'done' : i === aktuell - 1 ? 'cur' : '', schritte[i]);
        list.append(li);
    }
    $('st-count').textContent = `Schritt ${aktuell} / ${schritte.length}`;
    $('st-bar').style.width = ((aktuell - 1) / schritte.length) * 100 + '%';
}

/* ---------------- Nachrichten & Tasten ---------------- */

window.addEventListener('message', (e) => {
    const d = e.data || {};
    switch (d.action) {
        case 'mini': startMini(d.daten || {}); break;
        case 'schritte':
            if (!d.liste) { $('schritte').classList.add('hidden'); break; }
            schritte = d.liste;
            $('st-title').textContent = d.titel || 'Reparatur';
            $('st-fehler').textContent = 'Fehler: 0';
            $('st-fehler').className = '';
            $('schritte').classList.remove('hidden');
            renderSchritte(d.aktuell || 1);
            break;
        case 'schritteAktuell': renderSchritte(d.aktuell); break;
        case 'schritteFehler':
            $('st-fehler').textContent = `Fehler: ${d.fehler}`;
            $('st-fehler').className = 'bad';
            break;
    }
});

document.addEventListener('keydown', (e) => {
    if (mini) {
        if (e.key === 'Escape') return mini.fertig || mini.typ === 'ende' ? null : miniEnde({ abbruch: true });
        if (mini.typ === 'kreuz' && /^[1-9]$/.test(e.key)) return kreuzKlick(Number(e.key) - 1);
        if (mini.typ === 'ring' && (e.code === 'Space' || e.code === 'KeyE') && !e.repeat) { e.preventDefault(); return ringDruck(); }
        if (mini.typ === 'fuellen') {
            if (e.code === 'Space' && !e.repeat) { e.preventDefault(); giessen(true); }
            if (e.key === 'Enter') messstab();
        }
        return;
    }
});

document.addEventListener('keyup', (e) => {
    if (mini && e.code === 'Space') giessen(false);
});
