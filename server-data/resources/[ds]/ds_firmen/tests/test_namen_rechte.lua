-- Tests: Namensprüfung und Rechte
local ok, nicht, meldungen = 0, 0, {}
local function pruefe(bed, text) if bed then ok = ok + 1 else nicht = nicht + 1 meldungen[#meldungen + 1] = text end end

local R = Config.Namen
pruefe(Validierung.normName('Müllers Imbiss!') == 'muellersimbiss', 'normName Umlaut')
pruefe(Validierung.normName('Burger Shot') == Validierung.normName('burger-shot'), 'normName gleich')
pruefe(Validierung.firmenname('Müllers Imbiss', R) == 'Müllers Imbiss', 'gültiger Name')
pruefe(select(2, Validierung.firmenname('ab', R)) ~= nil, 'zu kurz')
pruefe(select(2, Validierung.firmenname(string.rep('x', 41), R)) ~= nil, 'zu lang')
pruefe(select(2, Validierung.firmenname('Sch<script>', R)) ~= nil, 'Sonderzeichen')
pruefe(select(2, Validierung.firmenname('H1tl3r Döner', R)) ~= nil, 'Leetspeak-Sperre')
pruefe(select(2, Validierung.firmenname('N A Z I Bar', R)) ~= nil, 'Sperre mit Leerzeichen')
pruefe(select(2, Validierung.firmenname('LSPD', R)) ~= nil, 'geschützt ganz')
pruefe(select(2, Validierung.firmenname('LSPD Security', R)) ~= nil, 'geschützt Teil')
pruefe(select(2, Validierung.firmenname('Polizeibedarf Meyer', R)) ~= nil, 'geschützt Teil 2')
pruefe(Validierung.firmenname('Sexton Sicherheit', R) == 'Sexton Sicherheit', 'kein Fehlalarm Sexton')
pruefe(Validierung.firmenname('Heilpraktiker Methodius', R) ~= nil, 'kein Fehlalarm Heil/Meth')
pruefe(Validierung.firmenname('Café Ökö', R) == 'Café Ökö', 'UTF-8-Länge')
pruefe(select(3, Validierung.firmenname('Café Ökö', R)) == 'cafeoekoe', 'norm mit Akzent')

pruefe(Validierung.zahl('12.7', 1, 100) == 12, 'zahl abrunden')
pruefe(Validierung.zahl('-5', 0, 10) == nil, 'zahl Grenze')
pruefe(Validierung.zahl(0/0) == nil, 'zahl NaN')
pruefe(Validierung.text('  a\n b  ', 1, 10) == 'a b', 'text säubern')

local bekannt = RechteLib.bekannt(Config.RechteKatalog)
pruefe(bekannt['kasse.kassieren'] and not bekannt['quatsch'], 'Katalog')
local neu = RechteLib.ausAlt({ kasse = true, preise = true, lager = false }, Config.RechteAlt)
pruefe(#neu == 3 and neu[1] == 'firma.oeffnen' and neu[2] == 'kasse.kassieren' and neu[3] == 'preise.setzen', 'ausAlt')
local b = RechteLib.bereinigen({ 'kasse.kassieren', 'kasse.kassieren', 'boese.recht', 5 }, bekannt)
pruefe(#b == 1, 'bereinigen')
local rolle = { rechte = { 'kasse.kassieren', 'lager.ansehen' } }
pruefe(RechteLib.hat(rolle, 'kasse.kassieren') and not RechteLib.hat(rolle, 'finanzen.konto'), 'hat')
pruefe(RechteLib.hat({ alles = true }, 'finanzen.konto'), 'alles')
pruefe(RechteLib.teilmenge({ 'kasse.kassieren' }, rolle) and not RechteLib.teilmenge({ 'finanzen.konto' }, rolle), 'teilmenge')
for _, v in pairs(Config.RollenVorlagen) do
    for _, r in ipairs(v) do pruefe(#RechteLib.bereinigen(r.rechte, bekannt) == #r.rechte, 'Vorlage nur bekannte Rechte: ' .. r.name) end
end

return ok, nicht, meldungen
