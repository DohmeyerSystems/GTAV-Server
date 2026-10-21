# [ds] – Eigenentwicklungen

Alle selbst geschriebenen Resources. Prefix `ds_`. Basis: `qbx_core` + `ox_lib` + `ox_inventory`.

| Resource | Zweck | Config |
|---|---|---|
| `ds_whitelist` | Account-Whitelist (DB). Abgelehnte Spieler sehen ihre Discord-ID zum Bewerben. | `config.lua` |
| `ds_multichar` | Charakterauswahl und -erstellung (ersetzt die Auswahl aus qbx_core) | `config/shared.lua`, `config/server.lua` |
| `ds_einreise` | Einreise neuer Charaktere: Aussehen → Regelwerk-Befragung → (Team-Freigabe) → Ausweis + Handy | `config/shared.lua`, `config/server.lua` |

## Ablauf für neue Spieler

1. Verbinden → `ds_whitelist` prüft Discord-/License-ID (Admins kommen immer rein).
2. `ds_multichar`: Charakter anlegen (Name, Geburtsdatum, Geschlecht, Nationalität, Hintergrund). Alles wird serverseitig geprüft.
3. `ds_einreise`: Spawn am Flughafen LSIA in einer eigenen Dimension (Bucket 7700). Bereich kann nicht verlassen werden, Schießen deaktiviert.
4. Aussehen im illenium-appearance-Editor festlegen.
5. Am Schalter `[E]` → Befragung (6 zufällige Fragen, 5 richtig nötig, sonst 2 Min. Sperre).
6. Optional (`ServerConfig.StaffApproval = true`): Team gibt frei mit `/einreise freigeben <id>`.
7. Ausweis (`id_card` mit Charakterdaten) + Handy ins Inventar, Spieler in der Stadt.

## Befehle

| Befehl | Wer | Wirkung |
|---|---|---|
| `/whitelist add discord:123… [Notiz]` | Admin, Konsole | Freischalten |
| `/whitelist remove discord:123…` | Admin, Konsole | Entfernen |
| `/whitelist check discord:123…` | Admin, Konsole | Prüfen |
| `/einreise liste` | Support+ | Wer steckt gerade in der Einreise? |
| `/einreise freigeben <id>` | Support+ | Einreise sofort abschließen |
| `/einreise zuruecksetzen <id>` | Support+ | Zurück in die Befragung |
| `/einreise bereich` | Support+ | Einreisebereich betreten/verlassen |

Rechte: `server-data/permissions.cfg` (`ds.whitelist.bypass`, `ds.einreise.admin`). Admins: `add_principal identifier.fivem:<id> group.admin` in `secrets.cfg`.

## Testcheckliste nach dem Deploy

- [ ] Server-Konsole: keine Fehler beim Start von `ds_whitelist`, `ds_multichar`, `ds_einreise`
- [ ] Nicht-whitelisteter Account wird abgelehnt und sieht seine Discord-ID
- [ ] `/whitelist add …` → Account kommt rein
- [ ] Charakterauswahl erscheint, ungültige Namen werden abgelehnt (z. B. `Max1`)
- [ ] Neuer Charakter landet am Flughafen, Aussehen-Editor öffnet sich
- [ ] Nach dem Speichern: Hinweis zum Schalter, `[E]` startet die Befragung
- [ ] Durchfallen → Sperre; Bestehen → Ausweis + Handy, Bereich ist verlassen
- [ ] Ausloggen/Neuverbinden mitten in der Einreise → man landet wieder im passenden Schritt
- [ ] Bestehender Charakter spawnt an der letzten Position
