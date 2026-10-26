# [custom]

Hier kommen **eigene / zusätzliche Resources** hin (eigene Scripts, MLOs, Fahrzeuge, Kleidung, gekaufte Scripts).

- Dieser Ordner wird von `scripts/fetch_resources.py` **nie** überschrieben.
- Er wird in `server.cfg` per `ensure [custom]` gestartet.
- Reihenfolge wichtig? Dann statt `ensure [custom]` einzelne `ensure <name>` in `server.cfg` eintragen.
- Achtung bei gekauften/escrowed Scripts: Lizenz prüfen, bevor sie in ein (öffentliches) Repo kommen.
- **Große Spieldateien** (`.ytd`, `.ybn`, `.ydr`, `.ymap`, `.ytyp`, `.fxap` …) kommen **nicht** ins Repo (`.gitignore`, GitHub-Limit 100 MB). Ins Repo kommen nur `fxmanifest.lua`, Lua, Configs und Readmes. Die Spieldateien liegen nur auf dem Server – **eine Sicherung davon separat aufbewahren** (z. B. das Original-Download-Archiv), sonst fehlen sie bei einem Neuaufsetzen.


## Enthaltene Resources

| Resource | Was | Hinweise |
|---|---|---|
| `K4MB1-StarterShells` | Shells für leere Immobilien (`ds_immobilien`) | |
| `vwp_247shop` | 24/7-Innenraum | **Kollidiert mit `cfx-fm-supermarkets-interior-v2-sub`** ([fmfranco]) – nur eins von beiden starten |
| `zero_vinewoodfree` | Map Vinewood | |

Das nteam-MRPD liegt jetzt in `[nteam]` und wird **nicht** gestartet (ersetzt durch FM-MRPD in `[fmfranco]`).
| `(MLO) Fivem Supply - Astos & Shett 15 Locations` | MLO-Paket (15 Orte) | Braucht `/assetpacks` (verschlüsselt). Ordnername mit Leer- und Sonderzeichen – Lizenz und Startmeldungen in der Server-Konsole prüfen. |

**Nie zwei MLOs für denselben Ort gleichzeitig** (z. B. zwei Mission-Row-Reviere) – das erzeugt unsichtbare Kollisionen und Lücken.

**Keine geleakten/entschlüsselten Pakete** (z. B. „Decrypted by … FXAP“ im `fxmanifest.lua`): Verstoß gegen die Cfx.re-Bedingungen (Lizenzsperre möglich) und oft unvollständig. Gekaufte MLOs laufen verschlüsselt über `/assetpacks`.

**Neue MLOs einzeln testen:** Resource starten, FiveM-Cache leeren, vor Ort und in der Umgebung umsehen. Fehlende Nachbargebäude deuten auf mitgelieferte Occlusion-/Rockstar-Dateien hin (z. B. `hei_dt1_occl_05.ymap`, `m23_2_legacy_fixes.ymap` in `cfx-nteam-mapdata`).

**Würfelpark (Legion Square) fehlte** mit `cfx-nteam-mapdata`: Ursache waren `hei_dt1_occl_05.ymap` und/oder `m23_2_legacy_fixes.ymap` aus dem Paket. Auf dem Server liegen beide in `server-data/_mapdata_test/` (nicht geladen). Nach einem Update von `cfx-nteam-mapdata` erneut herausnehmen.

**Shells für leere Immobilien (`ds_immobilien`):** Ein kostenloses Shell-Paket (Starter-Paket eines Shell-Erstellers) als eigene Resource hier ablegen. Erwartete Modellnamen stehen in `ds_immobilien/config.lua` (`Config.Vorlagen`, Feld `shell`); fehlende Modelle werden im Makler-Menü ausgeblendet. Andere Namen im Paket → in der Config anpassen.
