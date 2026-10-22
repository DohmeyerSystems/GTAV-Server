// Rendert die eigene Karte (ds_karte/data/karte.json) als Bild für das Pausemenü und schneidet sie in Kacheln.
//
//   node scripts/karte/pausemap.js [--breite 8192] [--kalibrierung] [--aus ausgabe-ordner]
//
// Ergebnis (Standard: scripts/karte/ausgabe/): karte_gesamt.png + Kacheln minimap_sea_<zeile>_<spalte>.png.
// Die Kacheln werden mit OpenIV/CodeWalker (Windows) als gleichnamige .ytd gepackt und über
// ds_karte/stream/ gestreamt – Anleitung: docs/KARTE.md.
// WICHTIG: Welche Weltkoordinaten die Spieltexturen genau abdecken, ist nicht offiziell dokumentiert.
// Deshalb zuerst mit --kalibrierung ein Gitterbild erzeugen, ingame prüfen und WELT unten anpassen.
const fs = require('fs');
const path = require('path');
const http = require('http');
let chromium;
try { ({ chromium } = require('playwright')); } catch { ({ chromium } = require(process.env.PLAYWRIGHT_PATH || 'playwright')); }

// Weltausschnitt der Pausemenü-Textur und Kachelraster (Spalten × Zeilen) – nach Kalibrierung anpassen
const WELT = { x0: -4200, y0: -4300, x1: 4700, y1: 8300 };
const KACHELN = { spalten: 2, zeilen: 3, name: (zeile, spalte) => `minimap_sea_${zeile}_${spalte}` };

const arg = (n, d) => { const i = process.argv.indexOf(n); return i > -1 ? process.argv[i + 1] : d; };
const breite = Number(arg('--breite', 8192));
const kalibrierung = process.argv.includes('--kalibrierung');
const root = process.env.KARTE_ROOT || path.resolve(__dirname, '..', '..', 'server-data', 'resources', '[ds]', 'ds_karte');
const aus = path.resolve(arg('--aus', path.join(__dirname, 'ausgabe')));
fs.mkdirSync(aus, { recursive: true });

const typen = { '.json': 'application/json', '.css': 'text/css', '.js': 'text/javascript', '.html': 'text/html' };
const server = http.createServer((q, r) => {
    const f = path.join(root, decodeURIComponent(q.url.split('?')[0]));
    fs.readFile(f, (e, d) => { if (e) { r.writeHead(404); return r.end(); } r.writeHead(200, { 'Content-Type': typen[path.extname(f)] || 'application/octet-stream' }); r.end(d); });
}).listen(0);

(async () => {
    const port = server.address().port;
    const browser = await chromium.launch(process.env.CHROMIUM ? { executablePath: process.env.CHROMIUM } : {});
    const hoehe = Math.round(breite * (WELT.y1 - WELT.y0) / (WELT.x1 - WELT.x0));
    const page = await browser.newPage({ viewport: { width: Math.min(breite, 4000), height: Math.min(hoehe, 4000) } });
    await page.goto(`http://localhost:${port}/html/karte.html?export=1&breite=${breite}&x0=${WELT.x0}&y0=${WELT.y0}&x1=${WELT.x1}&y1=${WELT.y1}`);
    await page.waitForFunction(() => window.exportFertig === true, null, { timeout: 120000 });
    const kacheln = await page.evaluate(({ KS, KZ, kalibrierung, WELT }) => {
        const cv = document.getElementById('karte');
        const ctx = cv.getContext('2d');
        if (kalibrierung) {
            // Gitter alle 500 m mit Koordinaten – ingame mit bekannten Orten vergleichen
            const s = cv.width / (WELT.x1 - WELT.x0);
            ctx.strokeStyle = 'rgba(255,0,80,0.8)'; ctx.fillStyle = '#ff0050'; ctx.lineWidth = 2; ctx.font = 'bold 22px sans-serif';
            for (let x = Math.ceil(WELT.x0 / 500) * 500; x <= WELT.x1; x += 500) { const px = (x - WELT.x0) * s; ctx.beginPath(); ctx.moveTo(px, 0); ctx.lineTo(px, cv.height); ctx.stroke(); }
            for (let y = Math.ceil(WELT.y0 / 500) * 500; y <= WELT.y1; y += 500) { const py = (WELT.y1 - y) * s; ctx.beginPath(); ctx.moveTo(0, py); ctx.lineTo(cv.width, py); ctx.stroke(); }
            for (let x = Math.ceil(WELT.x0 / 1000) * 1000; x <= WELT.x1; x += 1000)
                for (let y = Math.ceil(WELT.y0 / 1000) * 1000; y <= WELT.y1; y += 1000) ctx.fillText(`${x}|${y}`, (x - WELT.x0) * s + 6, (WELT.y1 - y) * s - 6);
        }
        const out = { gesamt: cv.toDataURL('image/png'), teile: [] };
        const kw = Math.ceil(cv.width / KS), kh = Math.ceil(cv.height / KZ);
        for (let z = 0; z < KZ; z++) for (let sp = 0; sp < KS; sp++) {
            const c = document.createElement('canvas'); c.width = kw; c.height = kh;
            c.getContext('2d').drawImage(cv, sp * kw, z * kh, kw, kh, 0, 0, kw, kh);
            out.teile.push({ z, sp, data: c.toDataURL('image/png') });
        }
        return out;
    }, { KS: KACHELN.spalten, KZ: KACHELN.zeilen, kalibrierung, WELT });
    const schreiben = (name, url) => fs.writeFileSync(path.join(aus, name), Buffer.from(url.split(',')[1], 'base64'));
    schreiben(kalibrierung ? 'karte_kalibrierung.png' : 'karte_gesamt.png', kacheln.gesamt);
    for (const t of kacheln.teile) schreiben(`${KACHELN.name(t.z, t.sp)}.png`, t.data);
    console.log(`${breite}×${hoehe} px gerendert, ${kacheln.teile.length} Kacheln nach ${aus}`);
    await browser.close();
    server.close();
})().catch((e) => { console.error(e); process.exit(1); });
