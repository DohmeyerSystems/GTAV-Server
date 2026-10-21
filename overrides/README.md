# overrides/

Eigene Änderungen an **mitgelieferten** Resources (Upstream). Pfade spiegeln `server-data/resources/`.

`scripts/fetch_resources.py` kopiert nach jedem Update alles aus diesem Ordner über die frisch geladenen Dateien. Damit gehen Config-Anpassungen bei Updates nicht verloren.

Regeln:
- Änderung an einer Upstream-Datei? → Datei **hier** ändern **und** nach `server-data/resources/` kopieren (bzw. `python3 scripts/fetch_resources.py` laufen lassen).
- Kommentare mit `[ds_...]` markieren, warum geändert wurde.
- Nach einem Update `git diff` prüfen: Hat Upstream die Originaldatei geändert, müssen die Änderungen hier nachgezogen werden.

| Datei | Änderung | Grund |
|---|---|---|
| `[qbx]/qbx_core/config/client.lua` | `useExternalCharacters = true` | Charakterauswahl kommt aus `ds_multichar` |
| `[standalone]/illenium-appearance/shared/config.lua` | `NewCharacterSections.Ped = false` | Seriöses RP: keine Tier-/NPC-Modelle bei Erstellung |
