// Karte: zeichnet Gelände, Wasser, Straßen, Straßennamen und PLZ-Gebiete aus data/karte.json (Kartenscan).
// Eingebettet als iframe (Handy, Tablet). Nachrichten vom Elternfenster: position, wegpunkt, dunkel.
// Nachrichten ans Elternfenster: { quelle: 'ds_karte', typ: 'wegpunkt', x, y, text } bzw. typ 'plzWegpunkt'.
'use strict';

const Q = new URLSearchParams(location.search);
document.documentElement.style.setProperty('--oben', `${Number(Q.get('oben') || 0)}px`);
document.documentElement.style.setProperty('--unten', `${Number(Q.get('unten') || 0)}px`);
if (Q.get('dunkel') === '1') document.body.classList.add('dunkel');

const $ = (s) => document.querySelector(s);
const esc = (t) => String(t ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const cv = $('#karte');
const ctx = cv.getContext('2d');

const FARBEN = {
    hell: {
        land: [242, 239, 233], berg: [214, 222, 200], wasser: '#a8d4f5', wasserRgb: [168, 212, 245], text: '#45454a', halo: 'rgba(255,255,255,0.92)',
        weg: '#dcd7cc', neben: '#ffffff', nebenRand: '#d6d1c7', haupt: '#ffffff', hauptRand: '#c9c3b6', autobahn: '#fcd46b', autobahnRand: '#d9a73c',
        plz: 'rgba(124,92,255,0.55)', plzText: '#6a4fd8', markiert: '#0a84ff',
    },
    dunkel: {
        land: [33, 35, 41], berg: [40, 46, 42], wasser: '#0f2b48', wasserRgb: [15, 43, 72], text: '#d4d4da', halo: 'rgba(29,31,36,0.92)',
        weg: '#33363d', neben: '#40444d', nebenRand: '#2a2c32', haupt: '#575c68', hauptRand: '#2a2c32', autobahn: '#a7843a', autobahnRand: '#5b4a24',
        plz: 'rgba(160,140,255,0.5)', plzText: '#b3a4ff', markiert: '#3d9bff',
    },
};
const BREITE = { weg: 3, neben: 6, haupt: 9, autobahn: 12 }; // Meter (Autobahnen haben mehrere Knotenreihen)
const KLASSEN = ['weg', 'neben', 'haupt', 'autobahn'];

let D = null;          // Kartendaten
let PLZ = {};          // Zone → { plz, ort, teil }
let V = { cx: 0, cy: 1500, s: 0.05 }; // Mitte (Welt), Pixel je Meter
let ich = null, wegpunkt = null, folgen = false, markiert = null;
let dirty = true;
const F = () => FARBEN[document.body.classList.contains('dunkel') ? 'dunkel' : 'hell'];

// ------------------------------------------------------------------ Aufbereitung
let gelaende = null;        // Offscreen-Canvas
let strassenKlasse = [];    // je Straße
let kanten = null;          // Float32Array x1,y1,x2,y2 / Uint8Array klasse / Int32Array strasse
let kantenEimer = new Map(); // Zellschlüssel → Kanten-Indizes
let knotenGitter = new Map();
let zonenGrenzen = [];      // [x1,y1,x2,y2,zi1,zi2]
let zonenMitte = {};        // Zone → {x,y}
let beschriftungen = [];    // Straßennamen-Anker
let strassenInfo = [];      // je Straße: { name, x, y, minX.., knoten: [] }
const EIMER = 400;

function strassenTyp(name) {
    if (!name) return 'weg';
    if (/(fwy|freeway|hwy|highway|route\s*\d+|interstate)\b/i.test(name)) return 'autobahn';
    if (/(blvd|boulevard|ave|avenue|pkwy|parkway|way)\b/i.test(name)) return 'haupt';
    return 'neben';
}

// Wasser: im Scan erkannt (-9999) oder Höhe ≤ 0 (über dem Meer liefert die Höhenkarte 0)
const istWasser = (v) => v === -9999 || v <= 0;

function gelaendeBauen() {
    const r = D.raster; const f = F();
    const c = document.createElement('canvas'); c.width = r.nx; c.height = r.ny;
    const g = c.getContext('2d'); const img = g.createImageData(r.nx, r.ny);
    const h = (i, j) => { i = Math.max(0, Math.min(r.nx - 1, i)); j = Math.max(0, Math.min(r.ny - 1, j)); const v = r.hoehe[j * r.nx + i]; return istWasser(v) ? 0 : v; };
    for (let j = 0; j < r.ny; j++) {
        for (let i = 0; i < r.nx; i++) {
            const v = r.hoehe[j * r.nx + i];
            const o = ((r.ny - 1 - j) * r.nx + i) * 4;
            let rgb;
            if (istWasser(v)) rgb = f.wasserRgb;
            else {
                // Schummerung (Licht von Nordwest) + Höhenfärbung
                const dx = h(i + 1, j) - h(i - 1, j); const dy = h(i, j + 1) - h(i, j - 1);
                const licht = Math.max(-0.1, Math.min(0.1, (-dx + dy) / (4 * r.schritt) * 0.5)); // dezent (Höhenkarte enthält auch Gebäudedächer)
                const t = Math.max(0, Math.min(1, (v - 60) / 700)) * 0.8;
                rgb = f.land.map((a, k) => (a + (f.berg[k] - a) * t) * (1 + licht));
            }
            img.data[o] = rgb[0]; img.data[o + 1] = rgb[1]; img.data[o + 2] = rgb[2]; img.data[o + 3] = 255;
        }
    }
    g.putImageData(img, 0, 0);
    // 4-fach hochskalieren (bilinear), damit die 50-m-Rasterzellen nicht als Blöcke sichtbar sind
    const gross = document.createElement('canvas'); gross.width = r.nx * 4; gross.height = r.ny * 4;
    const gg = gross.getContext('2d'); gg.imageSmoothingEnabled = true; gg.imageSmoothingQuality = 'high';
    gg.drawImage(c, 0, 0, gross.width, gross.height);
    gelaende = gross;
}

function zonenBauen() {
    const r = D.raster;
    zonenGrenzen = [];
    const summe = {};
    for (let j = 0; j < r.ny; j++) {
        for (let i = 0; i < r.nx; i++) {
            const z = r.zone[j * r.nx + i];
            const x = D.bereich.x0 + i * r.schritt; const y = D.bereich.y0 + j * r.schritt;
            const name = r.zonen[z - 1];
            if (PLZ[name] && !istWasser(r.hoehe[j * r.nx + i])) { const s = summe[name] || (summe[name] = { x: 0, y: 0, n: 0, pkt: [] }); s.x += x; s.y += y; s.n++; s.pkt.push([x, y]); }
            const halb = r.schritt / 2;
            if (i + 1 < r.nx) { const z2 = r.zone[j * r.nx + i + 1]; if (z2 !== z && (PLZ[name] || PLZ[r.zonen[z2 - 1]])) zonenGrenzen.push([x + halb, y - halb, x + halb, y + halb]); }
            if (j + 1 < r.ny) { const z2 = r.zone[(j + 1) * r.nx + i]; if (z2 !== z && (PLZ[name] || PLZ[r.zonen[z2 - 1]])) zonenGrenzen.push([x - halb, y + halb, x + halb, y + halb]); }
        }
    }
    zonenMitte = {};
    for (const [name, s] of Object.entries(summe)) {
        const mx = s.x / s.n, my = s.y / s.n;
        let best = s.pkt[0], bd = Infinity;
        for (const p of s.pkt) { const d = (p[0] - mx) ** 2 + (p[1] - my) ** 2; if (d < bd) { bd = d; best = p; } }
        zonenMitte[name] = { x: best[0], y: best[1], n: s.n };
    }
}

function strassenBauen() {
    const k = D.knoten; const n = k.length / 4;
    strassenKlasse = D.strassen.map(strassenTyp);
    const key = (gx, gy) => gx * 100000 + gy;
    knotenGitter = new Map();
    for (let i = 0; i < n; i++) {
        const gk = key(Math.floor(k[i * 4] / 50), Math.floor(k[i * 4 + 1] / 50));
        (knotenGitter.get(gk) || knotenGitter.set(gk, []).get(gk)).push(i);
    }
    const nachbarn = (i, r) => {
        const x = k[i * 4], y = k[i * 4 + 1]; const out = [];
        const gx = Math.floor(x / 50), gy = Math.floor(y / 50);
        for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) {
            const l = knotenGitter.get(key(gx + a, gy + b)); if (!l) continue;
            for (const j of l) { if (j === i) continue; const d = Math.hypot(k[j * 4] - x, k[j * 4 + 1] - y); if (d <= r) out.push([j, d]); }
        }
        return out.sort((p, q) => p[1] - q[1]);
    };
    const set = new Set(); const liste = [];
    const add = (a, b) => { const lo = Math.min(a, b), hi = Math.max(a, b); const id = lo * n + hi; if (!set.has(id)) { set.add(id); liste.push(lo, hi); } };
    for (let i = 0; i < n; i++) {
        const si = k[i * 4 + 2];
        const nb = nachbarn(i, 48);
        const gleich = nb.filter(([j]) => k[j * 4 + 2] === si);
        if (gleich.length) {
            const [a] = gleich[0]; add(i, a);
            const ax = k[a * 4] - k[i * 4], ay = k[a * 4 + 1] - k[i * 4 + 1];
            const gegen = gleich.find(([j]) => (k[j * 4] - k[i * 4]) * ax + (k[j * 4 + 1] - k[i * 4 + 1]) * ay < 0);
            if (gegen) add(i, gegen[0]);
        }
        const anders = nb.find(([j, d]) => d < 18 && k[j * 4 + 2] !== si);
        if (anders) add(i, anders[0]);
    }
    const m = liste.length / 2;
    kanten = { xy: new Float32Array(m * 4), klasse: new Uint8Array(m), strasse: new Int32Array(m), weg: new Uint8Array(m), a: new Int32Array(m), b: new Int32Array(m) };
    kantenEimer = new Map();
    for (let e = 0; e < m; e++) {
        const a = liste[e * 2], b = liste[e * 2 + 1];
        const x1 = k[a * 4], y1 = k[a * 4 + 1], x2 = k[b * 4], y2 = k[b * 4 + 1];
        kanten.xy.set([x1, y1, x2, y2], e * 4); kanten.a[e] = a; kanten.b[e] = b;
        const sa = k[a * 4 + 2], sb = k[b * 4 + 2];
        const ka = KLASSEN.indexOf(strassenKlasse[sa - 1]), kb = KLASSEN.indexOf(strassenKlasse[sb - 1]);
        kanten.klasse[e] = (k[a * 4 + 3] && k[b * 4 + 3]) ? 0 : Math.max(1, Math.min(ka, kb));
        kanten.strasse[e] = sa === sb ? sa : 0;
        const ek = key(Math.floor((x1 + x2) / 2 / EIMER), Math.floor((y1 + y2) / 2 / EIMER));
        (kantenEimer.get(ek) || kantenEimer.set(ek, []).get(ek)).push(e);
    }
    // Straßen: Mitte, Ausdehnung, Beschriftungsanker je 500-m-Zelle
    strassenInfo = D.strassen.map((name) => ({ name, knoten: [], minX: Infinity, minY: Infinity, maxX: -Infinity, maxY: -Infinity }));
    for (let i = 0; i < n; i++) {
        const s = strassenInfo[k[i * 4 + 2] - 1]; if (!s) continue;
        const x = k[i * 4], y = k[i * 4 + 1];
        s.knoten.push(i); s.minX = Math.min(s.minX, x); s.maxX = Math.max(s.maxX, x); s.minY = Math.min(s.minY, y); s.maxY = Math.max(s.maxY, y);
    }
    beschriftungen = [];
    strassenInfo.forEach((s, idx) => {
        if (!s.name || s.knoten.length < 3) return;
        const zellen = new Map();
        for (const i of s.knoten) { const zk = key(Math.floor(k[i * 4] / 500), Math.floor(k[i * 4 + 1] / 500)); (zellen.get(zk) || zellen.set(zk, []).get(zk)).push(i); }
        for (const l of zellen.values()) {
            if (l.length < 3) continue;
            let mx = 0, my = 0; for (const i of l) { mx += k[i * 4]; my += k[i * 4 + 1]; } mx /= l.length; my /= l.length;
            let sxx = 0, syy = 0, sxy = 0; for (const i of l) { const dx = k[i * 4] - mx, dy = k[i * 4 + 1] - my; sxx += dx * dx; syy += dy * dy; sxy += dx * dy; }
            const ang = 0.5 * Math.atan2(2 * sxy, sxx - syy);
            const laenge = Math.sqrt(Math.max(sxx, syy) / l.length) * 3.4;
            // nächster echter Knoten zur Mitte (Kurven)
            let best = l[0], bd = Infinity; for (const i of l) { const d = (k[i * 4] - mx) ** 2 + (k[i * 4 + 1] - my) ** 2; if (d < bd) { bd = d; best = i; } }
            beschriftungen.push({ x: k[best * 4], y: k[best * 4 + 1], ang, laenge, strasse: idx, klasse: KLASSEN.indexOf(strassenKlasse[idx]) });
        }
    });
    beschriftungen.sort((a, b) => b.klasse - a.klasse || b.laenge - a.laenge);
}

// ------------------------------------------------------------------ Zeichnen
const W2S = (x, y) => [(x - V.cx) * V.s + cv.clientWidth / 2, (V.cy - y) * V.s + cv.clientHeight / 2];
const S2W = (px, py) => [(px - cv.clientWidth / 2) / V.s + V.cx, V.cy - (py - cv.clientHeight / 2) / V.s];

function sichtbar() {
    const [x0, y1] = S2W(0, 0); const [x1, y0] = S2W(cv.clientWidth, cv.clientHeight);
    return { x0, y0, x1, y1 };
}

function zeichnen() {
    dirty = false;
    if (EXPORT && !window.exportFertig && cv.style.position !== 'static') return;
    const w = cv.clientWidth, h = cv.clientHeight; const dpr = window.devicePixelRatio || 1;
    if (cv.width !== Math.round(w * dpr) || cv.height !== Math.round(h * dpr)) { cv.width = Math.round(w * dpr); cv.height = Math.round(h * dpr); }
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    const f = F();
    ctx.fillStyle = D && D.raster ? f.wasser : `rgb(${f.land.join(',')})`; ctx.fillRect(0, 0, w, h);
    if (!D || !D.raster) { markerZeichnen(); return; }
    const r = D.raster;
    // Gelände
    ctx.imageSmoothingEnabled = true;
    const [gx, gy] = W2S(D.bereich.x0 - r.schritt / 2, D.bereich.y0 + (r.ny - 0.5) * r.schritt);
    ctx.drawImage(gelaende, gx, gy, r.nx * r.schritt * V.s, r.ny * r.schritt * V.s);
    const sb = sichtbar();
    // PLZ-Grenzen
    if (V.s > 0.025) {
        ctx.strokeStyle = f.plz; ctx.lineWidth = V.s > 0.12 ? 1.6 : 1; ctx.setLineDash([5, 4]); ctx.beginPath();
        for (const g of zonenGrenzen) {
            if (g[2] < sb.x0 || g[0] > sb.x1 || g[3] < sb.y0 || g[1] > sb.y1) continue;
            const [a, b] = W2S(g[0], g[1]); const [c, d] = W2S(g[2], g[3]); ctx.moveTo(a, b); ctx.lineTo(c, d);
        }
        ctx.stroke(); ctx.setLineDash([]);
    }
    // Straßen
    const eimer = [];
    for (let ex = Math.floor(sb.x0 / EIMER) - 1; ex <= Math.floor(sb.x1 / EIMER) + 1; ex++)
        for (let ey = Math.floor(sb.y0 / EIMER) - 1; ey <= Math.floor(sb.y1 / EIMER) + 1; ey++) { const l = kantenEimer.get(ex * 100000 + ey); if (l) eimer.push(l); }
    const linie = (klasse, farbe, extra, dash) => {
        const breite = Math.max(klasse === 0 ? 0.6 : klasse === 1 ? 0.7 : 1.1, BREITE[KLASSEN[klasse]] * V.s) + extra;
        ctx.strokeStyle = farbe; ctx.lineWidth = breite; ctx.setLineDash(dash || []); ctx.beginPath();
        for (const l of eimer) for (const e of l) {
            if (kanten.klasse[e] !== klasse) continue;
            const o = e * 4; const [a, b] = W2S(kanten.xy[o], kanten.xy[o + 1]); const [c, d] = W2S(kanten.xy[o + 2], kanten.xy[o + 3]);
            ctx.moveTo(a, b); ctx.lineTo(c, d);
        }
        ctx.stroke();
    };
    ctx.lineCap = 'round'; ctx.lineJoin = 'round';
    if (V.s > 0.08) linie(0, f.weg, 0, V.s > 0.4 ? [4, 3] : null);
    if (V.s > 0.12) { linie(1, f.nebenRand, 1.6); linie(2, f.hauptRand, 1.8); }
    linie(1, f.neben, 0); linie(2, f.haupt, 0);
    linie(3, f.autobahnRand, V.s > 0.06 ? 2 : 1); linie(3, f.autobahn, 0);
    ctx.setLineDash([]);
    // markierte Straße
    if (markiert && markiert.typ === 'strasse') {
        ctx.strokeStyle = f.markiert; ctx.lineWidth = Math.max(3, 10 * V.s); ctx.beginPath();
        for (const l of eimer) for (const e of l) {
            if (kanten.strasse[e] !== markiert.si) continue;
            const o = e * 4; const [a, b] = W2S(kanten.xy[o], kanten.xy[o + 1]); const [c, d] = W2S(kanten.xy[o + 2], kanten.xy[o + 3]);
            ctx.moveTo(a, b); ctx.lineTo(c, d);
        }
        ctx.stroke();
    }
    if (typeof naviZeichnen === 'function') naviZeichnen();
    beschriften(sb, f);
    markerZeichnen();
}

function textMitHalo(text, x, y, f, groesse, gewicht = 500, farbe = f.text) {
    ctx.font = `${gewicht} ${groesse}px Inter, -apple-system, Segoe UI, sans-serif`;
    ctx.lineWidth = 3; ctx.strokeStyle = f.halo; ctx.strokeText(text, x, y);
    ctx.fillStyle = farbe; ctx.fillText(text, x, y);
}

function beschriften(sb, f) {
    const belegt = [];
    const frei = (x, y, w, h) => {
        for (const b of belegt) if (x < b[0] + b[2] && x + w > b[0] && y < b[1] + b[3] && y + h > b[1]) return false;
        belegt.push([x, y, w, h]); return true;
    };
    ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    const gross = Math.max(10, Math.min(13, 9 + V.s * 12));
    // PLZ-Gebiete
    if (V.s > 0.022) {
        for (const [zone, m] of Object.entries(zonenMitte)) {
            const p = PLZ[zone]; if (!p || m.x < sb.x0 || m.x > sb.x1 || m.y < sb.y0 || m.y > sb.y1) continue;
            if (V.s < 0.05 && m.n < 40) continue; // kleine Gebiete erst näher
            const [x, y] = W2S(m.x, m.y);
            const zeile2 = p.teil;
            ctx.font = `600 ${gross + 1}px Inter, sans-serif`; const w = Math.max(ctx.measureText(p.plz).width, ctx.measureText(zeile2).width * 0.9);
            if (!frei(x - w / 2, y - gross * 1.3, w, gross * 2.6)) continue;
            textMitHalo(p.plz, x, y - gross * 0.6, f, gross + 1, 700, f.plzText);
            textMitHalo(zeile2, x, y + gross * 0.65, f, gross - 1, 500, f.plzText);
        }
    }
    // Straßennamen entlang der Straße
    for (const b of beschriftungen) {
        const min = b.klasse >= 3 ? 0.05 : b.klasse === 2 ? 0.1 : 0.2;
        if (V.s < min || b.x < sb.x0 || b.x > sb.x1 || b.y < sb.y0 || b.y > sb.y1) continue;
        const name = D.strassen[b.strasse]; const [x, y] = W2S(b.x, b.y);
        ctx.font = `500 ${gross}px Inter, sans-serif`; const w = ctx.measureText(name).width;
        if (w > b.laenge * V.s * 1.4) continue;
        let ang = -b.ang; if (ang > Math.PI / 2) ang -= Math.PI; if (ang < -Math.PI / 2) ang += Math.PI;
        const bw = Math.abs(Math.cos(ang)) * w + Math.abs(Math.sin(ang)) * gross; const bh = Math.abs(Math.sin(ang)) * w + Math.abs(Math.cos(ang)) * gross;
        if (!frei(x - bw / 2, y - bh / 2, bw, bh)) continue;
        ctx.save(); ctx.translate(x, y); ctx.rotate(ang); textMitHalo(name, 0, 0, f, gross); ctx.restore();
    }
}

function markerZeichnen() {
    const f = F();
    if (wegpunkt) {
        const [x, y] = W2S(wegpunkt.x, wegpunkt.y);
        ctx.fillStyle = '#ff375f'; ctx.strokeStyle = '#fff'; ctx.lineWidth = 2;
        ctx.beginPath(); ctx.arc(x, y - 16, 9, Math.PI * 0.85, Math.PI * 0.15); ctx.lineTo(x, y); ctx.closePath(); ctx.fill(); ctx.stroke();
        ctx.fillStyle = '#fff'; ctx.beginPath(); ctx.arc(x, y - 16, 3.2, 0, Math.PI * 2); ctx.fill();
    }
    if (markiert && markiert.typ === 'punkt') {
        const [x, y] = W2S(markiert.x, markiert.y);
        ctx.fillStyle = f.markiert; ctx.strokeStyle = '#fff'; ctx.lineWidth = 2.5; ctx.beginPath(); ctx.arc(x, y, 7, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
    }
    if (ich) {
        const [x, y] = W2S(ich.x, ich.y);
        ctx.fillStyle = 'rgba(10,132,255,0.18)'; ctx.beginPath(); ctx.arc(x, y, 22, 0, Math.PI * 2); ctx.fill();
        ctx.save(); ctx.translate(x, y); ctx.rotate(-(ich.h || 0) * Math.PI / 180);
        ctx.fillStyle = 'rgba(10,132,255,0.35)'; ctx.beginPath(); ctx.moveTo(0, 0); ctx.arc(0, 0, 30, -Math.PI / 2 - 0.5, -Math.PI / 2 + 0.5); ctx.closePath(); ctx.fill();
        ctx.restore();
        ctx.fillStyle = '#0a84ff'; ctx.strokeStyle = '#fff'; ctx.lineWidth = 3; ctx.beginPath(); ctx.arc(x, y, 7.5, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
    }
}

function schleife() { if (dirty) zeichnen(); requestAnimationFrame(schleife); }
const neu = () => { dirty = true; };

// ------------------------------------------------------------------ Abfragen
function zoneAn(x, y) {
    if (!D || !D.raster) return null;
    const r = D.raster; const i = Math.round((x - D.bereich.x0) / r.schritt); const j = Math.round((y - D.bereich.y0) / r.schritt);
    if (i < 0 || j < 0 || i >= r.nx || j >= r.ny) return null;
    return r.zonen[r.zone[j * r.nx + i] - 1];
}
function naechsteStrasse(x, y, max = 70) {
    if (!D || !D.knoten) return null;
    const k = D.knoten; let best = null, bd = max;
    const gx = Math.floor(x / 50), gy = Math.floor(y / 50);
    for (let a = -2; a <= 2; a++) for (let b = -2; b <= 2; b++) {
        const l = knotenGitter.get((gx + a) * 100000 + gy + b); if (!l) continue;
        for (const i of l) { const d = Math.hypot(k[i * 4] - x, k[i * 4 + 1] - y); if (d < bd && D.strassen[k[i * 4 + 2] - 1]) { bd = d; best = i; } }
    }
    return best === null ? null : { name: D.strassen[k[best * 4 + 2] - 1], x: k[best * 4], y: k[best * 4 + 1], si: k[best * 4 + 2] };
}
// Hausnummern (gleiche Regeln wie shared/hausnummern.lua): links ungerade, rechts gerade, Autobahn = km
const istAutobahn = (name) => /(fwy|freeway|hwy|highway|route\s*\d+|interstate)\b/i.test(name || '');
function hausnummerAn(x, y) {
    if (!D || !D.abstand) return null;
    const st = naechsteStrasse(x, y, 70); if (!st) return null;
    const k = D.knoten, A = D.abstand;
    let i = -1; { let bd = Infinity; for (const j of (knotenGitter.get(Math.floor(st.x / 50) * 100000 + Math.floor(st.y / 50)) || [])) { const d = Math.hypot(k[j * 4] - st.x, k[j * 4 + 1] - st.y); if (d < bd) { bd = d; i = j; } } }
    if (i < 0) return null;
    const ix = k[i * 4], iy = k[i * 4 + 1];
    let best = null, bq = Infinity;
    const gx = Math.floor(ix / 50), gy = Math.floor(iy / 50);
    for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (const j of (knotenGitter.get((gx + a) * 100000 + gy + b) || [])) {
        if (j === i || k[j * 4 + 2] !== st.si) continue;
        const dx = k[j * 4] - ix, dy = k[j * 4 + 1] - iy; const l2 = dx * dx + dy * dy; if (!l2 || l2 > 3600) continue;
        const t = Math.max(0, Math.min(1, ((x - ix) * dx + (y - iy) * dy) / l2)); const qx = ix + dx * t, qy = iy + dy * t;
        const q = (x - qx) ** 2 + (y - qy) ** 2; if (q < bq) { bq = q; best = { j, t, qx, qy }; }
    }
    let d = A[i], links = true;
    if (best) {
        d = A[i] + (A[best.j] - A[i]) * best.t;
        let dx = k[best.j * 4] - ix, dy = k[best.j * 4 + 1] - iy; if (A[best.j] < A[i]) { dx = -dx; dy = -dy; }
        links = dx * (y - best.qy) - dy * (x - best.qx) > 0;
    }
    if (istAutobahn(st.name)) return { ...st, text: `${st.name}, km ${(d / 1000).toFixed(1).replace('.', ',')}` };
    const n = Math.floor(d / (D.hausAbstand || 15));
    return { ...st, nr: links ? 2 * n + 1 : 2 * n + 2, text: `${st.name} ${links ? 2 * n + 1 : 2 * n + 2}` };
}
// Ort einer Hausnummer: Straßenstück mit passendem Abstand, 10 m zur richtigen Seite versetzt
function hausnummerOrt(si, nr) {
    if (!D || !D.abstand) return null;
    const k = D.knoten, A = D.abstand; const s = strassenInfo[si - 1]; if (!s) return null;
    const ziel = Math.floor((nr - 1) / 2) * (D.hausAbstand || 15) + (D.hausAbstand || 15) / 2; const links = nr % 2 === 1;
    let best = null, bf = Infinity;
    for (const i of s.knoten) {
        const gx = Math.floor(k[i * 4] / 50), gy = Math.floor(k[i * 4 + 1] / 50);
        for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (const j of (knotenGitter.get((gx + a) * 100000 + gy + b) || [])) {
            if (k[j * 4 + 2] !== si || A[j] <= A[i] || Math.hypot(k[j * 4] - k[i * 4], k[j * 4 + 1] - k[i * 4 + 1]) > 60) continue;
            const f = ziel < A[i] ? A[i] - ziel : ziel > A[j] ? ziel - A[j] : 0;
            if (f < bf) { bf = f; best = [i, j]; }
        }
    }
    if (!best || bf > 200) return null;
    const [i, j] = best; const t = Math.max(0, Math.min(1, (ziel - A[i]) / ((A[j] - A[i]) || 1)));
    const dx = k[j * 4] - k[i * 4], dy = k[j * 4 + 1] - k[i * 4 + 1]; const l = Math.hypot(dx, dy) || 1;
    const nx = -dy / l * (links ? 1 : -1), ny = dx / l * (links ? 1 : -1);
    return { x: k[i * 4] + dx * t + nx * 10, y: k[i * 4 + 1] + dy * t + ny * 10 };
}

function ortText(zone) { const p = PLZ[zone]; return p ? `${p.plz} ${p.ort}${p.teil !== p.ort ? ` · ${p.teil}` : ''}` : 'ohne Postleitzahl'; }

// ------------------------------------------------------------------ Info-Karte, Wegpunkt
function info(titel, text, x, y) {
    const el = $('#karte-info');
    el.innerHTML = `<b>${esc(titel)}</b><span>${esc(text)}</span><div class="k-knoepfe"><button class="primaer" id="k-route">Route</button><button id="k-weg">Wegpunkt</button>`
        + `${ELTERN.orte ? '<button id="k-merken" class="klein" title="Ort merken">☆</button>' : ''}${ELTERN.teilen ? '<button id="k-teilen" class="klein" title="Standort senden">⇪</button>' : ''}<button id="k-zu" class="klein" title="Schließen">✕</button></div>`;
    el.classList.remove('weg');
    $('#k-route').onclick = () => { infoZu(); routeVorschau(x, y, titel); };
    $('#k-weg').onclick = () => { wegpunktSetzen(x, y, `${titel}, ${text}`); infoZu(); };
    $('#k-zu').onclick = () => { infoZu(); };
    if ($('#k-merken')) $('#k-merken').onclick = () => ortMerken(x, y, titel);
    if ($('#k-teilen')) $('#k-teilen').onclick = () => window.parent.postMessage({ quelle: 'ds_karte', typ: 'teilen', x, y, text: `${titel}, ${text}` }, '*');
}
function infoZu() { $('#karte-info').classList.add('weg'); markiert = null; neu(); }
function wegpunktSetzen(x, y, text) {
    wegpunkt = { x, y }; neu();
    window.parent.postMessage({ quelle: 'ds_karte', typ: 'wegpunkt', x, y, text }, '*');
}
function fliegeZu(x, y, s) { V.cx = x; V.cy = y; if (s) V.s = s; folgen = false; $('#ich').classList.remove('folgt'); neu(); }

// ------------------------------------------------------------------ Suche
const suche = $('#suche'); const treffer = $('#treffer');
function suchen(q) {
    q = q.trim().toLowerCase();
    $('#suche-x').classList.toggle('weg', !q);
    if (!q) { if (typeof orteZeigen === 'function') orteZeigen(); else treffer.classList.add('weg'); return; }
    const out = [];
    // „Strawberry Ave 24“
    const mitNr = q.match(/^(.*[a-zäöüß.].*?)\s+(\d{1,4})$/i);
    if (mitNr && D && D.abstand) {
        strassenInfo.forEach((s, i) => {
            if (!s.name || !s.knoten.length || !s.name.toLowerCase().includes(mitNr[1].trim()) || istAutobahn(s.name)) return;
            const ort = hausnummerOrt(i + 1, Number(mitNr[2]));
            if (ort) out.push({ typ: 'adresse', s, nr: Number(mitNr[2]), ort });
        });
    }
    for (const [zone, p] of Object.entries(PLZ)) {
        if (p.plz.startsWith(q) || p.teil.toLowerCase().includes(q) || p.ort.toLowerCase().includes(q)) out.push({ typ: 'plz', zone, p });
    }
    strassenInfo.forEach((s, i) => { if (s.name && s.knoten.length && s.name.toLowerCase().includes(q)) out.push({ typ: 'strasse', s, si: i + 1 }); });
    out.sort((a, b) => (a.typ === 'plz' && a.p.plz.startsWith(q) ? -1 : 0) - (b.typ === 'plz' && b.p.plz.startsWith(q) ? -1 : 0));
    treffer.innerHTML = out.slice(0, 8).map((t, i) => t.typ === 'adresse'
        ? `<div class="treffer" data-i="${i}"><span class="t-icon" style="background:#ff375f">Nr</span><div>${esc(t.s.name)} ${t.nr}<small>${esc(ortText(zoneAn(t.ort.x, t.ort.y)))}</small></div></div>`
        : t.typ === 'plz'
        ? `<div class="treffer" data-i="${i}"><span class="t-icon" style="background:#ff7a45;color:#1b0d05">PLZ</span><div>${esc(t.p.plz)} ${esc(t.p.teil)}<small>${esc(t.p.ort)}</small></div></div>`
        : `<div class="treffer" data-i="${i}"><span class="t-icon" style="background:#8e8e93">⟶</span><div>${esc(t.s.name)}<small>${esc(ortText(zoneAn((t.s.minX + t.s.maxX) / 2, (t.s.minY + t.s.maxY) / 2)))}</small></div></div>`).join('')
        || '<div class="treffer"><div>Keine Treffer</div></div>';
    treffer.classList.remove('weg');
    treffer.querySelectorAll('[data-i]').forEach((el) => { el.onclick = () => waehlen(out[Number(el.dataset.i)]); });
}
function waehlen(t) {
    treffer.classList.add('weg'); suche.blur();
    if (t.typ === 'adresse') {
        suche.value = `${t.s.name} ${t.nr}`;
        markiert = { typ: 'punkt', x: t.ort.x, y: t.ort.y };
        fliegeZu(t.ort.x, t.ort.y, Math.max(V.s, 0.5));
        info(`${t.s.name} ${t.nr}`, ortText(zoneAn(t.ort.x, t.ort.y)), t.ort.x, t.ort.y);
        return;
    }
    if (t.typ === 'plz') {
        suche.value = `${t.p.plz} ${t.p.teil}`;
        const m = zonenMitte[t.zone];
        if (!m) { // ohne Kartenscan: Wegpunkt über das Spiel bestimmen
            window.parent.postMessage({ quelle: 'ds_karte', typ: 'plzWegpunkt', plz: t.p.plz }, '*');
            return;
        }
        markiert = { typ: 'punkt', x: m.x, y: m.y };
        fliegeZu(m.x, m.y, Math.max(V.s, 0.06));
        info(`${t.p.plz} ${t.p.teil}`, t.p.ort, m.x, m.y);
    } else {
        suche.value = t.s.name;
        const s = t.s; const k = D.knoten;
        const mx = (s.minX + s.maxX) / 2, my = (s.minY + s.maxY) / 2;
        let best = s.knoten[0], bd = Infinity; for (const i of s.knoten) { const d = (k[i * 4] - mx) ** 2 + (k[i * 4 + 1] - my) ** 2; if (d < bd) { bd = d; best = i; } }
        const groesse = Math.max(s.maxX - s.minX, s.maxY - s.minY, 300);
        markiert = { typ: 'strasse', si: t.si };
        fliegeZu(mx, my, Math.min(0.6, Math.min(cv.clientWidth, cv.clientHeight) / groesse * 0.75));
        info(s.name, ortText(zoneAn(k[best * 4], k[best * 4 + 1])), k[best * 4], k[best * 4 + 1]);
    }
}
suche.addEventListener('input', () => suchen(suche.value));
suche.addEventListener('focus', () => { window.parent.postMessage({ quelle: 'ds_karte', typ: 'tippen', an: true }, '*'); if (suche.value) suchen(suche.value); });
suche.addEventListener('blur', () => window.parent.postMessage({ quelle: 'ds_karte', typ: 'tippen', an: false }, '*'));
suche.addEventListener('keydown', (e) => { if (e.key === 'Enter') { const t = treffer.querySelector('[data-i]'); if (t) t.click(); } if (e.key === 'Escape') { suche.value = ''; suchen(''); suche.blur(); } });
$('#suche-x').onclick = () => { suche.value = ''; suchen(''); infoZu(); };

// ------------------------------------------------------------------ Bedienung
let zug = null;
cv.addEventListener('pointerdown', (e) => { zug = { x: e.clientX, y: e.clientY, cx: V.cx, cy: V.cy, bewegt: false }; cv.setPointerCapture(e.pointerId); });
cv.addEventListener('pointermove', (e) => {
    if (!zug) return;
    const dx = e.clientX - zug.x, dy = e.clientY - zug.y;
    if (Math.abs(dx) + Math.abs(dy) > 4) { zug.bewegt = true; cv.classList.add('ziehen'); folgen = false; $('#ich').classList.remove('folgt'); }
    V.cx = zug.cx - dx / V.s; V.cy = zug.cy + dy / V.s; neu();
});
cv.addEventListener('pointerup', (e) => {
    cv.classList.remove('ziehen');
    const war = zug; zug = null;
    if (!war || war.bewegt) return;
    treffer.classList.add('weg'); suche.blur();
    const r = cv.getBoundingClientRect(); const [x, y] = S2W(e.clientX - r.left, e.clientY - r.top);
    const st = naechsteStrasse(x, y);
    const hn = hausnummerAn(x, y);
    markiert = { typ: 'punkt', x: hn ? x : st ? st.x : x, y: hn ? y : st ? st.y : y };
    info(hn ? hn.text : st ? st.name : 'Markierter Ort', ortText(zoneAn(x, y)), markiert.x, markiert.y); neu();
});
function zoom(f, px, py) {
    const r = cv.getBoundingClientRect(); px = px ?? r.width / 2; py = py ?? r.height / 2;
    const [wx, wy] = S2W(px, py);
    V.s = Math.max(minS(), Math.min(2.5, V.s * f));
    const [nx, ny] = S2W(px, py); V.cx += wx - nx; V.cy += wy - ny; neu();
}
const minS = () => Math.min(cv.clientWidth / 9500, cv.clientHeight / 13000);
cv.addEventListener('wheel', (e) => { e.preventDefault(); const r = cv.getBoundingClientRect(); zoom(e.deltaY < 0 ? 1.25 : 0.8, e.clientX - r.left, e.clientY - r.top); }, { passive: false });
$('#plus').onclick = () => zoom(1.6);
$('#minus').onclick = () => zoom(1 / 1.6);
$('#ich').onclick = () => {
    if (!ich) return;
    folgen = true; $('#ich').classList.add('folgt');
    V.cx = ich.x; V.cy = ich.y; if (V.s < 0.2) V.s = 0.3; neu();
};
window.addEventListener('resize', neu);

// ------------------------------------------------------------------ Nachrichten vom Elternfenster
window.addEventListener('message', (e) => {
    const d = e.data || {};
    if (d.typ === 'position') {
        const erstes = !ich;
        ich = { x: d.x, y: d.y, h: d.h };
        if (erstes || folgen) { V.cx = ich.x; V.cy = ich.y; if (erstes) { V.s = 0.3; folgen = true; $('#ich').classList.add('folgt'); } }
        neu();
        if (typeof naviPosition === 'function') naviPosition();
    } else if (d.typ === 'wegpunkt') { wegpunkt = d.x != null ? { x: d.x, y: d.y } : null; neu(); }
    else if (d.typ === 'faehig') { if (typeof ELTERN === 'object') Object.assign(ELTERN, d); }
    else if (d.typ === 'orte') { if (typeof ORTE !== 'undefined') ORTE = Array.isArray(d.liste) ? d.liste : []; }
    else if (d.typ === 'ziel') { if (typeof zielZeigen === 'function') zielZeigen(d.x, d.y, d.text); }
    else if (d.typ === 'dunkel') { document.body.classList.toggle('dunkel', !!d.an); if (D && D.raster) gelaendeBauen(); neu(); }
});

// ------------------------------------------------------------------ Export (scripts/karte/pausemap.js): ganze Karte in fester Größe
const EXPORT = Q.get('export') === '1';
function exportVorbereiten() {
    const ex = { x0: Number(Q.get('x0')), y0: Number(Q.get('y0')), x1: Number(Q.get('x1')), y1: Number(Q.get('y1')) };
    const breite = Number(Q.get('breite') || 4096);
    const hoehe = Math.round(breite * (ex.y1 - ex.y0) / (ex.x1 - ex.x0));
    document.querySelectorAll('#suche-box, #knoepfe, #karte-info, #leer').forEach((e) => e.remove());
    cv.style.width = `${breite}px`; cv.style.height = `${hoehe}px`; cv.style.position = 'static';
    document.body.style.width = `${breite}px`; document.body.style.height = `${hoehe}px`; document.body.style.overflow = 'visible';
    V = { cx: (ex.x0 + ex.x1) / 2, cy: (ex.y0 + ex.y1) / 2, s: breite / (ex.x1 - ex.x0) };
}

// ------------------------------------------------------------------ Laden
async function laden() {
    try { PLZ = await (await fetch('../data/plz.json')).json(); } catch { PLZ = {}; }
    D = null;
    for (const datei of ['../data/karte.json', '../karte.json']) { // karte.json = Ausweichdatei des Servers
        try { const x = await (await fetch(datei)).json(); if (x && x.knoten && (!D || (x.erstellt || '') > (D.erstellt || ''))) D = x; } catch { /* fehlt */ }
    }
    if (!D || !D.raster || !D.knoten) { D = null; $('#leer').classList.remove('weg'); }
    else {
        gelaendeBauen(); zonenBauen(); strassenBauen();
        V.cx = (D.bereich.x0 + D.bereich.x1) / 2; V.cy = (D.bereich.y0 + D.bereich.y1) / 2; V.s = minS() * 1.15;
    }
    if (ich) { V.cx = ich.x; V.cy = ich.y; V.s = 0.3; }
    if (EXPORT) { exportVorbereiten(); Object.defineProperty(window, 'devicePixelRatio', { value: 1 }); zeichnen(); window.exportFertig = true; return; }
    window.parent.postMessage({ quelle: 'ds_karte', typ: 'bereit' }, '*');
    neu();
}
laden();
requestAnimationFrame(schleife);
