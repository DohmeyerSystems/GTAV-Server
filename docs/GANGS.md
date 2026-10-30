# Gangs und Gebiete (`ds_gangs`)

Gangs entstehen nur mit Zustimmung des Teams. Sie kämpfen um die Stadtteile von Los Santos und Blaine County. Wer ein Gebiet kontrolliert, verkauft dort Drogen teurer und wird seltener verpfiffen. Alle Werte stehen in `ds_gangs/config.lua`.

## Ablauf

1. **Antrag:** In der Handy-App **Crew** (App Store, 18 MB) → „Eigene Gang gründen“. Nötig sind Name, Kürzel (2–5 Zeichen, wird zum Graffiti-Tag), Farbe und ein Konzept mit mindestens 150 Zeichen. Pro Charakter ist nur ein offener Antrag möglich. Nach einer Ablehnung gilt eine Sperre von 3 Tagen.
2. **Prüfung:** Das Team sieht den Antrag im **Admin-Tablet (F10) → Gangs** (Badge = offene Anträge) und **genehmigt** oder **lehnt ab**. Eine Ablehnung braucht einen Grund. Der Antragsteller bekommt die Antwort per Mail.
3. **Genehmigt:** Die Gang wird als Qbox-Gang angelegt, der Antragsteller wird **Boss**.
4. **Versteck:** Ein Teammitglied stellt sich an den gewünschten Ort und setzt dort mit **`/gangs`** → Gang → „Versteck hier setzen“ Lager und Kasse.

## Ränge

| Rang | Name | Rechte |
|---|---|---|
| 0 | Anwärter | Lager benutzen, einzahlen |
| 1 | Mitglied | wie Anwärter |
| 2 | Rechte Hand | einladen, niedrigere Ränge rauswerfen, aus der Kasse auszahlen |
| 3 | Boss | zusätzlich Ränge vergeben, den Posten übergeben |

- **Einladen:** In der Crew-App (siehe unten): die Person direkt neben dir (bis 3 m) oder per Handynummer. Sie antwortet in der Crew-App ihres Handys. Die Einladung gilt 24 Stunden und lässt sich am Tablet zurückziehen.
- Höchstens **20 Mitglieder** pro Gang, jeder Charakter nur in **einer** Gang.
- Der Boss kann erst austreten, nachdem er den Posten übergeben hat. Eine Gang auflösen kann nur das Team (Admin-Tablet, Stufe Admin).

## Crew-App

Verwaltet wird die Gang in der **App „Crew“ im Tablet** (F6). Sie erscheint nur für Mitglieder einer Gang aus `ds_gangs`. Das Item `crew_tablet` (450 $ bei YouTool) öffnet dieselbe App. Wer ein verschlüsseltes Extra-Gerät verlangen will, stellt in `config.lua` `Config.Tablet.itemNoetig = true`: dann geht die App nur mit dem Item im Inventar.

| Bereich | Inhalt |
|---|---|
| Übersicht | Mitglieder (online), Gebiete, Tags, Bargeld/Schwarzgeld, stärkster Einfluss, letzte Ansage, Navi zum Versteck |
| Mitglieder | Liste mit Rang und Status; Boss vergibt Ränge (auch Boss übergeben), Rechte Hand/Boss laden ein und werfen raus; offene Einladungen; Gang verlassen |
| Gebiete | alle Stadtteile mit Kontrolle, eigenem Einfluss (Strich = 40 %-Schwelle) und Navi; Filter „Mit Einfluss / Besetzt / Alle“ |
| Kasse | Kontostände und die letzten 40 Buchungen (ein- und auszahlen weiter nur im Versteck) |
| Ansagen | schwarzes Brett: Boss und Rechte Hand schreiben, Online-Mitglieder bekommen eine Mitteilung |

Die **Crew-App im Handy** zeigt nur noch eine Kurzinfo (Rang, Online, Gebiete, Navi zum Versteck), Einladungen zum Annehmen und den Gründungsantrag.

## Gebiete und Einfluss

Die Gebiete sind die echten GTA-Stadtteile, also dieselben wie bei PLZ und Adressen (`ds_karte`). Besetzbar sind die Stadtteile in `Config.Gebiete`, zum Beispiel Davis, Strawberry, Chamberlain Hills, Rancho, Vespucci, Sandy Shores und Paleto Bay.

Jede Gang hat pro Stadtteil einen **Einfluss von 0–100**. Zusammen haben alle Gangs in einem Gebiet höchstens 100. Ein Gebiet **gehört** der stärksten Gang, sobald sie mindestens **40** Einfluss hat.

| Quelle | Einfluss |
|---|---|
| Mitglied im Gebiet (alle 5 Min., höchstens 3 zählen) | +0,4 je Mitglied |
| Drogen an Passanten verkauft (`ds_krimi`) | +1 je Stück |
| Graffiti gesprüht | +5 |
| Gegnerisches Gangmitglied im Gebiet bewusstlos gemacht (gleiches Opfer höchstens alle 30 Min.) | +3 (der Gegner verliert 1,5) |
| Eigenes Tag entfernt oder übersprüht | −5 |
| Jedes eigene Tag hält das Gebiet | +0,5 pro Stunde |
| Verfall ohne Aktivität | −2 pro Stunde |

Jeder Gewinn verdrängt die anderen Gangs um die Hälfte davon. Wer ein Gebiet nicht pflegt, verliert es also langsam. Wechselt ein Gebiet den Besitzer, bekommen beide Gangs eine Mitteilung aufs Handy.

**Boni im eigenen Gebiet:** Drogen bringen **+20 %**, und Passanten rufen nur **halb so oft** die Polizei.

**Karte:** Gangmitglieder sehen die besetzten Gebiete als farbige Kreise auf der Karte (Mittelpunkt und Größe aus dem Kartenscan). Spieler ohne Gang sehen sie nicht, außer `Config.KarteFuerAlle = true`.

## Graffiti

- **Spraydose** ($9) und **Graffiti-Entferner** ($22) gibt es bei YouTool.
- **Sprühen:** Spraydose benutzen → Wand anvisieren (Vorschau) → **E**, abbrechen mit **Rücktaste**. Dauer 12 s, eine Dose pro Tag.
- **Grenzen:** Höchstens 4 Tags pro Gang und Gebiet, mindestens 6 m Abstand zwischen Tags. Ein Tag verblasst nach 14 Tagen.
- **Polizei:** Mit 15 % Wahrscheinlichkeit ruft ein Anwohner die Polizei („Sachbeschädigung“).
- **Übersprühen:** Mit dem Target-Auge am fremden Tag (Spraydose nötig). Das alte Tag verschwindet, die andere Gang verliert Einfluss.
- **Entfernen:** Mit dem Target-Auge am Tag. Man braucht einen Graffiti-Entferner; die Polizei im Dienst braucht keinen. Dauer 15 s.

## Versteck

Am Versteck sehen nur Mitglieder dieser Gang das Target-Auge:
- **Lager:** gemeinsames Inventar mit 60 Plätzen und 600 kg.
- **Kasse:** getrennte Konten für Bargeld und Schwarzgeld. Einzahlen darf jedes Mitglied, auszahlen erst ab der „Rechten Hand“. Die Buchungen stehen in der Crew-App.

## Team-Befehle

- `/gangs` (ACE `command.gangs`, Standard `group.admin`) öffnet das Menü mit diesen Punkten:
  - Versteck setzen oder entfernen
  - Einfluss einer Gang zurücksetzen
  - Alle Gebiete freigeben
- Im **Admin-Tablet → Gangs** stehen Anträge, Genehmigen/Ablehnen, die Gang-Übersicht (Boss, Mitglieder, Gebiete, Kasse) und Auflösen. Die Rechte steuern `gangsView`, `gangsManage` und `gangDissolve` in `ds_admin/config.lua`.

## Technik

- **Gangs:** Qbox-Gangs, zur Laufzeit per `CreateGangs` angelegt (nicht in `shared/gangs.lua`). Mitglieder stehen in der Qbox-Tabelle `player_groups`. **Wichtig:** `set qbx:cleanPlayerGroups "false"` in `server.cfg` muss so bleiben – sonst löscht `qbx_core` beim Start alle Gang-Mitglieder, weil die Gangs zu dem Zeitpunkt noch nicht angelegt sind. Manuell aufräumen (nach dem Start, Konsole): `cleanplayergroups`.
- **Tabellen** (werden automatisch angelegt): `ds_gangs`, `ds_gang_antraege`, `ds_gang_einladungen`, `ds_gang_kasse`, `ds_gang_einfluss`, `ds_gang_tags`, `ds_gang_ansagen`.
- **Stadtteil-Erkennung auf dem Server:** `exports.ds_karte:Zone(coords)` und `exports.ds_karte:Zonen()`. Beide brauchen einen Kartenscan (`/kartescan`); ohne ihn funktionieren die Gebiete nicht.
- **Anbindungen:**
  - `ds_krimi` (Straßenverkauf): ruft `exports.ds_gangs:VerkaufBonus(src)` und `exports.ds_gangs:Verkauf(src, menge)` auf.
  - `ds_medical`: löst das Server-Event `ds_medical:server:bewusstlos (opfer, taeter)` aus.
- **Graffiti-Darstellung:** Textur per DUI (`html/tag.html`), gezeichnet als Marker an der Wand. Stehen Tags verdreht oder spiegelverkehrt, `Config.Graffiti.drehung` anpassen (z. B. `180.0` oder `90.0`).
