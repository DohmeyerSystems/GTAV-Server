# [custom]

Hier kommen **eigene / zusätzliche Resources** hin (eigene Scripts, MLOs, Fahrzeuge, Kleidung, gekaufte Scripts).

- Dieser Ordner wird von `scripts/fetch_resources.py` **nie** überschrieben.
- Er wird in `server.cfg` per `ensure [custom]` gestartet.
- Reihenfolge wichtig? Dann statt `ensure [custom]` einzelne `ensure <name>` in `server.cfg` eintragen.
- Achtung bei gekauften/escrowed Scripts: Lizenz prüfen, bevor sie in ein (öffentliches) Repo kommen.
