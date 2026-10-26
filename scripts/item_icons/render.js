// Rendert scripts/item_icons/svg/*.svg als 256×256-PNG (transparent) nach ox_inventory/web/images
// (Server und overrides). Braucht Playwright + Chromium:  node scripts/item_icons/render.js [vorschau.png] [--alle]
// Standard: nur Icons, für die es noch KEIN PNG gibt – vorhandene (z. B. von Hand/extern neu gestaltete) bleiben unangetastet.
// --alle: alle PNGs neu rendern (überschreibt auch neu gestaltete Icons!).
const fs = require('fs');
const path = require('path');
let chromium;
try { ({ chromium } = require('playwright')); } catch { ({ chromium } = require(process.env.PLAYWRIGHT_PATH || 'playwright')); }

const root = path.resolve(__dirname, '..', '..');
const svgDir = path.join(__dirname, 'svg');
const ziele = [
    path.join(root, 'server-data/resources/[ox]/ox_inventory/web/images'),
    path.join(root, 'overrides/[ox]/ox_inventory/web/images'),
];

(async () => {
    const browser = await chromium.launch(process.env.CHROMIUM ? { executablePath: process.env.CHROMIUM } : {});
    const page = await browser.newPage({ viewport: { width: 256, height: 256 } });
    const dateien = fs.readdirSync(svgDir).filter((f) => f.endsWith('.svg')).sort();
    ziele.forEach((z) => fs.mkdirSync(z, { recursive: true }));
    const alle = process.argv.includes('--alle');
    let n = 0;
    for (const f of dateien) {
        const png0 = f.replace('.svg', '.png');
        if (!alle && ziele.every((z) => fs.existsSync(path.join(z, png0)))) continue;
        n++;
        const svg = fs.readFileSync(path.join(svgDir, f), 'utf8');
        await page.setContent(`<html><body style="margin:0;background:transparent">${svg}</body></html>`);
        const png = await page.locator('svg').screenshot({ omitBackground: true });
        for (const z of ziele) fs.writeFileSync(path.join(z, f.replace('.svg', '.png')), png);
    }
    // optionale Vorschau aller Icons auf Inventar-Kacheln
    const vorschau = process.argv.slice(2).find((a) => !a.startsWith('--'));
    if (vorschau) {
        const kacheln = dateien.map((f) => `<div class="k"><img src="data:image/svg+xml;base64,${Buffer.from(fs.readFileSync(path.join(svgDir, f))).toString('base64')}"><span>${f.replace('.svg', '')}</span></div>`).join('');
        const p2 = await browser.newPage({ viewport: { width: 1500, height: 900 } });
        await p2.setContent(`<html><body style="margin:0;padding:20px;background:linear-gradient(145deg,#1e1842,#0a0e20);font-family:Arial;display:flex;flex-wrap:wrap;gap:12px">
            <style>.k{width:150px;height:170px;border-radius:16px;background:rgba(255,255,255,.07);border:1px solid rgba(255,255,255,.14);display:flex;flex-direction:column;align-items:center;justify-content:center;color:#ccc;font-size:12px}.k img{width:120px;height:120px}</style>${kacheln}</body></html>`);
        await p2.screenshot({ path: vorschau, fullPage: true });
    }
    await browser.close();
    console.log(`${n} Icons gerendert (${dateien.length - n} vorhandene übersprungen${alle ? '' : ', --alle erzwingt alle'}).`);
})();
