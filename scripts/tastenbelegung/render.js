// Tastenbelegung als Bilder für Discord: node scripts/tastenbelegung/render.js
// Erzeugt docs/images/tastenbelegung/tastenbelegung-1…5.png (3200 px breit) aus tasten.html. Braucht Playwright (Chromium).
// Inhalt pflegen: tasten.html (Daten stehen im <script>), Quelle der Wahrheit bleibt docs/TASTENBELEGUNG.md.
const path = require('path');
const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 1700, height: 1200 }, deviceScaleFactor: 2 });
  p.on('pageerror', (e) => console.log('Fehler:', e.message));
  await p.goto('file://' + path.join(__dirname, 'tasten.html'));
  await p.evaluate(() => document.fonts.ready);
  const ziel = path.join(__dirname, '..', '..', 'docs', 'images', 'tastenbelegung');
  for (let i = 1; i <= 5; i++) await (await p.$('#b' + i)).screenshot({ path: path.join(ziel, `tastenbelegung-${i}.png`) });
  await b.close();
  console.log('5 Bilder in', ziel);
})();
