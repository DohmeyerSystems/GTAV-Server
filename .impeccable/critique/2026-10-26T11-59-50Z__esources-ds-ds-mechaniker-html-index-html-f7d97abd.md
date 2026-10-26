---
target: Werkstatt-Tablet ds_mechaniker
total_score: 25
max_score: 40
na_heuristics: 
p0_count: 0
p1_count: 2
target_identity: "file:/home/user/GTAV-Server/server-data/resources/[ds]/ds_mechaniker/html/index.html"
target_fingerprint: "sha256:3263ecdf25b8d79d0640577ae4530116b04018fa7de93e7453b50adcc01ae1b8"
target_path: /home/user/GTAV-Server/server-data/resources/[ds]/ds_mechaniker/html/index.html
timestamp: 2026-10-26T11-59-50Z
slug: esources-ds-ds-mechaniker-html-index-html-f7d97abd
closed: true
---
# Critique Werkstatt-Tablet (ds_mechaniker) – Method: dual-agent
Score 25/40 (Acceptable). H1 3, H2 3, H3 2, H4 2, H5 2, H6 3, H7 2, H8 3, H9 2, H10 3.
Specificity: Kern spezifisch (Diagnose, Minispiele, Lieferung/Abholung), Übersicht/Lager generisch.
Detector: 9 Befunde/5 Regeln; nested-cards (Gerätebildschirm), kbd-border, .tube = False Positives; kicker-above-heading + MIN/MAX 10px bestätigt.
## Priority Issues
- [P1] Geld-/Abschlussaktionen ohne Bestätigung, Rechnungsempfänger vorausgewählt (loadInvoice, btn-bill, btn-bestellen, Abschließen, Dienst-Chip) – harden
- [P1] Akzent-Inflation (.ghost.accent überall, mehrere gefüllte .fix) – quieter
- [P2] Übersicht = Anleitung statt Arbeitsstand – layout
- [P2] Teile bestellen: Gesamt bei leerem Warenkorb, maxPositionen sperrt nicht, Knopf ohne Grund – harden
- [P2] Typo-Hierarchie: .label als Abschnittstitel, doppelte Eyebrows, money() ohne Leerzeichen, Kennzeichen nicht mono, fuel-Chip immer warning, .band 10px – typeset
## Personas
Alex: kein Tab-Gedächtnis/Kürzel/Filter. Jordan: HU-Grund nur im Tooltip, „Arbeit beginnen“ trotz 0 dabei, 5-Muttern-Regel. Sam: Farbe-only (0/2 dabei), Stepper ohne Fokus, kein role=dialog/aria-live.
## Minor
animationDelay tot, „Tag(en)“, Erledigt prüft res.ok nicht, maxlength 7 vs slice 6, Lager ohne Nachbestellen.
## Nebenziele
Inventar: [P1] Zahlenformate, [P2] Akzent-Hover auf allen Knöpfen/kein Fokus, [P2] 11px + Kürzungen, [P3] Körper Schwere nur Farbe.
ox_lib: [P1] Listenmenü-Auswahl 1,3:1, [P2] Dialog-Bestätigen light, [P2] Progress 4px, [P3] Notify-Schatten.
Icons: [P1] Ausweis-Familie (rot/grün) ununterscheidbar, [P2] Tüten verwechselbar, [P2] Größen schwanken.
