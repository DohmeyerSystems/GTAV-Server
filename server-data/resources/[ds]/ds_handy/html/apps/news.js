// Weazel News: Artikel der Reporter (Job reporter im Dienst schreibt), Eilmeldungen als Mitteilung an alle mit der App. Ca. 0,3 MB je Abruf.
'use strict';

APPS.news = { name: 'Weazel News', klasse: 'g-news', icon: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M2 5l2.2 14h2.6L9 9.6l2.2 9.4h2.6L16 5h-2.5l-1.4 9.2L10.2 6H7.8l-1.9 8.2L4.5 5zm15.5 0v14H22v-2.2h-2.1V5z"/></svg>' };

const NEWS = { artikel: [], reporter: false, foto: null };

ANSICHTEN.news = (p) => {
    if (p.fehler) return { html: `<div class="kopf"><h1>Weazel News</h1></div><div class="leer"><b>Keine Verbindung</b>${esc(p.fehler)}</div>` };
    const l = NEWS.artikel;
    return {
        html: `<div class="kopf"><div class="zeile"><span></span><button class="link" data-act="newsNeu">Aktualisieren</button>${NEWS.reporter ? `<button class="link" data-act="newsSchreiben" style="width:1.5em">${I.stift}</button>` : '<span></span>'}</div><h1>Weazel News</h1></div>
            <div class="inhalt">${l.length ? l.map((a) => `<div class="artikel" data-act="newsLesen" data-arg="${a.id}">
                    ${a.eil ? '<span class="eil">EILMELDUNG</span>' : ''}<b>${esc(a.titel)}</b>
                    <p>${esc(String(a.text).slice(0, 140))}${String(a.text).length > 140 ? ' …' : ''}</p>
                    <small>${esc(a.autor_name)} · ${esc(zeitRelativ(a.zeit))}${a.medium ? ' · mit Foto' : ''}</small></div>`).join('')
                : '<div class="leer"><b>Keine Nachrichten</b>Hier erscheinen die Artikel von Weazel News.</div>'}</div>`,
    };
};

ANSICHTEN.newsArtikel = (p) => {
    const a = NEWS.artikel.find((x) => String(x.id) === String(p.id));
    if (!a) return { html: '<div class="leer">Artikel nicht gefunden.</div>' };
    return {
        html: `${kopfZurueck('News', a.eigen ? `<button class="link rot" data-act="newsLoeschen" data-arg="${a.id}">Löschen</button>` : '')}
            <div class="inhalt">
                ${a.eil ? '<span class="eil">EILMELDUNG</span>' : ''}
                <h2 class="mail-titel" style="font-size:1.45em">${esc(a.titel)}</h2>
                <div class="gruppe-fuss" style="margin:0.2em 0 0.8em">Von ${esc(a.autor_name)} · ${esc(new Date(Number(a.zeit) * 1000).toLocaleString('de-DE', { dateStyle: 'medium', timeStyle: 'short' }))}</div>
                ${medienHtml(a.medium, 'news')}
                <div class="mail-text" style="margin-top:0.8em">${esc(a.text)}</div>
            </div>`,
        nachher(el) { medienAuto(el); },
    };
};

ANSICHTEN.newsSchreiben = () => ({
    html: `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck">Abbrechen</button><span class="titel">Neuer Artikel</span><button class="link" data-act="newsSenden" style="font-weight:600">Senden</button></div></div>
        <div class="inhalt" style="padding-top:0.6em">
            <div class="gruppe"><div class="reihe"><input id="nw-titel" class="feld-voll" maxlength="100" placeholder="Schlagzeile"></div>
                <div class="reihe"><div class="label">Eilmeldung (Mitteilung an alle)</div><input id="nw-eil" type="checkbox"></div></div>
            <textarea id="nw-text" class="notiz-text" maxlength="6000" placeholder="Text des Artikels" style="min-height:12em"></textarea>
            <div class="gruppe" style="margin-top:0.8em"><div class="reihe blau" data-act="newsFoto">${NEWS.foto ? 'Foto angehängt (ändern)' : 'Foto anhängen'}</div></div>
            <div class="gruppe-fuss">Veröffentlicht unter deinem Namen. Bitte bei den Fakten bleiben – Weazel News haftet.</div>
        </div>`,
});

async function newsLaden() {
    const [ok, d] = await server('news');
    if (!ok) return d || 'Keine Verbindung.';
    NEWS.artikel = liste(d.artikel); NEWS.reporter = !!d.reporter;
    return null;
}

APP_OEFFNEN.news = async () => {
    const fehler = await newsLaden();
    oeffne('news', fehler ? { fehler } : {}, 'auf');
};

Object.assign(aktionen, {
    async newsNeu() { const f = await newsLaden(); if (f) return hinweis('Weazel News', f); neuZeichnen(); },
    newsLesen(id) { oeffne('newsArtikel', { id: Number(id) }); },
    newsSchreiben() { NEWS.foto = null; oeffne('newsSchreiben', {}); },
    async newsFoto() {
        const w = { titel: $('#nw-titel').value, text: $('#nw-text').value, eil: $('#nw-eil').checked };
        const id = await fotoWaehlen();
        if (id) NEWS.foto = id;
        neuZeichnen();
        $('#nw-titel').value = w.titel; $('#nw-text').value = w.text; $('#nw-eil').checked = w.eil;
    },
    async newsSenden() {
        const d = { titel: $('#nw-titel').value.trim(), text: $('#nw-text').value.trim(), eil: $('#nw-eil').checked, foto: NEWS.foto };
        if (d.titel.length < 5 || d.text.length < 20) return hinweis('Unvollständig', 'Schlagzeile (mind. 5) und Text (mind. 20 Zeichen) angeben.');
        if (d.eil) { const a = await alertBox({ titel: 'Als Eilmeldung senden?', text: 'Alle mit der News-App bekommen eine Mitteilung.', knoepfe: [{ label: 'Abbrechen' }, { label: 'Senden' }] }); if (a.i !== 1) return; }
        const [ok, msg] = await server('newsSchreiben', d);
        if (!ok) return hinweis('Nicht veröffentlicht', msg || 'Bitte später erneut versuchen.');
        NEWS.foto = null;
        await newsLaden();
        zurueck();
    },
    async newsLoeschen(id) {
        const a = await alertBox({ titel: 'Artikel löschen?', knoepfe: [{ label: 'Abbrechen' }, { label: 'Löschen', rot: true }] });
        if (a.i !== 1) return;
        await server('newsLoeschen', Number(id));
        await newsLaden();
        zurueck();
    },
});

// Eilmeldungen nur auf Handys mit installierter News-App
const appMitteilungOhneNews = handler.appMitteilung;
handler.appMitteilung = (d) => {
    const m = d.mitteilung || {};
    if (m.nurMitApp && !installiert(m.app)) return;
    appMitteilungOhneNews(d);
    if (m.app === 'news' && aktuelleAnsicht === 'news') newsLaden().then(() => aktuelleAnsicht === 'news' && neuZeichnen());
};
