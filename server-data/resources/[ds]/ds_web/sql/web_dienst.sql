-- Einmalig in der Spieldatenbank (gtav) ausführen. Die Tabelle legt ds_web auch selbst an; die View braucht die Website.
CREATE TABLE IF NOT EXISTS web_dienst (
  job VARCHAR(40) NOT NULL PRIMARY KEY,
  anzahl INT UNSIGNED NOT NULL DEFAULT 0,
  zeit DATETIME NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Nur Werte, die höchstens 2 Minuten alt sind (sonst steht der Spielserver und die Website zeigt „–“)
CREATE OR REPLACE VIEW v_web_dienst AS
SELECT job, anzahl FROM web_dienst WHERE zeit >= NOW() - INTERVAL 2 MINUTE;

GRANT SELECT ON gtav.v_web_dienst TO 'aurelia_web'@'77.90.63.15';
FLUSH PRIVILEGES;
