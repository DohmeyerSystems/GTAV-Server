// Marktplatz: Kleinanzeigen (7 Tage, max. 5 je Konto) mit Foto. Kontakt per Anruf oder Nachricht. Ca. 0,3 MB je Abruf.
'use strict';

APPS.markt = { name: 'Marktplatz', klasse: 'g-markt', icon: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M3 3h8.6l9.4 9.4-8.6 8.6L3 11.6zm4 2.5a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3z"/></svg>' };

const MARKT = { liste: [], kategorie: '', foto: null };
const marktKat = () => liste(S.cfg.markt);
const katLabel = (k) => (marktKat().find((x) => x.key === k) || {}).label || k;

ANSICHTEN.markt = (p) => {
    if (p.fehler) return { html: `<div class="kopf"><h1>Marktplatz</h1></div><div class="leer"><b>Keine Verbindung</b>${esc(p.fehler)}</div>` };
    const l = MARKT.liste;
    return {
        html: `<div class="kopf"><div class="zeile"><span></span><button class="link" data-act="marktNeu" style="width:1.5em">${I.plus}</button></div><h1>Marktplatz</h1></div>
            <div class="inhalt">
                <div class="chips"><button class="${MARKT.kategorie ? '' : 'an'}" data-act="marktKategorie" data-arg="">Alle</button>${marktKat().map((k) => `<button class="${MARKT.kategorie === k.key ? 'an' : ''}" data-act="marktKategorie" data-arg="${k.key}">${esc(k.label)}</button>`).join('')}</div>
                ${l.length ? `<div class="gruppe">${l.map((a) => `<div class="reihe anzeige" data-act="marktZeigen" data-arg="${a.id}">
                    <div class="label"><b>${esc(a.titel)}</b><small>${esc(katLabel(a.kategorie))} · ${esc(zeitRelativ(a.zeit))}${a.medium ? ' · mit Foto' : ''}${a.eigen ? ' · deine Anzeige' : ''}</small></div>
                    <span class="betrag">${a.preis > 0 ? geld(a.preis) : 'VB'}</span></div>`).join('')}</div>`
                : '<div class="leer"><b>Keine Anzeigen</b>Gib die erste Anzeige auf – über das Plus oben rechts.</div>'}
            </div>`,
    };
};

ANSICHTEN.marktAnzeige = (p) => {
    const a = MARKT.liste.find((x) => String(x.id) === String(p.id));
    if (!a) return { html: '<div class="leer">Anzeige nicht gefunden.</div>' };
    return {
        html: `${kopfZurueck('Marktplatz', a.eigen ? `<button class="link rot" data-act="marktLoeschen" data-arg="${a.id}">Löschen</button>` : '')}
            <div class="inhalt">
                ${medienHtml(a.medium, 'markt')}
                <h2 class="mail-titel" style="margin-top:0.4em">${esc(a.titel)}</h2>
                <div class="anzeige-preis">${a.preis > 0 ? geld(a.preis) : 'Preis auf Anfrage'}</div>
                <div class="gruppe-fuss" style="margin:0.2em 0 0.8em">${esc(katLabel(a.kategorie))} · seit ${esc(zeitRelativ(a.zeit))}</div>
                <div class="mail-text" style="margin-bottom:1em">${esc(a.text)}</div>
                <div class="gruppe"><div class="reihe" style="cursor:default"><div class="avatar" style="width:2.2em;height:2.2em;font-size:0.8em">${initialen(a.name)}</div><div class="label"><b>${esc(a.name)}</b><small>${esc(nummerHuebsch(a.nummer))}</small></div></div></div>
                ${a.eigen ? '' : `<div style="display:flex;gap:0.6em"><button class="knopf gruen" data-act="anrufen" data-arg="${esc(a.nummer)}">Anrufen</button><button class="knopf" data-act="chat" data-arg="${esc(a.nummer)}">Nachricht</button></div>`}
            </div>`,
        nachher(el) { medienAuto(el); },
    };
};

ANSICHTEN.marktNeu = () => ({
    html: `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck">Abbrechen</button><span class="titel">Neue Anzeige</span><button class="link" data-act="marktSenden" style="font-weight:600">Senden</button></div></div>
        <div class="inhalt" style="padding-top:0.6em">
            <div class="gruppe">
                <div class="reihe"><select id="mk-kat" class="feld-voll">${marktKat().map((k) => `<option value="${k.key}" ${MARKT.kategorie === k.key ? 'selected' : ''}>${esc(k.label)}</option>`).join('')}</select></div>
                <div class="reihe"><input id="mk-titel" class="feld-voll" maxlength="60" placeholder="Titel, z. B. Karin Sultan RS, 2. Hand"></div>
                <div class="reihe"><div class="label">Preis ($)</div><input id="mk-preis" type="number" min="0" step="1" class="feld-rechts" placeholder="0 = VB"></div>
            </div>
            <textarea id="mk-text" class="notiz-text" maxlength="1000" placeholder="Beschreibung: Zustand, Ausstattung, Treffpunkt …" style="min-height:8em"></textarea>
            <div class="gruppe" style="margin-top:0.8em"><div class="reihe blau" data-act="marktFoto">${MARKT.foto ? 'Foto angehängt (ändern)' : 'Foto anhängen'}</div></div>
            <div class="gruppe-fuss">Deine Handynummer und dein Name stehen in der Anzeige. Laufzeit 7 Tage.</div>
        </div>`,
});

async function marktLaden() {
    const [ok, l] = await server('markt', MARKT.kategorie || null);
    if (!ok) return l || 'Keine Verbindung.';
    MARKT.liste = liste(l);
    return null;
}

APP_OEFFNEN.markt = async () => {
    const fehler = await marktLaden();
    oeffne('markt', fehler ? { fehler } : {}, 'auf');
};

Object.assign(aktionen, {
    async marktKategorie(k) { MARKT.kategorie = k || ''; const f = await marktLaden(); if (f) return hinweis('Marktplatz', f); neuZeichnen(); },
    marktZeigen(id) { oeffne('marktAnzeige', { id: Number(id) }); },
    marktNeu() { MARKT.foto = null; oeffne('marktNeu', {}); },
    async marktFoto() {
        const werte = { kat: $('#mk-kat').value, titel: $('#mk-titel').value, preis: $('#mk-preis').value, text: $('#mk-text').value };
        const id = await fotoWaehlen();
        if (id) MARKT.foto = id;
        neuZeichnen();
        $('#mk-kat').value = werte.kat; $('#mk-titel').value = werte.titel; $('#mk-preis').value = werte.preis; $('#mk-text').value = werte.text;
    },
    async marktSenden() {
        const d = { kategorie: $('#mk-kat').value, titel: $('#mk-titel').value.trim(), preis: Number($('#mk-preis').value) || 0, text: $('#mk-text').value.trim(), foto: MARKT.foto };
        if (d.titel.length < 3 || d.text.length < 3) return hinweis('Unvollständig', 'Bitte Titel und Beschreibung angeben.');
        const [ok, msg] = await server('marktAnzeige', d);
        if (!ok) return hinweis('Nicht veröffentlicht', msg || 'Bitte später erneut versuchen.');
        MARKT.foto = null;
        await marktLaden();
        zurueck();
    },
    async marktLoeschen(id) {
        const a = await alertBox({ titel: 'Anzeige löschen?', knoepfe: [{ label: 'Abbrechen' }, { label: 'Löschen', rot: true }] });
        if (a.i !== 1) return;
        await server('marktLoeschen', Number(id));
        MARKT.liste = MARKT.liste.filter((x) => String(x.id) !== String(id));
        zurueck();
    },
});
