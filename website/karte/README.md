# Stadtteil-Karte für aurelia-life.de

Erzeugt aus dem Kartenscan des Servers (`ds_karte`) mit `python3 scripts/karte/stadtteile_export.py`. Nach einem neuen `/kartescan` einfach neu erzeugen.

| Datei | Inhalt |
|---|---|
| `karte.png` | Hintergrundkarte 1432 × 2024 px (Land/Wasser, dunkles Design, Norden oben) |
| `stadtteile.svg` | fertige Karte: Hintergrund + ein Pfad je Stadtteil (`id="zone-DAVIS"`, `class="zone"`, Gang-Gebiete zusätzlich `gebiet`) + Beschriftung. `karte.png` muss im selben Ordner liegen. |
| `stadtteile.json` | dieselben Daten zum Selberzeichnen: je Stadtteil `zone`, `stadtteil`, `plz`, `ort`, `gangGebiet`, `flaecheKm2`, `mitte` (Pixel für Beschriftung), `pfad` (SVG-Pfad in Pixeln) |
| `stadtteile.geojson` | Umrisse in GTA-Weltkoordinaten (Meter), falls eine Kartenbibliothek genutzt wird |

## Gebiete einfärben (Daten aus der View `v_web_gebiete`)

```js
// gebiete = Ergebnis von: SELECT zone, gang_label, farbe, einfluss FROM v_web_gebiete
for (const g of gebiete) {
  const el = document.getElementById(`zone-${g.zone}`);
  if (!el) continue;
  el.style.fill = g.farbe + '80';       // halbtransparent
  el.style.stroke = g.farbe;
  el.querySelector('title').textContent = `${el.dataset.name} – ${g.gang_label} (${g.einfluss} %)`;
}
```

Das SVG am besten **inline** einbinden (Inhalt ins HTML/JSX übernehmen), damit CSS und JavaScript die Pfade erreichen. Als `<img>` eingebunden lässt es sich nicht einfärben.

**Weltkoordinate → Pixel** (z. B. für eigene Marker): `px = (x - welt.x0) / welt.meterJePixel`, `py = (welt.y1 - y) / welt.meterJePixel` – Werte stehen in `stadtteile.json`.

Hinweis: Die Umrisse folgen dem 50-m-Raster des Scans (leicht stufig) und zeigen nur Landflächen.
