// Telefon-Ergänzungen: Mailbox (Sprachnachricht als Transkript), Sperrliste, Gruppen-Chats.
'use strict';

const MAILBOX = { liste: [], geladen: false };
const MAILBOX_GRUENDE = ['Keine Antwort', 'Abgelehnt', 'Der Teilnehmer ist zurzeit nicht erreichbar.'];

// ------------------------------------------------------------------ Mailbox
function mailboxInhalt(p) {
    const l = MAILBOX.liste;
    return `<div class="kopf"><h1>Mailbox</h1></div><div class="inhalt">${!MAILBOX.geladen ? '<div class="leer">Lade …</div>' : l.length
        ? `<div class="gruppe">${l.map((m) => `<div class="reihe mailbox-zeile ${Number(m.gehoert) ? '' : 'neu'}" data-act="mailboxAuf" data-arg="${m.id}">
            ${Number(m.gehoert) ? '<span class="punkt-leer"></span>' : '<span class="punkt-blau"></span>'}
            <div class="label"><div style="display:flex;justify-content:space-between"><b>${esc(nameVon(m.von))}</b><span class="wert" style="font-size:0.85em">${esc(zeitKurz(m.zeit))}</span></div>
            ${String(p.offen) === String(m.id) ? `<div class="mailbox-text">„${esc(m.text)}“</div><div class="mailbox-knoepfe"><button class="link" data-act="anrufen" data-arg="${esc(m.von)}">Rückruf</button><button class="link" data-act="chat" data-arg="${esc(m.von)}">Nachricht</button><button class="link rot" data-act="mailboxLoeschen" data-arg="${m.id}">Löschen</button></div>`
                : `<small>Sprachnachricht · ${Math.max(3, Math.round(String(m.text).length / 12))} s</small>`}</div></div>`).join('')}</div>
            <div class="gruppe-fuss" style="margin-top:-0.8em">Sprachnachrichten werden automatisch als Text angezeigt (Transkript).</div>`
        : '<div class="leer"><b>Keine Sprachnachrichten</b></div>'}</div>`;
}

async function mailboxLaden() {
    const [l] = await server('mailboxListe');
    MAILBOX.liste = liste(l); MAILBOX.geladen = true;
    S.inhalte.mailboxNeu = MAILBOX.liste.filter((m) => !Number(m.gehoert)).length;
}

ANSICHTEN.mailboxSprechen = (p) => ({
    klasse: 'anruf', weiss: true,
    html: `<div class="avatar gross">${initialen(kontaktVon(p.nummer) ? nameVon(p.nummer) : '')}</div><div class="a-name">${esc(nameVon(p.nummer))}</div>
        <div class="a-status" id="mb-status">Mailbox: „Bitte sprechen Sie nach dem Signalton.“</div>
        <div class="notruf-box" style="margin-top:1.2em"><textarea id="mb-text" maxlength="500" placeholder="Was möchtest du sagen?"></textarea></div>
        <div class="a-knoepfe" style="margin-top:auto"><div class="a-knopf"><div class="anruf-knopf rot" data-act="mailboxAuflegen">${I.telefon}</div>Auflegen</div>
            <div class="a-knopf"><div class="anruf-knopf" data-act="mailboxSenden" style="background:#0a84ff">${I.senden}</div>Senden</div></div>`,
    nachher(el) {
        const z = ac().destination; const t = ac().currentTime + 0.6; note(z, 1000, t, 0.45, 'sine', 0.12); // Signalton
        const start = Date.now();
        const timer = setInterval(() => { const s = el.querySelector('#mb-status'); if (!s || aktuelleAnsicht !== 'mailboxSprechen') return clearInterval(timer); if (Date.now() - start > 1200) s.textContent = `Aufnahme · ${dauerText(Math.floor((Date.now() - start) / 1000))}`; }, 500);
        setTimeout(() => { const ta = el.querySelector('#mb-text'); if (ta) ta.focus(); }, 300);
    },
});

// Nach einem nicht angenommenen Anruf: Mailbox anbieten
const anrufVorbeiOhneMailbox = anrufVorbei;
anrufVorbei = function (grund) { // eslint-disable-line no-func-assign
    const war = S.anruf;
    anrufVorbeiOhneMailbox(grund);
    if (war && war.status === 'raus' && !war.notruf && MAILBOX_GRUENDE.includes(grund) && S.entsperrt) {
        setTimeout(() => { if (!S.anruf && S.offen) oeffne('mailboxSprechen', { nummer: war.nummer }, 'auf'); }, 1600);
    }
};

// ------------------------------------------------------------------ Gruppen
ANSICHTEN.gruppeNeu = () => ({
    html: `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck">Abbrechen</button><span class="titel">Neue Gruppe</span><button class="link" data-act="gruppeAnlegen" style="font-weight:600">Erstellen</button></div></div>
        <div class="inhalt" style="padding-top:1em">
            <div class="gruppe"><div class="reihe"><input id="gr-name" class="feld-voll" maxlength="40" placeholder="Gruppenname"></div></div>
            <div class="gruppe-titel">Mitglieder</div>
            <div class="gruppe">${S.inhalte.kontakte.map((k) => `<div class="reihe" data-act="gruppeWahl" data-arg="${esc(k.nummer)}"><div class="label">${esc(k.name)}<small>${esc(nummerHuebsch(k.nummer))}</small></div><span class="haken gr-haken" data-nr="${esc(k.nummer)}"></span></div>`).join('')}
                <div class="reihe"><input id="gr-nummer" class="feld-voll" maxlength="20" placeholder="Weitere Nummer"></div></div>
            <div class="gruppe-fuss">Mindestens zwei weitere Personen. Gruppen laufen über iMessage (mobile Daten oder WLAN).</div>
        </div>`,
    nachher(el) { setTimeout(() => el.querySelector('#gr-name').focus(), 80); },
});

ANSICHTEN.gruppeInfo = (p) => {
    const g = gruppeVon(p.id) || { gruppe: 'Gruppe', mitglieder: [] };
    return {
        html: `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck"><span class="chev"></span>Zurück</button><span></span></div></div>
            <div class="inhalt"><div class="kontaktkarte"><div class="avatar gross gruppe">${I.gruppe}</div><h2>${esc(g.gruppe)}</h2></div>
                <div class="gruppe"><div class="reihe blau" data-act="gruppeUmbenennen" data-arg="${esc(p.id)}">Gruppe umbenennen</div></div>
                <div class="gruppe-titel">${liste(g.mitglieder).length} Mitglieder</div>
                <div class="gruppe">${liste(g.mitglieder).map((m) => `<div class="reihe"><div class="avatar" style="width:2em;height:2em;font-size:0.8em">${initialen(kontaktVon(m) ? nameVon(m) : '')}</div><div class="label">${m === meineNummer() ? 'Ich' : esc(nameVon(m))}<small>${esc(nummerHuebsch(m))}</small></div></div>`).join('')}
                    <div class="reihe blau" data-act="gruppeHinzu" data-arg="${esc(p.id)}">Mitglied hinzufügen</div></div>
                <div class="gruppe"><div class="reihe rot" data-act="gruppeVerlassen" data-arg="${esc(p.id)}">Gruppe verlassen</div></div></div>`,
    };
};

const chatNeuOhneGruppe = aktionen.chatNeu;
Object.assign(aktionen, {
    async chatNeu() {
        const r = await alertBox({ titel: 'Neu', knoepfe: [{ label: 'Abbrechen' }, { label: 'Gruppe' }, { label: 'Nachricht' }] });
        if (r.i === 2) chatNeuOhneGruppe(); else if (r.i === 1) oeffne('gruppeNeu', {});
    },
    gruppeWahl(nr) { const h = document.querySelector(`.gr-haken[data-nr="${CSS.escape(nr)}"]`); if (h) h.innerHTML = h.innerHTML ? '' : I.haken; },
    async gruppeAnlegen() {
        const name = $('#gr-name').value.trim();
        const nummern = [...document.querySelectorAll('.gr-haken')].filter((h) => h.innerHTML).map((h) => h.dataset.nr);
        const extra = $('#gr-nummer').value.replace(/[^\d+]/g, ''); if (extra) nummern.push(extra);
        const [ok, id] = await server('gruppeErstellen', name, nummern);
        if (!ok) return hinweis('Gruppe', id || 'Nicht möglich.');
        S.inhalte.chats.unshift({ partner: id, gruppe: name, mitglieder: [meineNummer(), ...nummern], letzte: '', zeit: Math.floor(Date.now() / 1000), ungelesen: 0 });
        S.stapel.pop(); chatOeffnen(id);
    },
    gruppeInfo(id) { oeffne('gruppeInfo', { id }); },
    async gruppeUmbenennen(id) {
        const r = await alertBox({ titel: 'Gruppe umbenennen', eingabe: { max: 40, platzhalter: 'Name' }, knoepfe: [{ label: 'Abbrechen' }, { label: 'Sichern' }] });
        if (r.i !== 1 || !r.wert.trim()) return;
        const [ok] = await server('gruppeAendern', id, { name: r.wert.trim() });
        if (ok) { const g = gruppeVon(id); if (g) g.gruppe = r.wert.trim(); neuZeichnen(); }
    },
    async gruppeHinzu(id) {
        const r = await alertBox({ titel: 'Mitglied hinzufügen', eingabe: { max: 30, platzhalter: 'Nummer oder Kontaktname' }, knoepfe: [{ label: 'Abbrechen' }, { label: 'Hinzufügen' }] });
        if (r.i !== 1 || !r.wert) return;
        const k = S.inhalte.kontakte.find((x) => x.name.toLowerCase() === r.wert.trim().toLowerCase());
        const nr = k ? k.nummer : r.wert.replace(/[^\d+]/g, '');
        const [ok, msg] = await server('gruppeAendern', id, { hinzu: nr });
        if (!ok) return hinweis('Gruppe', msg || 'Nicht möglich.');
        const g = gruppeVon(id); if (g) g.mitglieder = [...liste(g.mitglieder), nr]; neuZeichnen();
    },
    async gruppeVerlassen(id) {
        const r = await alertBox({ titel: 'Gruppe verlassen?', text: 'Du bekommst keine Nachrichten dieser Gruppe mehr.', knoepfe: [{ label: 'Abbrechen' }, { label: 'Verlassen', rot: true }] });
        if (r.i !== 1) return;
        await server('gruppeAendern', id, { verlassen: true });
        S.inhalte.chats = S.inhalte.chats.filter((c) => c.partner !== id);
        S.stapel = [{ name: 'home' }, { name: 'nachrichten' }]; rendern('zurueck');
    },

    // Mailbox
    async mailboxSenden() {
        const p = aktuell().p; const text = ($('#mb-text') || {}).value || '';
        if (text.trim().length < 2) return hinweis('Mailbox', 'Sprich zuerst etwas auf.');
        const [ok, msg] = await server('mailbox', p.nummer, text);
        if (!ok) return hinweis('Mailbox', msg || 'Nicht möglich.');
        aktionen.mailboxAuflegen(true);
    },
    mailboxAuflegen(gesendet) {
        S.anrufEndeName = nameVon(aktuell().p.nummer); S.anrufEndeGrund = gesendet === true ? 'Nachricht hinterlassen' : 'Anruf beendet';
        S.stapel.pop(); if (!S.stapel.length) S.stapel = [{ name: 'home' }]; rendern('zurueck');
    },
    async mailboxAuf(id) {
        const p = aktuell().p; p.offen = String(p.offen) === String(id) ? null : id;
        const m = MAILBOX.liste.find((x) => String(x.id) === String(id));
        if (m && !Number(m.gehoert)) { m.gehoert = 1; S.inhalte.mailboxNeu = Math.max(0, (S.inhalte.mailboxNeu || 0) - 1); server('mailboxAktion', m.id, 'gehoert'); }
        neuZeichnen();
    },
    async mailboxLoeschen(id) {
        await server('mailboxAktion', Number(id), 'loeschen');
        MAILBOX.liste = MAILBOX.liste.filter((x) => String(x.id) !== String(id)); neuZeichnen();
    },

    // Sperrliste
    async nummerSperren(nr) {
        const an = !gesperrt(nr);
        if (an) {
            const r = await alertBox({ titel: 'Anrufer blockieren?', text: 'Du erhältst keine Anrufe, Nachrichten und Sprachnachrichten mehr von dieser Nummer.', knoepfe: [{ label: 'Abbrechen' }, { label: 'Blockieren', rot: true }] });
            if (r.i !== 1) return;
        }
        const [ok] = await server('sperre', nr, an);
        if (!ok) return;
        S.inhalte.sperrliste = an ? [...liste(S.inhalte.sperrliste), nr] : liste(S.inhalte.sperrliste).filter((x) => x !== nr);
        neuZeichnen();
    },
    async sperrlisteHinzu() {
        const r = await alertBox({ titel: 'Nummer blockieren', eingabe: { max: 20, platzhalter: 'Nummer' }, knoepfe: [{ label: 'Abbrechen' }, { label: 'Blockieren', rot: true }] });
        if (r.i !== 1 || !r.wert) return;
        const nr = r.wert.replace(/[^\d+]/g, ''); if (nr.length < 3 || gesperrt(nr)) return;
        const [ok] = await server('sperre', nr, true);
        if (ok) { S.inhalte.sperrliste = [...liste(S.inhalte.sperrliste), nr]; neuZeichnen(); }
    },
});

const telefonTabOhneMailbox = aktionen.telefonTab;
aktionen.telefonTab = async (t) => {
    telefonTabOhneMailbox(t);
    if (t === 'mailbox') { await mailboxLaden(); if (aktuelleAnsicht === 'telefon') neuZeichnen(); }
};

// Einstellungen → Telefon: blockierte Kontakte
const telefonSeiteOhneSperre = SEITEN.telefonE;
SEITEN.telefonE = () => {
    const html = telefonSeiteOhneSperre();
    const l = liste(S.inhalte.sperrliste);
    return html.replace(/<\/div>$/, `<div class="gruppe-titel">Blockierte Kontakte</div>
        <div class="gruppe">${l.map((n) => `<div class="reihe"><div class="label">${esc(nameVon(n))}<small>${esc(nummerHuebsch(n))}</small></div><button class="link rot" data-act="nummerSperren" data-arg="${esc(n)}">Freigeben</button></div>`).join('')}
            <div class="reihe blau" data-act="sperrlisteHinzu">Neue Nummer blockieren …</div></div></div>`);
};

// Neue Sprachnachricht: Zähler erhöhen
const appMitteilungOhneMailbox = handler.appMitteilung;
handler.appMitteilung = (d) => {
    if (d.mitteilung && d.mitteilung.mailbox) { S.inhalte.mailboxNeu = (S.inhalte.mailboxNeu || 0) + 1; MAILBOX.geladen = false; }
    appMitteilungOhneMailbox(d);
    if (aktuelleAnsicht === 'home' || aktuelleAnsicht === 'telefon') neuZeichnen();
};
