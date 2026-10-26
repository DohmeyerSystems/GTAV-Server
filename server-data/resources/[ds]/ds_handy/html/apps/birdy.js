// Birdy: Kurzbeiträge (280 Zeichen) mit Foto, Antworten und Likes; Profil mit @Name. Ca. 0,5 MB je Aktualisierung.
'use strict';

APPS.birdy = { name: 'Birdy', klasse: 'g-birdy', icon: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M22 5.9a8 8 0 0 1-2.3.6 4 4 0 0 0 1.8-2.2 8 8 0 0 1-2.6 1A4 4 0 0 0 12 9a11.4 11.4 0 0 1-8.3-4.2 4 4 0 0 0 1.2 5.4 4 4 0 0 1-1.8-.5 4 4 0 0 0 3.2 4 4 4 0 0 1-1.8.1 4 4 0 0 0 3.8 2.8A8 8 0 0 1 2 18.2 11.4 11.4 0 0 0 8.3 20c7.5 0 11.7-6.3 11.7-11.7v-.5A8.3 8.3 0 0 0 22 5.9z"/></svg>' };

const BIRDY = { profil: null, feed: [], post: [], profilListe: [], ansicht: 'feed', wert: null, foto: null };
const birdyListe = (ansicht) => (ansicht === 'post' ? 'post' : ansicht === 'profil' ? 'profilListe' : 'feed');

const birdyText = (t) => esc(t).replace(/@([a-z0-9_]{3,15})/gi, '<span class="b-handle" data-act="birdyProfilZeigen" data-arg="$1">@$1</span>');

function postHtml(p, gross) {
    return `<div class="b-post ${gross ? 'gross' : ''}" ${gross ? '' : `data-act="birdyThread" data-arg="${p.id}"`}>
        <div class="avatar b-av">${initialen(p.name)}</div>
        <div class="b-inhalt">
            <div class="b-kopf"><b data-act="birdyProfilZeigen" data-arg="${esc(p.handle)}">${esc(p.name)}</b><span>@${esc(p.handle)} · ${esc(zeitRelativ(p.zeit))}</span></div>
            <div class="b-text">${birdyText(p.text)}</div>
            ${medienHtml(p.medium, 'birdy')}
            <div class="b-aktionen">
                <span data-act="birdyThread" data-arg="${p.antwort || p.id}"><span class="ico-inline">${I.nachricht}</span> ${Number(p.antworten) || ''}</span>
                <span class="${p.geliked ? 'geliked' : ''}" data-act="birdyLike" data-arg="${p.id}"><span class="ico-inline">${p.geliked ? I.herz : I.herzLeer}</span> ${Number(p.likes) || ''}</span>
                ${p.eigen ? `<span data-act="birdyLoeschen" data-arg="${p.id}">Löschen</span>` : ''}
            </div>
        </div></div>`;
}

ANSICHTEN.birdy = (p) => {
    if (p.fehler) return { html: `<div class="kopf"><h1>Birdy</h1></div><div class="leer"><b>Keine Verbindung</b>${esc(p.fehler)}</div>` };
    if (!BIRDY.profil) return ANSICHTEN.birdyProfil({ neu: true });
    const posts = BIRDY.feed;
    return {
        html: `<div class="kopf"><div class="zeile"><button class="link" data-act="birdyProfilZeigen" data-arg="${esc(BIRDY.profil.handle)}">@${esc(BIRDY.profil.handle)}</button><button class="link" data-act="birdyNeu" data-arg="0">Aktualisieren</button>
                <button class="link" data-act="birdySchreiben" style="width:1.5em">${I.stift}</button></div><h1>Birdy</h1></div>
            <div class="inhalt b-liste">${posts.length ? posts.map((x) => postHtml(x)).join('') : '<div class="leer"><b>Noch still hier</b>Schreib den ersten Beitrag.</div>'}</div>`,
        nachher(el) { medienAuto(el); },
    };
};

ANSICHTEN.birdyThread = () => {
    const [haupt, ...antworten] = BIRDY.post;
    return {
        html: `${kopfZurueck('Birdy')}
            <div class="inhalt b-liste">${haupt ? postHtml(haupt, true) : '<div class="leer">Beitrag gelöscht.</div>'}
                ${antworten.map((x) => postHtml(x)).join('')}
                ${haupt ? `<div class="b-antworten"><input id="b-antwort" maxlength="280" placeholder="Antworten an @${esc(haupt.handle)}"><button class="senden" data-act="birdyAntworten" data-arg="${haupt.id}">${I.senden}</button></div>` : ''}</div>`,
        nachher(el) { medienAuto(el); },
    };
};

ANSICHTEN.birdyProfilAnsicht = (p) => {
    const eigen = BIRDY.profil && BIRDY.profil.handle === p.handle;
    const erster = BIRDY.profilListe[0];
    return {
        html: `${kopfZurueck('Birdy', eigen ? '<button class="link" data-act="birdyProfilBearbeiten">Bearbeiten</button>' : '')}
            <div class="inhalt b-liste">
                <div class="b-profil"><div class="avatar" style="width:3.6em;height:3.6em">${initialen(eigen ? BIRDY.profil.name : (erster && erster.name) || p.handle)}</div>
                    <b>${esc(eigen ? BIRDY.profil.name : (erster && erster.name) || '')}</b><span>@${esc(p.handle)}</span>${eigen && BIRDY.profil.bio ? `<small>${esc(BIRDY.profil.bio)}</small>` : ''}</div>
                ${BIRDY.profilListe.length ? BIRDY.profilListe.map((x) => postHtml(x)).join('') : '<div class="leer" style="padding:2em">Noch keine Beiträge.</div>'}
            </div>`,
        nachher(el) { medienAuto(el); },
    };
};

ANSICHTEN.birdyProfil = (p) => {
    const pr = BIRDY.profil || {};
    return {
        html: `<div class="kopf"><div class="zeile">${p.neu ? '<span></span>' : '<button class="link" data-act="zurueck">Abbrechen</button>'}<span class="titel">${p.neu ? 'Willkommen bei Birdy' : 'Profil'}</span><button class="link" data-act="birdyProfilSpeichern" style="font-weight:600">Fertig</button></div></div>
            <div class="inhalt" style="padding-top:0.6em">
                ${p.neu ? '<div class="gruppe-fuss" style="margin:0 0 0.8em">Lege dein Profil an. Dein @Name ist für alle sichtbar und einzigartig.</div>' : ''}
                <div class="gruppe">
                    <div class="reihe"><span class="wert" style="width:4.5em">@Name</span><input id="bp-handle" class="feld-voll" maxlength="15" placeholder="z. B. lsfan_93" value="${esc(pr.handle || '')}"></div>
                    <div class="reihe"><span class="wert" style="width:4.5em">Name</span><input id="bp-name" class="feld-voll" maxlength="40" placeholder="Anzeigename" value="${esc(pr.name || '')}"></div>
                    <div class="reihe"><span class="wert" style="width:4.5em">Bio</span><input id="bp-bio" class="feld-voll" maxlength="160" placeholder="Optional" value="${esc(pr.bio || '')}"></div>
                </div>
            </div>`,
    };
};

ANSICHTEN.birdySchreiben = () => ({
    html: `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck">Abbrechen</button><span></span><button class="knopf" style="width:auto;margin:0;padding:0.4em 1em;border-radius:2em" data-act="birdyPosten">Posten</button></div></div>
        <div class="inhalt" style="padding-top:0.6em">
            <textarea id="b-text" class="notiz-text" maxlength="280" placeholder="Was ist los in Los Santos?" style="min-height:8em"></textarea>
            <div class="b-zaehler"><span id="b-rest">280</span></div>
            <div class="gruppe" style="margin-top:0.6em"><div class="reihe blau" data-act="birdyFoto">${BIRDY.foto ? 'Foto angehängt (ändern)' : 'Foto anhängen'}</div></div>
        </div>`,
    nachher(el) {
        const t = el.querySelector('#b-text');
        const z = () => { el.querySelector('#b-rest').textContent = 280 - t.value.length; };
        t.addEventListener('input', z); z();
        setTimeout(() => t.focus(), 80);
    },
});

async function birdyLaden(ansicht, wert) {
    const [ok, d] = await server('birdy', ansicht || 'feed', wert ?? null);
    if (!ok) return d || 'Keine Verbindung.';
    BIRDY.profil = d.profil || null;
    BIRDY[birdyListe(ansicht)] = liste(d.posts);
    BIRDY.ansicht = ansicht || 'feed'; BIRDY.wert = wert;
    return null;
}

APP_OEFFNEN.birdy = async () => {
    const fehler = await birdyLaden('feed');
    oeffne('birdy', fehler ? { fehler } : {}, 'auf');
};

// Nach einer Änderung die aktuelle Ansicht neu laden
async function birdyAuffrischen() {
    const f = await birdyLaden(BIRDY.ansicht, BIRDY.wert);
    if (f) return hinweis('Birdy', f);
    if (BIRDY.ansicht !== 'feed') { const [a, w] = [BIRDY.ansicht, BIRDY.wert]; await birdyLaden('feed'); BIRDY.ansicht = a; BIRDY.wert = w; }
    neuZeichnen();
}

Object.assign(aktionen, {
    async birdyNeu() { const f = await birdyLaden('feed'); if (f) return hinweis('Birdy', f); neuZeichnen(); },
    async birdyThread(id) {
        const f = await birdyLaden('post', Number(id)); if (f) return hinweis('Birdy', f);
        if (aktuelleAnsicht === 'birdyThread') neuZeichnen(); else oeffne('birdyThread', {});
    },
    async birdyProfilZeigen(handle) {
        const f = await birdyLaden('profil', handle); if (f) return hinweis('Birdy', f);
        oeffne('birdyProfilAnsicht', { handle });
    },
    birdyProfilBearbeiten() { oeffne('birdyProfil', {}); },
    async birdyProfilSpeichern() {
        const [ok, msg] = await server('birdyProfil', $('#bp-handle').value.trim(), $('#bp-name').value.trim(), $('#bp-bio').value.trim());
        if (!ok) return hinweis('Profil', msg || 'Nicht gespeichert.');
        await birdyLaden('feed');
        S.stapel = S.stapel.filter((x) => !x.name.startsWith('birdy') || x.name === 'birdy');
        rendern('zurueck');
    },
    birdySchreiben() { BIRDY.foto = null; oeffne('birdySchreiben', {}); },
    async birdyFoto() {
        const text = $('#b-text').value;
        const id = await fotoWaehlen();
        if (id) BIRDY.foto = id;
        neuZeichnen();
        $('#b-text').value = text; $('#b-text').dispatchEvent(new Event('input'));
    },
    async birdyPosten() {
        const text = $('#b-text').value.trim();
        if (!text) return;
        const [ok, msg] = await server('birdyPost', text, BIRDY.foto, null);
        if (!ok) return hinweis('Nicht gepostet', msg || 'Bitte später erneut versuchen.');
        BIRDY.foto = null;
        zurueck();
        await birdyAuffrischen();
    },
    async birdyAntworten(id) {
        const text = $('#b-antwort').value.trim();
        if (!text) return;
        const [ok, msg] = await server('birdyPost', text, null, Number(id));
        if (!ok) return hinweis('Nicht gepostet', msg || 'Bitte später erneut versuchen.');
        await birdyAuffrischen();
    },
    async birdyLike(id) {
        const [ok, an] = await server('birdyLike', Number(id));
        if (!ok) return;
        [BIRDY.feed, BIRDY.post, BIRDY.profilListe].forEach((l) => l.filter((x) => String(x.id) === String(id))
            .forEach((p) => { p.geliked = an; p.likes = Math.max(0, Number(p.likes || 0) + (an ? 1 : -1)); }));
        neuZeichnen();
    },
    async birdyLoeschen(id) {
        const a = await alertBox({ titel: 'Beitrag löschen?', knoepfe: [{ label: 'Abbrechen' }, { label: 'Löschen', rot: true }] });
        if (a.i !== 1) return;
        await server('birdyLoeschen', Number(id));
        await birdyAuffrischen();
    },
});
