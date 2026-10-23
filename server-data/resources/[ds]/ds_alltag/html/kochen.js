// Koch-Minigame: Schritte nacheinander (Schneiden, Rühren, Braten, Abschmecken), Ergebnis 0–1 je Schritt
'use strict';

const $ = (s) => document.querySelector(s);
const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_alltag';
const post = (name, data) => fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data || {}) }).catch(() => {});
const zufall = (a, b) => a + Math.random() * (b - a);
const clamp = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v));
const warte = (ms) => new Promise((r) => setTimeout(r, ms));

let lauf = null;          // laufender Durchgang
let taste = null;         // Tastenhandler des aktuellen Schritts
const gedrueckt = {};     // gehaltene Tasten

const TITEL = { schneiden: '🔪 Schneiden', ruehren: '🥄 Rühren', braten: '🍳 Braten', abschmecken: '🧂 Abschmecken' };
const TASTEN = {
    schneiden: '<span><kbd>Leertaste</kbd>schneiden, wenn das Messer im grünen Feld ist</span>',
    ruehren: '<span><kbd>A</kbd><kbd>D</kbd>abwechselnd drücken</span>',
    braten: '<span><kbd>Leertaste</kbd>halten = mehr Hitze</span><span><kbd>E</kbd>wenden</span>',
    abschmecken: '<span><kbd>Leertaste</kbd>würzen, wenn der Zeiger im grünen Feld ist</span>',
};

function meldung(text, art) {
    const m = $('#meldung');
    m.textContent = text || '';
    m.className = art || '';
}
const bewertung = (v) => (v >= 0.8 ? 'gut' : v >= 0.45 ? 'mittel' : 'schlecht');

// Schleife mit Zeitdelta; fn(dt, t) gibt true zurück, wenn fertig
function schleife(fn) {
    return new Promise((res) => {
        let alt = performance.now();
        const start = alt;
        const tick = (jetzt) => {
            if (!lauf) return res(false);
            const dt = Math.min(0.05, (jetzt - alt) / 1000);
            alt = jetzt;
            if (fn(dt, (jetzt - start) / 1000)) return res(true);
            requestAnimationFrame(tick);
        };
        requestAnimationFrame(tick);
    });
}

// ---------- Schneiden: Messer pendelt, Leertaste im Feld ----------
async function schneiden(s) {
    const n = s.n || 4;
    $('#feld').innerHTML = `<div class="bahn"><div class="zone"></div><div class="messer">🔪</div></div><div class="schnitte">${'<i></i>'.repeat(n)}</div>`;
    const zone = $('#feld .zone'), messer = $('#feld .messer'), punkte = [...document.querySelectorAll('.schnitte i')];
    const werte = [];
    let pos = 0, richtung = 1, tempo = 0.75, z = 0, breite = 0.16, seit = 0;
    const neueZone = () => {
        breite = Math.max(0.08, 0.16 - werte.length * 0.012);
        z = zufall(breite / 2 + 0.05, 1 - breite / 2 - 0.05);
        zone.style.left = `${(z - breite / 2) * 100}%`; zone.style.width = `${breite * 100}%`;
        seit = 0;
    };
    const werten = (v, text) => {
        punkte[werte.length].className = bewertung(v);
        werte.push(v);
        meldung(text, bewertung(v));
        tempo += 0.08;
        if (werte.length < n) neueZone();
    };
    neueZone();
    taste = (k) => {
        if (k !== ' ' || werte.length >= n) return;
        const d = Math.abs(pos - z);
        if (d <= breite * 0.18) werten(1, 'Perfekter Schnitt!');
        else if (d <= breite / 2) werten(0.75, 'Sauber.');
        else werten(0, 'Daneben!');
    };
    $('#s-zeit').textContent = '';
    await schleife((dt) => {
        pos += richtung * tempo * dt;
        if (pos > 1) { pos = 1; richtung = -1; }
        if (pos < 0) { pos = 0; richtung = 1; }
        messer.style.left = `${pos * 100}%`;
        seit += dt;
        if (seit > 4 && werte.length < n) werten(0, 'Zu langsam!');
        $('#s-zeit').textContent = `${werte.length}/${n}`;
        return werte.length >= n;
    });
    return { wert: werte.reduce((a, b) => a + b, 0) / n };
}

// ---------- Rühren: A/D abwechselnd, Füllstand im Bereich halten ----------
async function ruehren(s) {
    const dauer = (s.dauer || 6000) / 1000;
    const von = 0.45, bis = 0.85;
    $('#feld').innerHTML = `<div class="bahn"><div class="fuellung"></div><div class="zone" style="left:${von * 100}%;width:${(bis - von) * 100}%;background:transparent"></div></div>`;
    const fuellung = $('#feld .fuellung');
    let stand = 0.2, letzte = null, gut = 0;
    taste = (k) => {
        if (k !== 'a' && k !== 'd') return;
        if (k !== letzte) { stand += 0.085; letzte = k; } else stand -= 0.03;
    };
    await schleife((dt, t) => {
        stand = clamp(stand - 0.38 * dt);
        fuellung.style.width = `${stand * 100}%`;
        const drin = stand >= von && stand <= bis;
        if (drin) gut += dt;
        fuellung.style.background = stand > 0.95 ? 'var(--bad)' : drin ? 'linear-gradient(90deg,var(--a1),var(--good))' : '';
        meldung(stand > 0.95 ? 'Es spritzt – langsamer!' : drin ? 'Gleichmäßig, gut so.' : stand < von ? 'Schneller rühren!' : '', drin ? 'gut' : 'mittel');
        $('#s-zeit').textContent = `${Math.max(0, dauer - t).toFixed(1)} s`;
        return t >= dauer;
    });
    return { wert: clamp(gut / dauer / 0.85) }; // 85 % der Zeit im Bereich = volle Punktzahl
}

// ---------- Braten: Hitze halten, rechtzeitig wenden ----------
async function braten(s) {
    const dauer = (s.dauer || 10000) / 1000;
    const breite = s.zone || 0.22;
    const mitte = 0.6;
    const von = mitte - breite / 2, bis = mitte + breite / 2, rot = 0.86;
    $('#feld').innerHTML = `<div class="hitze"><div class="zone" style="left:${von * 100}%;width:${breite * 100}%"></div><div class="rot" style="left:${rot * 100}%"></div><div class="zeiger"></div></div>
        <div class="pfanne"><span class="flamme">🔥</span><div class="garbalken"><div></div></div><span id="wenden-slot"></span></div>`;
    const zeiger = $('#feld .zeiger'), flamme = $('#feld .flamme'), gar = $('#feld .garbalken div'), slot = $('#wenden-slot');
    const wendezeiten = [];
    for (let i = 1; i <= (s.wenden || 0); i++) wendezeiten.push(dauer * i / ((s.wenden || 0) + 1) + zufall(-0.8, 0.8));
    let hitze = 0.2, drift = 0, gut = 0, heiss = 0, abzug = 0, wendeOffen = null;
    taste = (k) => {
        if (k === 'e' && wendeOffen !== null) {
            wendeOffen = null; slot.innerHTML = '';
            meldung('Gewendet!', 'gut');
        }
    };
    await schleife((dt, t) => {
        drift += zufall(-0.6, 0.6) * dt;
        drift = clamp(drift, -0.12, 0.12);
        hitze += (gedrueckt[' '] ? 0.42 : -0.3) * dt + drift * dt;
        hitze = clamp(hitze);
        zeiger.style.left = `${hitze * 100}%`;
        flamme.classList.toggle('an', !!gedrueckt[' ']);
        if (hitze >= von && hitze <= bis) gut += dt;
        else if (hitze < rot) gut += dt * 0.35; // zu kalt/zu warm: gart, aber nicht optimal
        if (hitze >= rot) heiss += dt;
        // Wenden
        if (wendezeiten.length && t >= wendezeiten[0]) {
            wendezeiten.shift();
            wendeOffen = t;
            slot.innerHTML = '<span class="wenden">Wenden! [E]</span>';
        }
        if (wendeOffen !== null && t - wendeOffen > 1.8) {
            wendeOffen = null; slot.innerHTML = '';
            abzug += 0.15; heiss += dauer * 0.12;
            meldung('Zu spät gewendet – eine Seite ist angebrannt!', 'schlecht');
        } else if (wendeOffen === null) {
            meldung(hitze >= rot ? 'Viel zu heiß – es qualmt!' : hitze > bis ? 'Etwas zu heiß' : hitze < von ? 'Zu wenig Hitze' : 'Perfekte Temperatur', hitze >= rot ? 'schlecht' : hitze >= von && hitze <= bis ? 'gut' : 'mittel');
        }
        gar.style.width = `${clamp(t / dauer) * 100}%`;
        $('#s-zeit').textContent = `${Math.max(0, dauer - t).toFixed(1)} s`;
        return t >= dauer;
    });
    flamme.classList.remove('an');
    return { wert: clamp(gut / dauer / 0.8 - abzug), heiss: clamp(heiss / dauer) };
}

// ---------- Abschmecken: ein Versuch im richtigen Moment ----------
async function abschmecken() {
    const breite = 0.1, z = zufall(0.2, 0.8);
    $('#feld').innerHTML = `<div class="bahn"><div class="zone" style="left:${(z - breite / 2) * 100}%;width:${breite * 100}%"></div><div class="zone kern" style="left:${(z - 0.015) * 100}%;width:3%"></div><div class="zeiger"></div></div>`;
    const zeiger = $('#feld .zeiger');
    let pos = 0, wert = null, phase = zufall(0, 6);
    taste = (k) => {
        if (k !== ' ' || wert !== null) return;
        const d = Math.abs(pos - z);
        wert = d <= 0.015 ? 1 : d <= breite / 2 ? 0.85 : clamp(1 - d / 0.3) * 0.6;
        meldung(wert >= 1 ? 'Genau richtig gewürzt!' : wert >= 0.8 ? 'Gut abgeschmeckt.' : wert > 0.2 ? 'Etwas fad …' : 'Versalzen!', bewertung(wert));
    };
    await schleife((dt, t) => {
        phase += dt * 2.1;
        pos = 0.5 + Math.sin(phase) * 0.48;
        if (wert === null) zeiger.style.left = `${pos * 100}%`;
        $('#s-zeit').textContent = wert === null ? `${Math.max(0, 6 - t).toFixed(1)} s` : '';
        if (wert === null && t > 6) { wert = 0.3; meldung('Ungewürzt – etwas fad.', 'mittel'); }
        return wert !== null;
    });
    await warte(700);
    return { wert };
}

const SCHRITTE = { schneiden, ruehren, braten, abschmecken };

async function starten(d) {
    lauf = d;
    $('#titel').textContent = d.titel + (d.portionen > 1 ? ` · ${d.portionen} Portionen` : '');
    $('#bild').src = d.bild;
    $('#punkte').innerHTML = d.schritte.map(() => '<i></i>').join('');
    $('#koch').classList.remove('hidden');
    const punkte = [...document.querySelectorAll('#punkte i')];
    const werte = [];
    let heiss = 0;
    for (let i = 0; i < d.schritte.length; i++) {
        const s = d.schritte[i];
        punkte[i].className = 'aktiv';
        $('#s-titel').textContent = TITEL[s.typ] || s.typ;
        $('#s-text').textContent = s.text || '';
        $('#tasten').innerHTML = TASTEN[s.typ] + '<span><kbd>Esc</kbd>abbrechen</span>';
        meldung('');
        const fn = SCHRITTE[s.typ];
        const r = fn ? await fn(s) : { wert: 1 };
        taste = null;
        if (!lauf) return; // abgebrochen
        werte.push(r.wert);
        heiss = Math.max(heiss, r.heiss || 0);
        punkte[i].className = bewertung(r.wert);
        await warte(500);
    }
    // Vorschau des Ergebnisses (der Server rechnet verbindlich)
    const schnitt = werte.reduce((a, b) => a + b, 0) / Math.max(1, werte.length);
    const g = d.grenzen || {};
    const verbrannt = schnitt < (g.schnitt ?? 0.25) || heiss > (g.heiss ?? 0.35);
    const q = schnitt >= (g.sterne?.[1] ?? 0.85) ? 3 : schnitt >= (g.sterne?.[0] ?? 0.6) ? 2 : 1;
    $('#s-titel').textContent = 'Fertig';
    $('#s-text').textContent = '';
    $('#s-zeit').textContent = '';
    $('#tasten').innerHTML = '';
    meldung('');
    $('#feld').innerHTML = verbrannt
        ? '<div class="ergebnis verbrannt"><div class="sterne">💨</div><b>Angebrannt …</b><span class="muted">Das nächste Mal weniger Hitze und rechtzeitig wenden.</span></div>'
        : `<div class="ergebnis"><div class="sterne">${'★'.repeat(q)}${'☆'.repeat(3 - q)}</div><b>${['Essbar', 'Lecker', 'Hervorragend'][q - 1]}</b></div>`;
    await warte(1800);
    beenden({ werte, heiss });
}

function beenden(erg) {
    lauf = null;
    taste = null;
    $('#koch').classList.add('hidden');
    post('fertig', erg);
}

window.addEventListener('message', (e) => {
    const d = e.data;
    if (d && d.typ === 'start') starten(d);
});

const norm = (e) => (e.key === ' ' || e.code === 'Space' ? ' ' : (e.key || '').toLowerCase());
window.addEventListener('keydown', (e) => {
    if (!lauf) return;
    const k = norm(e);
    if (k === 'escape') return beenden({ abbruch: true });
    if (e.repeat) { gedrueckt[k] = true; return; }
    gedrueckt[k] = true;
    if (taste) taste(k);
    e.preventDefault();
});
window.addEventListener('keyup', (e) => { gedrueckt[norm(e)] = false; });
