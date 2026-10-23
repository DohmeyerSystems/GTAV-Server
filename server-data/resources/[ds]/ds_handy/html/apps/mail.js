// Mail: Postfach des iFruit-Kontos (vorname.nachname@eyefind.ls). Mails von Behörden, Arbeitgebern und Firmen kommen auch offline an.
'use strict';

APPS.mail = { name: 'Mail', klasse: 'g-mail', icon: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M3 5h18a1 1 0 0 1 1 1v12a1 1 0 0 1-1 1H3a1 1 0 0 1-1-1V6a1 1 0 0 1 1-1zm.8 1.8v.4l8.2 5.6 8.2-5.6v-.4zm0 2.6v8h16.4v-8L12 15z"/></svg>' };

const MAIL = { liste: [], ordner: 'eingang', adresse: '', ungelesen: 0 };
BADGE.mail = () => MAIL.ungelesen;
const mailZeit = (z) => zeitKurz(Number(z));
const mailVorschau = (t) => String(t || '').replace(/\s+/g, ' ').slice(0, 90);

ANSICHTEN.mail = (p) => {
    if (p.fehler) return { html: `<div class="kopf"><h1>Postfach</h1></div><div class="leer"><b>Keine Verbindung</b>${esc(p.fehler)}</div>` };
    const ein = MAIL.ordner === 'eingang';
    const l = MAIL.liste;
    return {
        klasse: 'mail-app',
        html: `<div class="kopf"><div class="zeile"><button class="link" data-act="mailOrdner" data-arg="${ein ? 'gesendet' : 'eingang'}">${ein ? 'Gesendet' : '<span class="chev"></span>Eingang'}</button><span></span>
                <button class="link" data-act="mailNeu" style="width:1.5em">${I.stift}</button></div><h1>${ein ? 'Eingang' : 'Gesendet'}</h1>
                <div class="mail-adresse">${esc(MAIL.adresse)}</div></div>
            <div class="inhalt">${l.length ? `<div class="gruppe">${l.map((m) => `<div class="reihe mail-zeile" data-act="mailZeigen" data-arg="${m.id}">
                    ${ein ? (Number(m.gelesen) ? '<span class="punkt-leer"></span>' : '<span class="punkt-blau"></span>') : ''}
                    <div class="label"><div style="display:flex;justify-content:space-between;gap:0.5em"><b>${esc(ein ? m.von_name : m.an_adresse)}</b><span class="zeit">${esc(mailZeit(m.zeit))}</span></div>
                        <div class="mail-betreff">${esc(m.betreff)}</div><small>${esc(mailVorschau(m.text))}</small></div></div>`).join('')}</div>`
                : `<div class="leer"><b>Keine E-Mails</b>${ein ? 'Hier landen Mails von Arbeitgebern, Behörden und Firmen.' : ''}</div>`}</div>`,
    };
};

ANSICHTEN.mailLesen = (p) => {
    const m = MAIL.liste.find((x) => String(x.id) === String(p.id));
    if (!m) return { html: '<div class="leer">Mail nicht gefunden.</div>' };
    const d = new Date(Number(m.zeit) * 1000);
    return {
        klasse: 'mail-app',
        html: `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck"><span class="chev"></span>${MAIL.ordner === 'eingang' ? 'Eingang' : 'Gesendet'}</button><span></span>
                <span style="display:flex;gap:1.2em"><button class="link rot" data-act="mailLoeschen" data-arg="${m.id}">Löschen</button>${m.von_adresse && MAIL.ordner === 'eingang' ? `<button class="link" data-act="mailAntworten" data-arg="${m.id}">Antworten</button>` : ''}</span></div></div>
            <div class="inhalt">
                <div class="mail-kopf"><div class="avatar">${initialen(m.von_name)}</div><div style="min-width:0"><b>${esc(m.von_name)}</b>
                    <small>${esc(m.von_adresse || '')}</small><small>An: ${esc(m.an_adresse || MAIL.adresse)}</small></div>
                    <span class="zeit">${esc(d.toLocaleString('de-DE', { day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit' }))}</span></div>
                <h2 class="mail-titel">${esc(m.betreff)}</h2>
                <div class="mail-text">${esc(m.text)}</div>
            </div>`,
    };
};

ANSICHTEN.mailNeu = (p) => ({
    klasse: 'mail-app',
    html: `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck">Abbrechen</button><span class="titel">Neue E-Mail</span><button class="link" data-act="mailSenden" style="font-weight:600">Senden</button></div></div>
        <div class="inhalt" style="padding-top:0.6em">
            <div class="gruppe">
                <div class="reihe"><span class="wert" style="width:3.6em">An:</span><input id="mail-an" class="feld-voll" maxlength="80" placeholder="name@eyefind.ls" value="${esc(p.an || '')}"></div>
                <div class="reihe"><span class="wert" style="width:3.6em">Von:</span><span class="label" style="color:var(--text2)">${esc(MAIL.adresse)}</span></div>
                <div class="reihe"><span class="wert" style="width:3.6em">Betreff:</span><input id="mail-betreff" class="feld-voll" maxlength="120" value="${esc(p.betreff || '')}"></div>
            </div>
            <textarea id="mail-text" class="notiz-text" maxlength="4000" placeholder="Nachricht">${esc(p.text || '')}</textarea>
        </div>`,
    nachher(el) { setTimeout(() => el.querySelector(p.an ? '#mail-text' : '#mail-an').focus(), 80); },
});

async function mailLaden(ordner) {
    const [ok, l, adresse] = await server('mails', ordner || MAIL.ordner);
    if (!ok) return l || 'Keine Verbindung.';
    MAIL.liste = liste(l); MAIL.adresse = adresse || MAIL.adresse; MAIL.ordner = ordner || MAIL.ordner;
    if (MAIL.ordner === 'eingang') MAIL.ungelesen = MAIL.liste.filter((m) => !Number(m.gelesen)).length;
    return null;
}

APP_OEFFNEN.mail = async () => {
    const fehler = await mailLaden('eingang');
    oeffne('mail', fehler ? { fehler } : {}, 'auf');
};

Object.assign(aktionen, {
    async mailOrdner(o) { const f = await mailLaden(o); if (f) return hinweis('Mail', f); neuZeichnen(); },
    mailZeigen(id) {
        const m = MAIL.liste.find((x) => String(x.id) === String(id));
        if (m && MAIL.ordner === 'eingang' && !Number(m.gelesen)) { m.gelesen = 1; MAIL.ungelesen = Math.max(0, MAIL.ungelesen - 1); server('mailAktion', m.id, 'gelesen'); }
        oeffne('mailLesen', { id: Number(id) });
    },
    mailNeu() { oeffne('mailNeu', {}); },
    mailAntworten(id) {
        const m = MAIL.liste.find((x) => String(x.id) === String(id)); if (!m) return;
        const zitat = `\n\n\nAm ${new Date(Number(m.zeit) * 1000).toLocaleString('de-DE', { dateStyle: 'short', timeStyle: 'short' })} schrieb ${m.von_name}:\n> ${String(m.text).split('\n').join('\n> ')}`;
        oeffne('mailNeu', { an: m.von_adresse, betreff: /^re:/i.test(m.betreff) ? m.betreff : `Re: ${m.betreff}`, text: zitat });
    },
    async mailLoeschen(id) {
        const r = await alertBox({ titel: 'E-Mail löschen?', knoepfe: [{ label: 'Abbrechen' }, { label: 'Löschen', rot: true }] }); if (r.i !== 1) return;
        await server('mailAktion', Number(id), 'loeschen');
        MAIL.liste = MAIL.liste.filter((x) => String(x.id) !== String(id));
        zurueck();
    },
    async mailSenden() {
        const an = $('#mail-an').value.trim(); const betreff = $('#mail-betreff').value.trim(); const text = $('#mail-text').value;
        if (!/^[^@\s]+@[^@\s]+\.[a-z]{2,}$/i.test(an)) return hinweis('Ungültige Adresse', 'Bitte eine gültige E-Mail-Adresse eingeben, z. B. max.muster@eyefind.ls.');
        if (!betreff) { const r = await alertBox({ titel: 'Kein Betreff', text: 'Möchtest du die E-Mail ohne Betreff senden?', knoepfe: [{ label: 'Abbrechen' }, { label: 'Senden' }] }); if (r.i !== 1) return; }
        const [ok, msg] = await server('mailSenden', an, betreff, text);
        if (!ok) return hinweis('Nicht gesendet', msg || 'Bitte später erneut versuchen.');
        zurueck();
        if (MAIL.ordner === 'gesendet') { await mailLaden('gesendet'); neuZeichnen(); }
    },
});

// Ungelesene Mails beim Entsperren abrufen (für das Abzeichen) und bei neuer Mail hochzählen
const entsperrtOhneMail = entsperrt;
entsperrt = function (inhalte) { // eslint-disable-line no-func-assign
    entsperrtOhneMail(inhalte);
    if (installiert('mail')) server('mailUngelesen').then(([n]) => { MAIL.ungelesen = Number(n) || 0; if (aktuelleAnsicht === 'home') neuZeichnen(); });
};
const appMitteilungOhneMail = handler.appMitteilung;
handler.appMitteilung = (d) => {
    if (d.mitteilung && d.mitteilung.app === 'mail') { MAIL.ungelesen++; if (aktuelleAnsicht === 'mail' && MAIL.ordner === 'eingang') mailLaden('eingang').then(() => aktuelleAnsicht === 'mail' && neuZeichnen()); }
    appMitteilungOhneMail(d);
    if (aktuelleAnsicht === 'home') neuZeichnen();
};
