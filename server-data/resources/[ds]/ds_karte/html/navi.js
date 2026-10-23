// Navi: Route über das gescannte Straßennetz (A*), Abbiegehinweise, Neuberechnung beim Verlassen der Route.
// Gemerkte Orte und „Standort senden“ nur, wenn das Elternfenster es anbietet (Handy: Nachricht 'faehig').
'use strict';

const ELTERN = { orte: false, teilen: false };
let ORTE = [];                 // [{ id, name, x, y }] vom Handy
let route = null;              // { knoten: [], cum: [], laenge, dauer, schritte: [], ziel: {x,y,name} }
let navi = null;               // { pos: Index in route.knoten, zuletztNeu: ms }
let adj = null;                // Nachbarliste je Knoten: [[j, kante], ...]

// Gewichtung: Hauptstraßen bevorzugen (wie ein echtes Navi), Feldwege meiden; Tempo für die Fahrzeit
const KOSTEN = [1.8, 1.0, 0.85, 0.7];   // weg, neben, haupt, autobahn
const TEMPO = [25, 45, 60, 100];        // km/h

function netzBauen() {
    if (adj || !kanten) return;
    const n = D.knoten.length / 4;
    adj = Array.from({ length: n }, () => []);
    for (let e = 0; e < kanten.a.length; e++) { adj[kanten.a[e]].push([kanten.b[e], e]); adj[kanten.b[e]].push([kanten.a[e], e]); }
}

function naechsteKnoten(x, y, anzahl = 4, max = 400) {
    const k = D.knoten; const out = [];
    const gx = Math.floor(x / 50), gy = Math.floor(y / 50);
    for (let r = 1; r <= Math.ceil(max / 50) && out.length < anzahl; r += 2) {
        out.length = 0;
        for (let a = -r; a <= r; a++) for (let b = -r; b <= r; b++) {
            for (const i of (knotenGitter.get((gx + a) * 100000 + gy + b) || [])) if (adj[i].length) out.push([i, Math.hypot(k[i * 4] - x, k[i * 4 + 1] - y)]);
        }
    }
    return out.sort((p, q) => p[1] - q[1]).slice(0, anzahl).map((p) => p[0]);
}

// A* mit binärem Heap
function aStern(start, ziele) {
    const k = D.knoten; const zielSet = new Set(ziele);
    const zx = k[ziele[0] * 4], zy = k[ziele[0] * 4 + 1];
    const h = (i) => Math.hypot(k[i * 4] - zx, k[i * 4 + 1] - zy) * 0.7;
    const g = new Map([[start, 0]]); const von = new Map(); const fertig = new Set();
    const heap = [[h(start), start]];
    const push = (f, i) => { heap.push([f, i]); let c = heap.length - 1; while (c > 0) { const p = (c - 1) >> 1; if (heap[p][0] <= heap[c][0]) break; [heap[p], heap[c]] = [heap[c], heap[p]]; c = p; } };
    const pop = () => { const top = heap[0]; const last = heap.pop(); if (heap.length) { heap[0] = last; let c = 0; for (;;) { const l = c * 2 + 1, r = l + 1; let m = c; if (l < heap.length && heap[l][0] < heap[m][0]) m = l; if (r < heap.length && heap[r][0] < heap[m][0]) m = r; if (m === c) break; [heap[m], heap[c]] = [heap[c], heap[m]]; c = m; } } return top; };
    let schritte = 0;
    while (heap.length && schritte++ < 400000) {
        const [, i] = pop();
        if (fertig.has(i)) continue;
        if (zielSet.has(i)) { const weg = [i]; let c = i; while (von.has(c)) { c = von.get(c); weg.push(c); } return weg.reverse(); }
        fertig.add(i);
        const gi = g.get(i);
        for (const [j, e] of adj[i]) {
            if (fertig.has(j)) continue;
            const o = e * 4; const l = Math.hypot(kanten.xy[o + 2] - kanten.xy[o], kanten.xy[o + 3] - kanten.xy[o + 1]);
            const nj = gi + l * KOSTEN[kanten.klasse[e]];
            if (nj < (g.get(j) ?? Infinity)) { g.set(j, nj); von.set(j, i); push(nj + h(j), j); }
        }
    }
    return null;
}

function kanteZwischen(i, j) { for (const [n, e] of adj[i]) if (n === j) return e; return -1; }
const richtung = (dx, dy) => Math.atan2(dx, dy) * 180 / Math.PI; // 0 = Norden, im Uhrzeigersinn

function routeBerechnen(vonX, vonY, nachX, nachY, name) {
    if (!D || !D.knoten) return null;
    netzBauen();
    const starts = naechsteKnoten(vonX, vonY); const ziele = naechsteKnoten(nachX, nachY);
    if (!starts.length || !ziele.length) return null;
    let weg = null;
    for (const s of starts) { weg = aStern(s, ziele); if (weg) break; }
    if (!weg || weg.length < 2) return null;
    const k = D.knoten;
    const cum = [0]; let dauer = 0;
    for (let i = 1; i < weg.length; i++) {
        const l = Math.hypot(k[weg[i] * 4] - k[weg[i - 1] * 4], k[weg[i] * 4 + 1] - k[weg[i - 1] * 4 + 1]);
        cum.push(cum[i - 1] + l);
        const e = kanteZwischen(weg[i - 1], weg[i]);
        dauer += l / (TEMPO[e >= 0 ? kanten.klasse[e] : 1] / 3.6);
    }
    return { knoten: weg, cum, laenge: cum[cum.length - 1], dauer, schritte: manoever(weg, cum), ziel: { x: nachX, y: nachY, name } };
}

// Abbiegehinweise: Straßenwechsel mit Winkel (kurze Kreuzungsstücke < 25 m werden übersprungen)
function manoever(weg, cum) {
    const k = D.knoten; const strasse = (i) => k[weg[i] * 4 + 2];
    const abschnitte = [];
    for (let i = 0; i < weg.length; i++) {
        const s = strasse(i); const a = abschnitte[abschnitte.length - 1];
        if (a && a.s === s) a.bis = i; else abschnitte.push({ s, von: i, bis: i });
    }
    const lang = abschnitte.filter((a, idx) => idx === 0 || idx === abschnitte.length - 1 || cum[a.bis] - cum[a.von] >= 25 || !D.strassen[a.s - 1]);
    const out = [];
    for (let n = 1; n < lang.length; n++) {
        const a = lang[n - 1], b = lang[n];
        if (a.s === b.s) continue;
        const i = b.von;
        const p = weg[Math.max(0, i - 3)], q = weg[i], r = weg[Math.min(weg.length - 1, i + 3)];
        const h1 = richtung(k[q * 4] - k[p * 4], k[q * 4 + 1] - k[p * 4 + 1]);
        const h2 = richtung(k[r * 4] - k[q * 4], k[r * 4 + 1] - k[q * 4 + 1]);
        let d = ((h2 - h1 + 540) % 360) - 180;
        const art = Math.abs(d) < 25 ? 'gerade' : Math.abs(d) > 150 ? 'wenden' : d > 0 ? (d > 60 ? 'rechts' : 'leicht-rechts') : (d < -60 ? 'links' : 'leicht-links');
        out.push({ i, art, strasse: D.strassen[b.s - 1] || '' });
    }
    out.push({ i: weg.length - 1, art: 'ziel', strasse: '' });
    return out;
}

const PFEIL = {
    gerade: 'M12 3l5 6h-3.5v12h-3V9H7z', rechts: 'M6 21V11a4 4 0 0 1 4-4h6.5V3.5L22 9l-5.5 5.5V11H10v10z', links: 'M18 21V11a4 4 0 0 0-4-4H7.5V3.5L2 9l5.5 5.5V11H14v10z',
    'leicht-rechts': 'M8 21v-8.5a3 3 0 0 1 .9-2.1l5.3-5.3L12 3h8v8l-2.1-2.2-5.3 5.3a1 1 0 0 0-.3.7V21z', 'leicht-links': 'M16 21v-8.5a3 3 0 0 0-.9-2.1L9.8 5.1 12 3H4v8l2.1-2.2 5.3 5.3c.2.2.3.4.3.7V21z',
    wenden: 'M17 21V9a5 5 0 0 0-10 0v4H3.5L8.5 19l5-6H10V9a2 2 0 0 1 4 0v12z', ziel: 'M5 3h2v18H5zm3 1h11l-2.5 4L19 12H8z',
};
const TEXT = { gerade: 'Geradeaus weiter', rechts: 'Rechts abbiegen', links: 'Links abbiegen', 'leicht-rechts': 'Leicht rechts halten', 'leicht-links': 'Leicht links halten', wenden: 'Wenden', ziel: 'Ziel erreicht' };
const meterText = (m) => (m >= 1000 ? `${(m / 1000).toFixed(1).replace('.', ',')} km` : `${Math.max(10, Math.round(m / 10) * 10)} m`);
const dauerText = (s) => (s < 60 ? '< 1 Min.' : s < 3600 ? `${Math.round(s / 60)} Min.` : `${Math.floor(s / 3600)} Std. ${Math.round((s % 3600) / 60)} Min.`);

// ------------------------------------------------------------------ Zeichnen
function naviZeichnen() {
    if (!route) return;
    const k = D.knoten; const ab = navi ? navi.pos : 0;
    const pfad = (von) => { ctx.beginPath(); for (let i = von; i < route.knoten.length; i++) { const n = route.knoten[i]; const [x, y] = W2S(k[n * 4], k[n * 4 + 1]); if (i === von) ctx.moveTo(x, y); else ctx.lineTo(x, y); } };
    const breite = Math.max(4, 11 * V.s);
    ctx.lineCap = 'round'; ctx.lineJoin = 'round';
    pfad(ab); ctx.strokeStyle = '#0657b8'; ctx.lineWidth = breite + 3; ctx.stroke();
    pfad(ab); ctx.strokeStyle = '#2f8cff'; ctx.lineWidth = breite; ctx.stroke();
    const z = route.knoten[route.knoten.length - 1]; const [zx, zy] = W2S(k[z * 4], k[z * 4 + 1]);
    ctx.fillStyle = '#fff'; ctx.strokeStyle = '#0657b8'; ctx.lineWidth = 3; ctx.beginPath(); ctx.arc(zx, zy, 7, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
}

// ------------------------------------------------------------------ Vorschau und Navigation
const panel = $('#navi-panel'); const banner = $('#navi-banner');

function routeVorschau(x, y, name) {
    if (!ich) { panelZeigen('<b>Kein Standort</b><span>Deine Position ist noch nicht bekannt.</span>', [['OK', panelZu]]); return; }
    const r = routeBerechnen(ich.x, ich.y, x, y, name);
    if (!r) {
        panelZeigen(`<b>Keine Route gefunden</b><span>${esc(name)} ist über das Straßennetz nicht erreichbar. Wegpunkt trotzdem setzen?</span>`,
            [['Wegpunkt', () => { wegpunktSetzen(x, y, name); panelZu(); }, true], ['Abbrechen', panelZu]]);
        return;
    }
    route = r; navi = null;
    const k = D.knoten; let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    for (const n of r.knoten) { x0 = Math.min(x0, k[n * 4]); x1 = Math.max(x1, k[n * 4]); y0 = Math.min(y0, k[n * 4 + 1]); y1 = Math.max(y1, k[n * 4 + 1]); }
    fliegeZu((x0 + x1) / 2, (y0 + y1) / 2, Math.min(1.2, Math.min(cv.clientWidth / (x1 - x0 + 200), (cv.clientHeight * 0.6) / (y1 - y0 + 200))));
    panelZeigen(`<div class="n-zeile"><b>${esc(dauerText(r.dauer))}</b><span>${esc(meterText(r.laenge))}</span></div><span>nach ${esc(name)}</span>`,
        [['Los', naviStart, true], ['Abbrechen', routeEnde]]);
}

function panelZeigen(html, knoepfe) {
    panel.innerHTML = `<div class="n-info">${html}</div><div class="k-knoepfe">${knoepfe.map(([t], i) => `<button data-i="${i}" class="${knoepfe[i][2] ? 'primaer' : ''}">${esc(t)}</button>`).join('')}</div>`;
    panel.classList.remove('weg');
    panel.querySelectorAll('button').forEach((b) => { b.onclick = knoepfe[Number(b.dataset.i)][1]; });
}
function panelZu() { panel.classList.add('weg'); }

function naviStart() {
    if (!route) return;
    navi = { pos: 0, zuletztNeu: 0 };
    wegpunktSetzen(route.ziel.x, route.ziel.y, route.ziel.name);
    document.body.classList.add('navigiert');
    folgen = true; $('#ich').classList.add('folgt');
    if (ich) { V.cx = ich.x; V.cy = ich.y; } V.s = Math.max(V.s, 0.7);
    window.parent.postMessage({ quelle: 'ds_karte', typ: 'navi', an: true }, '*');
    naviAnzeigen(); neu();
}

function routeEnde() {
    route = null; navi = null; panelZu(); banner.classList.add('weg');
    if (document.body.classList.contains('navigiert')) window.parent.postMessage({ quelle: 'ds_karte', typ: 'navi', an: false }, '*');
    document.body.classList.remove('navigiert'); neu();
}

// Fortschritt entlang der Route, Neuberechnung bei Abweichung > 45 m
function naviPosition() {
    if (!navi || !route || !ich) return;
    const k = D.knoten; let best = navi.pos, bd = Infinity;
    for (let i = navi.pos; i < Math.min(route.knoten.length, navi.pos + 60); i++) {
        const n = route.knoten[i]; const d = Math.hypot(k[n * 4] - ich.x, k[n * 4 + 1] - ich.y);
        if (d < bd) { bd = d; best = i; }
    }
    if (bd > 45 && Date.now() - navi.zuletztNeu > 4000) {
        navi.zuletztNeu = Date.now();
        const r = routeBerechnen(ich.x, ich.y, route.ziel.x, route.ziel.y, route.ziel.name);
        if (r) { route = r; navi.pos = 0; banner.classList.add('neu'); setTimeout(() => banner.classList.remove('neu'), 900); }
    } else navi.pos = best;
    const z = route.ziel;
    if (Math.hypot(z.x - ich.x, z.y - ich.y) < 30 || navi.pos >= route.knoten.length - 1) {
        panelZeigen(`<b>Ziel erreicht</b><span>${esc(z.name)}</span>`, [['Fertig', routeEnde, true]]);
        banner.classList.add('weg'); navi = null; document.body.classList.remove('navigiert');
        window.parent.postMessage({ quelle: 'ds_karte', typ: 'navi', an: false, angekommen: true }, '*');
        return;
    }
    naviAnzeigen();
}

function naviAnzeigen() {
    const r = route; const pos = navi.pos;
    const naechster = r.schritte.find((s) => s.i > pos) || r.schritte[r.schritte.length - 1];
    const bis = r.cum[naechster.i] - r.cum[pos];
    const rest = r.laenge - r.cum[pos];
    const restDauer = r.dauer * (rest / Math.max(1, r.laenge));
    const danach = r.schritte[r.schritte.indexOf(naechster) + 1];
    banner.innerHTML = `<svg viewBox="0 0 24 24"><path d="${PFEIL[naechster.art]}" fill="currentColor"/></svg>
        <div><b>${esc(meterText(bis))}</b><span>${esc(naechster.art === 'ziel' ? r.ziel.name : `${TEXT[naechster.art]}${naechster.strasse ? ` · ${naechster.strasse}` : ''}`)}</span>
        ${danach && bis < 150 ? `<small>Danach: ${esc(TEXT[danach.art])}</small>` : ''}</div>`;
    banner.classList.remove('weg');
    window.parent.postMessage({ quelle: 'ds_karte', typ: 'naviHinweis', pfeil: PFEIL[naechster.art], meter: meterText(bis),
        text: naechster.art === 'ziel' ? r.ziel.name : `${TEXT[naechster.art]}${naechster.strasse ? ` · ${naechster.strasse}` : ''}`, rest: `${dauerText(restDauer)} · ${meterText(rest)}` }, '*');
    panelZeigen(`<div class="n-zeile"><b>${esc(dauerText(restDauer))}</b><span>${esc(meterText(rest))}</span></div>`, [['Beenden', routeEnde]]);
}

// ------------------------------------------------------------------ Gemerkte Orte, Ziel von außen
function orteZeigen() {
    if (!ORTE.length || document.activeElement !== suche) { treffer.classList.add('weg'); return; }
    treffer.innerHTML = ORTE.map((o, i) => `<div class="treffer" data-o="${i}"><span class="t-icon" style="background:${o.name === 'Zuhause' ? '#30d158' : o.name === 'Arbeit' ? '#ff9f0a' : '#0a84ff'}">${o.name === 'Zuhause' ? '⌂' : o.name === 'Arbeit' ? '▣' : '★'}</span>
        <div>${esc(o.name)}<small>${esc(ortText(zoneAn(o.x, o.y)))}</small></div><button class="t-weg" data-weg="${o.id}" title="Entfernen">✕</button></div>`).join('');
    treffer.classList.remove('weg');
    treffer.querySelectorAll('[data-o]').forEach((el) => { el.onclick = (e) => {
        if (e.target.dataset.weg) { window.parent.postMessage({ quelle: 'ds_karte', typ: 'ortLoeschen', id: Number(e.target.dataset.weg) }, '*'); ORTE = ORTE.filter((x) => String(x.id) !== e.target.dataset.weg); orteZeigen(); return; }
        const o = ORTE[Number(el.dataset.o)]; treffer.classList.add('weg'); suche.blur(); zielZeigen(o.x, o.y, o.name);
    }; });
}
suche.addEventListener('focus', () => { if (!suche.value) orteZeigen(); });

function ortMerken(x, y, titel) {
    panelZeigen('<b>Ort merken als …</b>', [
        ['Zuhause', () => merken('Zuhause'), true], ['Arbeit', () => merken('Arbeit')], [titel.length > 18 ? 'Favorit' : titel, () => merken(titel)], ['✕', panelZu],
    ]);
    function merken(name) { window.parent.postMessage({ quelle: 'ds_karte', typ: 'ortMerken', name, x, y }, '*'); panelZeigen(`<b>Gemerkt</b><span>${esc(name)}</span>`, [['OK', panelZu, true]]); }
}

function zielZeigen(x, y, text) {
    if (x == null || y == null) return;
    if (navi) { // während der Navigation: neues Ziel bestätigen
        panelZeigen(`<b>${esc(text || 'Standort')}</b><span>Navigation zu diesem Ziel starten?</span>`,
            [['Neue Route', () => { routeEnde(); routeVorschau(x, y, text || 'Standort'); }, true], ['Abbrechen', naviAnzeigen]]);
        return;
    }
    markiert = { typ: 'punkt', x, y };
    fliegeZu(x, y, Math.max(V.s, 0.5));
    info(text || 'Standort', ortText(zoneAn(x, y)), x, y);
}
