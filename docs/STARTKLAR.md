# Startklar: Inbetriebnahme

Alles, was vor dem ersten Spieler ingame geprüft oder eingestellt werden muss, steht in **`/startklar`** (Team, `group.admin`). Diese Datei erklärt den Ablauf; die eigentliche Liste und alle Werkzeuge sind im Menü.

## Vorher

1. Auf dem Server: `sudo ./scripts/sync.sh --nur-holen`
2. In der Server-Konsole: `refresh`, `ensure ds_startklar`, `restart ds_handy`
3. Konsole: `startklar` gibt die automatischen Prüfungen als Text aus (ohne Spiel).

## Ablauf im Spiel

`/startklar` öffnet:

| Eintrag | Was |
|---|---|
| Automatische Prüfungen | Laufen bei jedem Öffnen: Resources gestartet, Testmodus aus, OneSync, Webhook gesetzt (nur ja/nein), Polizei-Ränge, Revier und Zellen, Kartenscan, Gewerbeamt und freigegebene Flächen, Arbeitsamt, Werkstätten, Mobilfunkladen, Möbelhaus und Immobilien, Toiletten/Duschen, Krimi-Orte, doppelte Orte in `/orte`, lesbare Configs. |
| A Pflicht vor dem ersten Spieler | 11 Aufgaben (Spawn, Krankenhaus, Polizei, Autohaus, Preise, Teamränge, Erreichbarkeit). |
| B Stadt einrichten | 11 Aufgaben (Kartenscan, Firmen, Arbeitsamt, Fahrschule, Nahverkehr, Werkstätten, Banken, Handy, Immobilien, Alltag, Krimi). |
| C Große Testrunde | Testcheckliste, Firmen O–W, Telefon TEL1–TEL12, Aufzüge AUF1–AUF8, Bericht. |
| Rundgang: alle Punkte | Jede Koordinate aus den Configs (ca. 260) und alle ingame gesetzten Punkte, nach Bereich. |
| Bericht speichern | Schreibt `ds_startklar/data/bericht.md`. |

Jede Aufgabe zeigt Anleitung, Ergebnis der zugehörigen automatischen Prüfung, die passenden Rundgänge und einen Knopf für das Werkzeug (`/orte`, `/pdpunkt`, `/firmenadmin`, …). Bewerten: **Erledigt**, **Problem** (mit Notiz) oder **Später**.

### Rundgang

1. Bereich wählen → **Rundgang starten**: Du wirst zum ersten offenen Punkt teleportiert, der Punkt ist orange markiert (mit Blickrichtung).
2. Passt er: **In Ordnung – weiter zum nächsten** → automatisch der nächste Punkt.
3. Passt er nicht: Stell dich (oder das Fahrzeug bei Ausparkplätzen) genau an die richtige Stelle, Blick in die richtige Richtung → **Problem: die richtige Stelle ist hier**. Deine Position kommt mit in den Bericht, ich trage sie in die Config ein.
4. Punkte von Krankenhaus, Autohaus und Bankschaltern kannst du auch selbst mit `/orte` verschieben (Knopf im Punkt).
5. Punkte, die nicht in die Welt gehören (z. B. reine Kamerapositionen), mit **Überspringen** markieren.

## Bericht an die Entwicklung

1. `/startbericht` (oder im Menü „Bericht speichern“)
2. Auf dem Server: `sudo ./scripts/sync.sh "Startklar-Bericht"`
3. Mir Bescheid geben. Der Bericht enthält Fehler und Warnungen, alle Punkte mit Problem (jetzige und richtige Koordinate, Notiz) und den Stand jeder Aufgabe.

Der Stand liegt in `ds_startklar/data/status.json` und bleibt über Neustarts erhalten. Mehrere Teammitglieder können parallel prüfen.

## Was nicht automatisch geht

- **Discord-Webhook** und **Teamränge** trägst du selbst in `secrets.cfg` bzw. `permissions.cfg` ein. Die Prüfung sieht beim Webhook nur, ob er gesetzt ist.
- **Erreichbarkeit von außen** (Port 30120 TCP/UDP): von einem anderen Anschluss verbinden.
- **Preise und Ränge**: Wünsche als Notiz an der Aufgabe – ich setze sie um.
