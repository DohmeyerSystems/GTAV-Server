# [ds] – Eigenentwicklungen

Alle selbst geschriebenen Resources. Prefix `ds_`. Basis: `qbx_core` + `ox_lib` + `ox_inventory`.

| Resource | Zweck | Config |
|---|---|---|
| `ds_whitelist` | Account-Whitelist (DB). Abgelehnte Spieler sehen ihre Discord-ID zum Bewerben. | `config.lua` |
| `ds_multichar` | Charakterauswahl und -erstellung (ersetzt die Auswahl aus qbx_core) | `config/shared.lua`, `config/server.lua` |
| `ds_einreise` | Einreise neuer Charaktere: Aussehen → Regelwerk-Befragung → (Team-Freigabe) → Ausweis + Handy | `config/shared.lua`, `config/server.lua` |
| `ds_billing` | Rechnungen und Bußgelder: Ausstellen per ox_target (mit Vorlagen/Bußgeldkatalog), Bezahlen per `/rechnungen`, Geld aufs Firmenkonto + Provision, Stornieren | `config/shared.lua` |
| `ds_tablet` | Spieler-Tablet (OOC, Taste F6): Charakter, Rechnungen bezahlen, Server-Status, Support-Anfragen, Einstellungen. Team: `/reports` | `config/shared.lua` |
| `ds_logs` | Zentrale Logs: Konsole + **ein** Discord-Kanal (Webhook in `secrets.cfg`), gebündelt und mit Rate-Limit-Schutz | `config.lua` |
| `ds_medical` | Bewusstlosigkeit statt Tod, Notruf, Wiederbeleben durch Rettungsdienst, Krankenhaus-Respawn nach 10 Min. (nur illegale Items weg), Dienst an/aus | `config/shared.lua`, `config/server.lua` |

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
| `/reports` | Support+ | Offene Support-Anfragen: übernehmen, zum Spieler teleportieren, erledigen |
| `/reportstats` | Support+ | Statistik: erledigte Anfragen pro Teammitglied (7/30 Tage, gesamt, Ø Bearbeitungszeit) |
| `/revive [id]` | Mod+ | Spieler (oder sich selbst) wiederbeleben |
| `/charakterkill <Bürger-ID>` | Admin | Character Kill vorbereiten, Bestätigung mit `/charakterkill <Bürger-ID> ja <Grund>` – Charakter wird in `ds_charakterkills` archiviert und gelöscht |

## Tod und Rettungsdienst (`ds_medical`)

- Bei 0 HP wird man **bewusstlos** statt tot (liegt am Boden, nur Kamera, Chat und Sprechen möglich). Andere können einen durchsuchen.
- **[G]**: Notruf an alle Sanitäter im Dienst (Benachrichtigung + Marker + Wegpunkt), max. alle 2 Min.
- Sanitäter im Dienst mit **Erste-Hilfe-Kasten** (`firstaid`, Medizinschrank im Pillbox) → ox_target am Spieler → „Wiederbeleben“ (10 s). Inventar bleibt komplett.
- Nach **10 Minuten** automatisch im nächsten Krankenhaus (Pillbox, Sandy, Paleto). Dabei gehen **nur illegale Items** verloren (Liste in `config/server.lua`; Waffen/Munition zählen dazu, bis es einen Waffenschein gibt – außer für Polizei).
- Ausloggen während der Bewusstlosigkeit bringt nichts: Zustand und Restzeit werden im Charakter gespeichert.
- Rettungsdienst-Job zuweisen: `/setjob <id> ambulance <rang 0-4>` (qbx_core). Dienst an/aus: `[E]` am Empfang der Krankenhäuser.

Rechte: `server-data/permissions.cfg` (`ds.whitelist.bypass`, `ds.einreise.admin`). Admins: `add_principal identifier.fivem:<id> group.admin` in `secrets.cfg`.

## Rechnungen und Bußgelder (`ds_billing`)

- **Ausstellen:** Wer einen Job aus `Config.Jobs` hat und **im Dienst** ist, sieht am Spieler (ox_target, max. 3 m) „Rechnung / Bußgeld ausstellen“. Polizei und Rettungsdienst wählen zuerst eine Vorlage aus dem Katalog oder „Freier Betrag“.
- **Bezahlen:** `/rechnungen` zeigt alle offenen Posten; bezahlt wird vom Bankkonto (nur mit Deckung).
- **Geld:** geht auf das Firmenkonto des Jobs (Renewed-Banking, sichtbar im Kontoauszug). Optional erhält der Aussteller eine Provision (`commission`, z. B. Rettungsdienst 10 %, Polizei 0 %), auch wenn er offline ist.
- **Stornieren:** unter `/rechnungen` → „Rechnungen von <Firma> verwalten“ – der Aussteller selbst oder der Chef.
- Alles steht in der Tabelle `ds_rechnungen` (inkl. bezahlt/storniert, von wem, wann).

## Spieler-Tablet (`ds_tablet`)

![Tablet](../../../docs/images/tablet-1-charakter.png)

- **F6** (oder `/tablet`) öffnet das Tablet, **ESC** schließt es. Taste änderbar in den FiveM-Tastenbelegungen.
- **Charakter:** Name, Bürger-ID, Server-ID, Bargeld/Bank, Geburtsdatum, Nationalität, Telefon, Kontonummer, Job/Rang/Dienst, Gruppierung, Lizenzen.
- **Rechnungen:** offene Rechnungen/Bußgelder aus `ds_billing` direkt bezahlen (Badge zeigt die Anzahl).
- **Server & Support:** Spieler online, Polizei/Rettungsdienst im Dienst (nur Anzahl), Discord/Regelwerk, Support-Anfrage mit Kategorie (Team wird sofort benachrichtigt), Status der eigenen Anfragen.
- **Einstellungen:** Streamer-Modus (blendet Geld, Telefon- und Kontonummer aus), Größe, Akzentfarbe, Tastenübersicht, HUD-Einstellungen. Gespeichert lokal pro PC.
- **Support-Gespräch:** Spieler klicken im Tablet auf ihre Anfrage und sehen den Verlauf; solange sie offen ist, können sie antworten. Neue Team-Antworten sind markiert („Antwort vom Team“) und kommen zusätzlich als Benachrichtigung.
- **Team (`/reports`):** Anfrage öffnen → Verlauf inkl. interner Notizen (🔒, nur Team sichtbar) → Übernehmen, Antworten, Notiz, zum Spieler teleportieren, Spieler holen, erledigen. Antwortet der Spieler, wird der Bearbeiter benachrichtigt (sonst das ganze Team).
- **Statistik (`/reportstats`):** erledigte Anfragen pro Teammitglied, auch in der Server-Konsole nutzbar.
- Tabellen: `ds_reports`, `ds_report_nachrichten`.
- Texte von Spielern werden im Tablet nur als Text dargestellt (kein HTML), damit niemand über Rechnungsgründe o. Ä. Code einschleusen kann.

## Logs (`ds_logs`)

Alle `ds_*`-Resources loggen in **einen** Discord-Kanal (und immer in die Server-Konsole):

| Kategorie | Was |
|---|---|
| Charakter | erstellt, geladen, selbst gelöscht |
| Whitelist | abgelehnte Verbindungen (mit Kennungen), freigeschaltet, entfernt |
| Einreise | abgeschlossen bzw. vom Team freigegeben |
| Medizin | bewusstlos (inkl. Verursacher, falls Spieler), Wiederbelebung, Krankenhaus-Respawn |
| Rechnung | ausgestellt, bezahlt (Firma/Provision), storniert |
| Support | neue Anfrage, übernommen, Antwort, abgeschlossen |
| Team-Aktion | `/revive`, Character Kill, Teleport/Holen aus dem Support |

Jeder Eintrag zeigt Spielername, Server-ID, Charakter + Bürger-ID, Discord (als Erwähnung, ohne Ping) und License.
Einrichten: in Discord Kanal → Einstellungen → Integrationen → Webhooks → Neuer Webhook → URL kopieren, dann in `server-data/secrets.cfg`:
`set ds_logs:webhook "https://discord.com/api/webhooks/..."`. Ohne Webhook wird nur in die Konsole geloggt.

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
- [ ] Sterben (z. B. vom Dach springen) → bewusstlos, Countdown 10:00, [G] sendet Notruf
- [ ] Sanitäter im Dienst mit `firstaid` kann über ox_target wiederbeleben
- [ ] Nach Ablauf: Respawn im nächsten Krankenhaus, nur illegale Items weg
- [ ] Bewusstlos ausloggen und wieder einloggen → wieder bewusstlos, Restzeit läuft weiter
- [ ] `/charakterkill` fragt erst nach Bestätigung, danach Eintrag in `ds_charakterkills`
- [ ] Polizist im Dienst stellt Bußgeld aus Katalog aus → Empfänger bekommt Hinweis
- [ ] `/rechnungen` zeigt den Posten, Bezahlen zieht Bankgeld ab, Firmenkonto `police` steigt
- [ ] Ohne Deckung: Bezahlen wird abgelehnt
- [ ] Aussteller storniert eine offene Rechnung → verschwindet beim Empfänger
- [ ] F6 öffnet das Tablet, ESC schließt es, Maus ist danach wieder frei
- [ ] Rechnung im Tablet bezahlen → Liste und Kontostand aktualisieren sich
- [ ] Support-Anfrage senden → Teammitglied bekommt Benachrichtigung, `/reports` zeigt sie
- [ ] Streamer-Modus blendet Geld/Nummern aus und bleibt nach Neustart erhalten
- [ ] Team antwortet über `/reports` → Spieler bekommt Benachrichtigung, sieht die Antwort im Tablet-Verlauf und kann antworten
- [ ] Interne Notiz ist für den Spieler **nicht** sichtbar
- [ ] `/reportstats` zeigt erledigte Anfragen pro Teammitglied
- [ ] Webhook gesetzt → Einträge erscheinen im Discord-Kanal (z. B. Charakter laden, Rechnung ausstellen)
