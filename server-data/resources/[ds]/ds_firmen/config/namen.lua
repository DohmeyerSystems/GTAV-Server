-- Firmennamen: automatische Sperrliste. Verglichen wird die normalisierte Form
-- (klein, Umlaute → ae/oe/ue/ss, Leetspeak 0→o 1→i 3→e 4→a 5→s 7→t @→a $→s, nur a–z und 0–9).
Config.Namen = {
    min = 3, max = 40,
    -- Teilwörter, die nirgends im Namen vorkommen dürfen (normalisiert). Vorsicht mit kurzen Wörtern:
    -- „heil“ würde „Heilpraktiker“ sperren, „meth“ die „Methode“ – solche Wörter nur als ganze Namen in geschuetzt.
    sperrwoerter = {
        'nazi', 'hitler', 'siegheil', 'ss88', 'kkk', 'nigger', 'nigga', 'neger', 'fotze', 'hure', 'hurensohn', 'wichser', 'schwuchtel', 'spast', 'spasti',
        'fuck', 'cunt', 'bitch', 'porno', 'pedo', 'kinderporno', 'terror', 'jihad', 'cocaine', 'kokain', 'heroin',
    },
    -- Ganze Namen (normalisiert), die Behörden/Staatsbetrieben vorbehalten sind
    geschuetzt = {
        'lspd', 'bcso', 'sasp', 'polizei', 'police', 'sheriff', 'fbi', 'staat', 'staatskasse', 'stadtverwaltung', 'gewerbeamt', 'arbeitsamt', 'rathaus',
        'rettungsdienst', 'krankenhaus', 'pillboxhill', 'feuerwehr', 'lossantoscustoms', 'lscustoms', 'mazebank', 'fleeca', 'aurelialife',
    },
    -- Teilwörter, die einen Behördennamen vortäuschen
    geschuetztTeil = { 'lspd', 'bcso', 'sasp', 'polizei', 'police', 'sheriff', 'staatlich', 'behoerde' },
}
