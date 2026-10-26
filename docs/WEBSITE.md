# Website aurelia-life.de – Datenbankzugang

Die Website liest Daten aus der Spieldatenbank (Statistik, Weazel News, Firmen, Gangs, Gebiete) und speichert Whitelist-Bewerbungen. Dafür gibt es einen **eigenen Datenbank-Nutzer mit minimalen Rechten**.

## Einrichten (einmalig, auf dem Server)

```bash
cd /opt/fivem/GTAV-Server
sudo ./scripts/sync.sh --nur-holen
sudo ./scripts/setup-web-db.sh        # fragt ein neues Passwort ab (mind. 16 Zeichen, z. B. openssl rand -base64 24)
```

Voraussetzung: Der Spielserver lief mindestens einmal mit `ds_firmen`, `ds_gangs` und `ds_handy` (sonst fehlen Tabellen). Erneut ausführen ist gefahrlos – z. B. um das Passwort zu ändern oder nach Änderungen an den Views.

## Was der Website-Nutzer `aurelia_web` darf

| Datenbank | Rechte |
|---|---|
| Spieldatenbank (`qbox`) | **nur SELECT auf die Views `v_web_*`** – kein Zugriff auf Tabellen wie `players` (Lizenzen, Geld) |
| `aurelia_web` (eigene DB) | SELECT, INSERT, UPDATE – für `web_bewerbungen` |

Die Website läuft am besten auf **demselben Server** und verbindet sich über `127.0.0.1`. Port 3306 **nicht** ins Internet öffnen.

## Views (sql/web/web_views.sql)

| View | Spalten |
|---|---|
| `v_web_statistik` | `einwohner`, `fahrzeuge`, `firmen`, `gangs`, `artikel` (eine Zeile) |
| `v_web_news` | `id`, `titel`, `text`, `autor_name`, `eilmeldung` (0/1), `hat_bild` (0/1), `veroeffentlicht` (DATETIME) |
| `v_web_news_bilder` | `artikel` (= News-ID), `bild` (Data-URL, z. B. `data:image/jpeg;base64,…`) |
| `v_web_firmen` | `id`, `name`, `typ`, `branche` (Klartext), `standort`, `geoeffnet` (0/1) |
| `v_web_gangs` | `id`, `label`, `kuerzel`, `farbe` (Hex), `gegruendet` (DATETIME) |
| `v_web_gebiete` | `zone` (GTA-Zone, z. B. `DAVIS`), `stadtteil` (Klartext), `gang`, `gang_label`, `farbe` (Hex), `einfluss` – nur Gebiete, die eine Gang besitzt (Einfluss ≥ 40) |

Tabelle `aurelia_web.web_bewerbungen`: `id`, `discord_name`, `alter_jahre`, `erfahrung`, `charakteridee`, `regelwerk_gelesen`, `status` (`offen`/`angenommen`/`abgelehnt`), `notiz_team`, `erstellt_am`, `bearbeitet_am`.

Live-Daten ohne Datenbank (Spieler online, max. Spieler): öffentliche FiveM-Endpunkte `http://SERVER-IP:30120/info.json` und `/players.json` – auf der Website nur die **Anzahl** zeigen, keine Namen.

## Ersatz für den Datenbank-Abschnitt im Claude-Design-Prompt

```text
## Datenbank (MariaDB 10.11) – die Views und der Nutzer existieren bereits, NICHT selbst anlegen
Verbindung über .env: DB_HOST, DB_PORT, DB_USER, DB_PASSWORD, DB_NAME (Spieldaten, nur lesen), DB_WEB_NAME (Bewerbungen).
Lesen nur aus diesen Views in DB_NAME:
- v_web_statistik: einwohner, fahrzeuge, firmen, gangs, artikel (eine Zeile)
- v_web_news: id, titel, text, autor_name, eilmeldung (0/1), hat_bild (0/1), veroeffentlicht (DATETIME) – sortieren nach veroeffentlicht DESC, max. 50
- v_web_news_bilder: artikel (= v_web_news.id), bild (Data-URL) – nur laden, wenn hat_bild = 1
- v_web_firmen: id, name, typ, branche, standort, geoeffnet (0/1)
- v_web_gangs: id, label, kuerzel, farbe (Hex), gegruendet
- v_web_gebiete: zone (GTA-Zonenkürzel wie DAVIS), stadtteil, gang, gang_label, farbe (Hex), einfluss
Schreiben nur in DB_WEB_NAME.web_bewerbungen: discord_name, alter_jahre, erfahrung, charakteridee, regelwerk_gelesen (status und erstellt_am setzt die Datenbank).
Für die Gebietskarte: Stadtteile als Flächen auf einer Los-Santos-Karte anhand des Zonenkürzels einfärben (Karte/Umrisse als Platzhalter, ich liefere später passende Koordinaten).
```
