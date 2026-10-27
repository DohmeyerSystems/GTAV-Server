# ds_web – Dienstzahlen für die Website

Warum: Qbox hält „im Dienst“ nur im Arbeitsspeicher (`PlayerData.job.onduty`) und schreibt `players.job` erst beim Speichern/Ausloggen. Eine View auf `players` zeigt deshalb 0, obwohl Polizisten im Dienst sind. Diese kleine Ressource schreibt den **Live-Zustand** alle 30 s (und sofort bei Dienstwechsel) in die Tabelle `web_dienst`.

## Einbau (Spielserver)

1. Ordner `ds_web` nach `server-data/resources/[ds]/ds_web` kopieren.
2. `sql/web_dienst.sql` in der Spieldatenbank ausführen (legt View + Rechte an):
   `mariadb gtav < sql/web_dienst.sql`
3. In der `server.cfg` hinter den anderen ds_-Ressourcen: `ensure ds_web`
4. Server neu starten oder `refresh` + `ensure ds_web` in der Konsole.

Prüfen: `SELECT * FROM gtav.web_dienst;` – nach 30 s stehen dort `police`/`ambulance` mit Anzahl und Zeit.

Website: In Plesk `FIVEM_JOBS_POLIZEI=police` und `FIVEM_JOBS_RETTUNG=ambulance` (mehrere Jobs kommagetrennt, z. B. `police,bcso`). Die Kachel aktualisiert sich alle 30–60 s.
