# [custom]

Hier kommen **eigene / zusätzliche Resources** hin (eigene Scripts, MLOs, Fahrzeuge, Kleidung, gekaufte Scripts).

- Dieser Ordner wird von `scripts/fetch_resources.py` **nie** überschrieben.
- Er wird in `server.cfg` per `ensure [custom]` gestartet.
- Reihenfolge wichtig? Dann statt `ensure [custom]` einzelne `ensure <name>` in `server.cfg` eintragen.
- Achtung bei gekauften/escrowed Scripts: Lizenz prüfen, bevor sie in ein (öffentliches) Repo kommen.
- **Große Spieldateien** (`.ytd`, `.ybn`, `.ydr`, `.ymap`, `.ytyp`, `.fxap` …) kommen **nicht** ins Repo (`.gitignore`, GitHub-Limit 100 MB). Ins Repo kommen nur `fxmanifest.lua`, Lua, Configs und Readmes. Die Spieldateien liegen nur auf dem Server – **eine Sicherung davon separat aufbewahren** (z. B. das Original-Download-Archiv), sonst fehlen sie bei einem Neuaufsetzen.

## Enthaltene Resources

### `prompt_mrpd` – Mission Row PD (PROMPT STUDIO)
- Ersetzt das Standard-Revier (`hei_heist_police_dlc` wird abgeschaltet). Etagen: Tiefgarage, Erdgeschoss (Empfang), Büroetage, Dach. Aufzug: [E] in der Kabine.
- **Revier-Punkte** (Dienst, Umkleide, Waffenkammer, Spinde, Asservaten, MDT, Empfang, Waffenbehörde, Fuhrpark) setzt das Team ingame mit **`/pdpunkt`** (`ds_police`). Bis dahin gelten die alten Koordinaten – die liegen im neuen Gebäude ggf. in Wänden.
- **Türen:** mit ox_doorlock ingame anlegen (`/doorlock`, Team): Tür anvisieren, Gruppen `police`/`bcso`/`sasp` eintragen.
- **Umschalten:** `/mrpdset briefing classroom|briefing`, `/mrpdset training killhouse|cqb`, `/mrpdset gym on`, `/mrpdset lifts on` (Team). `mrpdcheck` (F8) zeigt den Zustand.
- **[ds]-Anpassungen** (bei einem Update des MLO erneut prüfen): Aufzug deutsch (`config.lua`, `standalone/ui/index.html`); die `.gfx`-Pfade in `fxmanifest.lua` zeigen auf `stream/` statt `stream/interior/additions/`, weil die Dateien dort liegen.
- Optionales Zusatzpaket `prompt_mrpd_scripts` (animierter Aufzug, animiertes Gym) ist nicht installiert – dann läuft automatisch der eingebaute „Standalone“-Modus.
