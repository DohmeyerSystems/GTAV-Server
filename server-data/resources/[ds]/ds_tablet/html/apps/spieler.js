// Spieler-Apps des Tablets: Profil, Rechnungen, Support, Server, Karte, Einstellungen, Karriere, HUD – und die Widgets.
'use strict';

const sv = (d) => SVG(d);
Object.assign(APPS, {
    profil: { name: 'Profil', klasse: 't-profil', icon: sv('<circle cx="12" cy="8" r="4.2"/><path d="M3.5 20.5c.8-4 4.3-6.5 8.5-6.5s7.7 2.5 8.5 6.5z"/>') },
    rechnungen: { name: 'Rechnungen', klasse: 't-rechnungen', icon: sv('<path d="M6 2h12v20l-3-2-3 2-3-2-3 2zm3 5v2h6V7zm0 4v2h6v-2zm0 4v2h4v-2z"/>'), badge: () => liste(S.d && S.d.bills).length },
    support: { name: 'Support', klasse: 't-support', icon: sv('<path d="M12 2a9 9 0 0 0-9 9v5a3 3 0 0 0 3 3h2v-7H5v-1a7 7 0 0 1 14 0v1h-3v7h3v1a1 1 0 0 1-1 1h-5v2h5a3 3 0 0 0 3-3v-9a9 9 0 0 0-9-9z"/>'),
        badge: () => liste(S.d && S.d.reports).filter((r) => r.letzter === 'team' && r.status !== 'erledigt').length },
    server: { name: 'Server', klasse: 't-server', icon: sv('<path d="M4 4h16v6H4zm0 10h16v6H4zm3-8v2h2V6zm0 10v2h2v-2z"/>') },
    karte: { name: 'Karte', klasse: 't-karte', icon: sv('<path d="M12 2a7 7 0 0 0-7 7c0 5 7 13 7 13s7-8 7-13a7 7 0 0 0-7-7zm0 9.5A2.5 2.5 0 1 1 12 6.5a2.5 2.5 0 0 1 0 5z"/>') },
    einstellungen: { name: 'Einstellungen', klasse: 't-einstellungen', icon: sv('<path d="M19.4 13a7.5 7.5 0 0 0 0-2l2.1-1.6-2-3.5-2.5 1a7.6 7.6 0 0 0-1.7-1L15 3h-4l-.4 2.7c-.6.3-1.2.6-1.7 1l-2.5-1-2 3.5L6.6 11a7.5 7.5 0 0 0 0 2l-2.1 1.6 2 3.5 2.5-1c.5.4 1.1.7 1.7 1L11 21h4l.4-2.7c.6-.3 1.2-.6 1.7-1l2.5 1 2-3.5zM13 15.5a3.5 3.5 0 1 1 0-7 3.5 3.5 0 0 1 0 7z" transform="translate(-1 0)"/>') },
    karriere: { name: 'Karriere', klasse: 't-karriere', icon: sv('<path d="M9 3h6a2 2 0 0 1 2 2v1h3a1 1 0 0 1 1 1v12a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1h3V5a2 2 0 0 1 2-2zm0 3h6V5H9z"/>'), extern: 'karriere' },
    hud: { name: 'HUD', klasse: 't-hud', icon: sv('<path d="M4 5h16v3H4zm0 5.5h10v3H4zM4 16h7v3H4zm13-5.5h3v8.5h-3z"/>'), extern: 'hud' },
});

const verdeckt = (t) => (S.e.streamer ? '••••••' : esc(t));
const initialen = (n) => esc(String(n || '?').split(/\s+/).map((w) => w[0]).join('').slice(0, 2).toUpperCase());

// ------------------------------------------------------------------ Profil
APPS.profil.ansicht = () => {
    const c = S.d.character; const lic = c.licences || {};
    const r = (l, w) => `<div class="reihe"><div class="label">${esc(l)}</div><span class="wert">${w}</span></div>`;
    return { html: `<div class="inhalt" style="max-width:52em;margin:0 auto">
        <div class="profilkopf"><div class="avatar">${initialen(c.name)}</div><div><h1 style="font-size:2em">${esc(c.name)}</h1><div style="color:var(--text2)">${esc(c.job.label || '')}${c.job.grade ? ` · ${esc(c.job.grade)}` : ''} · ${c.job.onduty ? '<span class="chip gruen">im Dienst</span>' : '<span class="chip">außer Dienst</span>'}</div></div></div>
        <div class="gruppe-titel">Person</div><div class="gruppe">${r('Geburtsdatum', esc(c.birthdate || '–'))}${r('Geschlecht', esc(c.gender))}${r('Nationalität', esc(c.nationality || '–'))}${r('Bürger-ID', verdeckt(c.citizenid))}${r('Telefon', verdeckt(c.phone || '–'))}</div>
        <div class="gruppe-titel">Arbeit</div><div class="gruppe">${r('Job', esc(c.job.label || '–'))}${r('Rang', esc(c.job.grade || '–'))}${c.gang ? r('Gruppierung', `${esc(c.gang.label)} · ${esc(c.gang.grade || '')}`) : ''}</div>
        <div class="gruppe-titel">Geld</div><div class="gruppe">${r('Bargeld', S.e.streamer ? '••••' : geld(c.cash))}${r('Bankkonto', S.e.streamer ? '••••' : geld(c.bank))}</div>
        <div class="gruppe-titel">Lizenzen</div><div class="gruppe">${r('Führerschein', lic.driver ? '<span class="chip gruen">vorhanden</span>' : '<span class="chip">keiner</span>')}${r('Waffenschein', lic.weapon ? '<span class="chip gruen">vorhanden</span>' : '<span class="chip">keiner</span>')}</div>
        <div class="gruppe-fuss">Streamer-Modus im Kontrollzentrum verdeckt Bürger-ID, Nummer und Geld.</div></div>` };
};

// ------------------------------------------------------------------ Rechnungen
APPS.rechnungen.ansicht = () => {
    const l = S.d.bills;
    const summe = l.reduce((s, b) => s + Number(b.betrag || 0), 0);
    return { html: `<div class="inhalt" style="max-width:56em;margin:0 auto"><div class="kopf"><h1>Rechnungen</h1><div class="rechts"><button class="link" data-act="aktualisieren">Aktualisieren</button></div></div>
        <div class="kacheln"><div class="kachel"><small>Offen</small><b>${l.length}</b></div><div class="kachel"><small>Summe</small><b>${geld(summe)}</b></div></div>
        <div class="gruppe-titel">Offene Rechnungen und Bußgelder</div>
        ${l.length ? `<div class="gruppe">${l.map((b) => `<div class="reihe"><div class="label"><b>${esc(b.job)}${b.typ === 'bussgeld' ? ' · <span class="chip rot">Bußgeld</span>' : ''}</b><small>${esc(b.grund)} · ${esc(b.aussteller || '')}</small></div>
            <button class="knopf" data-act="rechnungZahlen" data-arg="${b.id}">${geld(b.betrag)} bezahlen</button></div>`).join('')}</div>` : '<div class="leer"><b>Alles bezahlt</b>Keine offenen Rechnungen.</div>'}
        <div class="gruppe-fuss">Bezahlt wird vom Bankkonto.</div></div>` };
};

// ------------------------------------------------------------------ Support
APPS.support.ansicht = (p) => {
    const l = S.d.reports;
    const neu = !p.id;
    return { html: `<div class="seitenleiste"><h1>Support</h1>
            <button class="nav ${neu ? 'an' : ''}" data-act="supportNeu"><span class="ico-k" style="background:var(--blau)">${sv('<path d="M11 5h2v6h6v2h-6v6h-2v-6H5v-2h6z"/>')}</span>Neue Anfrage</button>
            <div class="gruppe-titel" style="margin-left:0.6em">Meine Anfragen</div>
            ${l.map((r) => `<button class="nav ${p.id === r.id ? 'an' : ''}" data-act="supportOeffnen" data-arg="${r.id}"><span class="ico-k" style="background:${r.status === 'erledigt' ? '#8e8e93' : r.letzter === 'team' ? 'var(--gruen)' : 'var(--orange)'}">${sv('<path d="M12 3C6.5 3 2 6.7 2 11.2c0 2.6 1.5 4.9 3.8 6.4-.2 1.3-.8 2.5-1.8 3.4 2 0 3.8-.7 5.2-1.8.9.2 1.8.3 2.8.3 5.5 0 10-3.7 10-8.3S17.5 3 12 3z"/>')}</span>
                <span style="flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap">#${r.id} · ${esc(r.kategorie)}</span><span class="zahl">${esc(r.status)}</span></button>`).join('') || '<div style="color:var(--text2);padding:0.6em">Noch keine Anfragen.</div>'}</div>
        <div class="inhalt">${neu ? `<div class="kopf"><h1>Neue Anfrage</h1></div>
            <div class="gruppe-titel">Kategorie</div><div class="gruppe"><div class="reihe"><select class="feld" id="sp-kat">${S.d.reportCategories.map((c) => `<option>${esc(c)}</option>`).join('')}</select></div></div>
            <div class="gruppe-titel">Dein Anliegen</div><div class="gruppe"><div class="reihe"><textarea class="feld" id="sp-text" maxlength="500" placeholder="Beschreibe kurz, worum es geht …"></textarea></div></div>
            <div style="margin-top:1em"><button class="knopf" data-act="supportSenden">Anfrage senden</button></div>
            <div class="gruppe-fuss">Das Team antwortet hier im Tablet. Du bekommst eine Mitteilung.</div>`
            : p.thread ? `<div class="kopf"><h1>#${p.thread.id} · ${esc(p.thread.kategorie)}</h1><span class="chip ${p.thread.status === 'erledigt' ? '' : 'blau'}">${esc(p.thread.status)}</span></div>
                <div style="color:var(--text2)">${p.thread.bearbeiter ? `Bearbeiter: ${esc(p.thread.bearbeiter)}` : 'Noch nicht übernommen'}</div>
                <div class="verlauf"><div class="blase ich"><small>Deine Anfrage</small>${esc(p.thread.text)}</div>
                ${liste(p.thread.messages).map((m) => `<div class="blase ${m.autor_typ === 'team' ? '' : 'ich'}"><small>${m.autor_typ === 'team' ? 'Team · ' : ''}${esc(m.autor)} · ${esc(m.datum)}</small>${esc(m.text)}</div>`).join('')}</div>
                ${p.thread.status !== 'erledigt' ? `<div class="gruppe"><div class="reihe"><textarea class="feld" id="sp-antwort" maxlength="500" placeholder="Antwort …" style="min-height:4em"></textarea><button class="knopf" data-act="supportAntworten" data-arg="${p.thread.id}">Senden</button></div></div>` : ''}`
            : '<div class="leer">Lädt …</div>'}</div>` };
};

// ------------------------------------------------------------------ Server
APPS.server.ansicht = () => {
    const s = S.d.server;
    const r = (l, w) => `<div class="reihe"><div class="label">${esc(l)}</div><span class="wert">${esc(w)}</span></div>`;
    return { html: `<div class="inhalt" style="max-width:60em;margin:0 auto"><div class="kopf"><h1>${esc(s.name)}</h1><div class="rechts"><button class="link" data-act="aktualisieren">Aktualisieren</button></div></div>
        <div class="kacheln"><div class="kachel"><small>Spieler online</small><b>${s.online} / ${s.maxPlayers}</b></div><div class="kachel"><small>Polizei im Dienst</small><b>${s.police}</b></div><div class="kachel"><small>Rettungsdienst</small><b>${s.ems}</b></div><div class="kachel"><small>Deine ID</small><b>${s.serverId}</b></div></div>
        <div class="gruppe-titel">Links</div><div class="gruppe">${s.website ? r('Website', s.website) : ''}${s.discord ? r('Discord', s.discord) : ''}${s.rules ? r('Regelwerk', s.rules) : ''}</div>
        <div class="gruppe-titel">Tastenbelegung</div><div class="gruppe">${S.d.keybinds.map((k) => `<div class="reihe"><span class="chip" style="min-width:4.5em;text-align:center;font-family:'JetBrains Mono'">${esc(k.key)}</span><div class="label">${esc(k.label)}</div></div>`).join('')}</div></div>` };
};

// ------------------------------------------------------------------ Karte (ds_karte als iframe)
let karteFrame = null;
APPS.karte.ansicht = () => ({ hell: false, html: '<div id="karte-rahmen" style="flex:1"></div>',
    nachher(el) {
        if (!karteFrame) { karteFrame = document.createElement('iframe'); karteFrame.src = 'https://cfx-nui-ds_karte/html/karte.html?dunkel=1'; karteFrame.className = 'karte-frame'; }
        el.querySelector('#karte-rahmen').appendChild(karteFrame);
        post('karte', { an: true });
    } });
APPS.karte.schliessen = () => post('karte', { an: false });
KARTE_NACHRICHT = (m) => {
    if (m.intern) {
        if (karteFrame && karteFrame.contentWindow) {
            karteFrame.contentWindow.postMessage({ typ: 'position', x: m.x, y: m.y, h: m.h }, '*');
            karteFrame.contentWindow.postMessage({ typ: 'wegpunkt', x: m.wx, y: m.wy }, '*');
        }
        return;
    }
    if (m.typ === 'wegpunkt') post('karteWegpunkt', { x: m.x, y: m.y, text: m.text });
    else if (m.typ === 'plzWegpunkt') post('karteWegpunkt', { plz: m.plz });
};

// ------------------------------------------------------------------ Einstellungen
APPS.einstellungen.ansicht = (p) => {
    const seite = p.seite || 'anzeige';
    const nav = (id, label, farbe, icon) => `<button class="nav ${seite === id ? 'an' : ''}" data-act="einstSeite" data-arg="${id}"><span class="ico-k" style="background:${farbe}">${sv(icon)}</span>${esc(label)}</button>`;
    const c = S.d.character;
    let inhalt = '';
    if (seite === 'anzeige') {
        inhalt = `<div class="kopf"><h1>Anzeige & Helligkeit</h1></div>
            <div class="gruppe-titel">Darstellung</div><div class="gruppe"><div class="reihe"><div class="label">Apps dunkel</div><div class="schalter ${S.e.dunkel !== false ? 'an' : ''}" data-act="einstDunkel"></div></div></div>
            <div class="gruppe-titel">Helligkeit</div><div class="gruppe"><div class="reihe"><div class="label">Helligkeit</div><input type="range" min="25" max="100" value="${S.e.helligkeit || 100}" id="es-hell"></div></div>
            <div class="gruppe-titel">Größe</div><div class="gruppe"><div class="reihe"><div class="label">Textgröße und Gerät <small>${S.e.groesse || 100} %</small></div><input type="range" min="70" max="130" step="5" value="${S.e.groesse || 100}" id="es-groesse"></div></div>`;
    } else if (seite === 'hintergrund') {
        inhalt = `<div class="kopf"><h1>Hintergrundbild</h1></div><div class="gruppe"><div class="tapeten">${[1, 2, 3, 4, 5, 6].map((i) => `<div class="wp-${i} ${Number(S.e.hintergrund || 1) === i ? 'an' : ''}" data-act="einstHintergrund" data-arg="${i}"></div>`).join('')}</div></div>`;
    } else if (seite === 'datenschutz') {
        inhalt = `<div class="kopf"><h1>Datenschutz</h1></div><div class="gruppe"><div class="reihe"><div class="label">Streamer-Modus<small>Verdeckt Bürger-ID, Telefonnummer und Geld</small></div><div class="schalter ${S.e.streamer ? 'an' : ''}" data-act="einstStreamer"></div></div></div>`;
    } else if (seite === 'home') {
        inhalt = `<div class="kopf"><h1>Home-Bildschirm</h1></div><div class="gruppe">
            <div class="reihe"><div class="label">Bearbeiten<small>Auf dem Home-Bildschirm eine App oder freie Fläche gedrückt halten: Apps verschieben, auf eine andere App ziehen = Ordner, „+“ = Widgets.</small></div></div>
            <div class="reihe klick rot" data-act="einstHomeReset">Home-Bildschirm zurücksetzen</div></div>`;
    } else {
        inhalt = `<div class="kopf"><h1>Info</h1></div><div class="gruppe">
            <div class="reihe"><div class="label">Name</div><span class="wert">iPad von ${esc((c && c.name || '').split(' ')[0])}</span></div>
            <div class="reihe"><div class="label">Modell</div><span class="wert">iFruit Pad Pro 11"</span></div>
            <div class="reihe"><div class="label">Apps</div><span class="wert">${verfuegbar().length}</span></div>
            <div class="reihe"><div class="label">Job-Apps</div><span class="wert">${S.d.jobApps.map((a) => esc(a.name)).join(', ') || 'keine'}</span></div></div>
            <div class="gruppe-fuss">Job-Apps erscheinen automatisch, sobald du den Job, die Firma oder die Gruppierung hast.</div>`;
    }
    return { html: `<div class="seitenleiste"><h1>Einstellungen</h1>
            <div class="gruppe" style="margin-bottom:1.2em"><div class="reihe"><div class="avatar" style="width:2.6em;height:2.6em;font-size:1em">${initialen(c && c.name)}</div><div class="label"><b>${esc(c && c.name)}</b><small>Tablet</small></div></div></div>
            ${nav('anzeige', 'Anzeige & Helligkeit', '#0a84ff', '<circle cx="12" cy="12" r="4.5"/><path d="M11 1h2v3h-2zm0 19h2v3h-2zM1 11h3v2H1zm19 0h3v2h-3z"/>')}
            ${nav('hintergrund', 'Hintergrundbild', '#32ade6', '<path d="M4 4h16v16H4zm2 12h12l-4-5-3 4-2-2z"/>')}
            ${nav('home', 'Home-Bildschirm', '#5e5ce6', '<path d="M4 4h7v7H4zm9 0h7v7h-7zM4 13h7v7H4zm9 0h7v7h-7z"/>')}
            ${nav('datenschutz', 'Datenschutz', '#30d158', '<path d="M12 2 4 5v6c0 5 3.4 9.4 8 11 4.6-1.6 8-6 8-11V5z"/>')}
            ${nav('info', 'Allgemein', '#8e8e93', '<path d="M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zm1 15h-2v-6h2zm0-8h-2V7h2z"/>')}</div>
        <div class="inhalt">${inhalt}</div>`,
        nachher(el) {
            const h = el.querySelector('#es-hell'); if (h) h.addEventListener('change', () => einstellen({ helligkeit: Number(h.value) }));
            const g = el.querySelector('#es-groesse'); if (g) g.addEventListener('change', () => { einstellen({ groesse: Number(g.value) }); setTimeout(neuZeichnen, 50); });
        } };
};

// ------------------------------------------------------------------ Aktionen
Object.assign(aktionen, {
    async aktualisieren() { await post('refresh'); },
    async rechnungZahlen(id) {
        const b = S.d.bills.find((x) => String(x.id) === String(id)); if (!b) return;
        if (await dialog({ titel: `${geld(b.betrag)} bezahlen?`, text: `${esc(b.job)} – ${esc(b.grund)}`, knoepfe: [{ label: 'Abbrechen' }, { label: 'Bezahlen' }] }) !== 1) return;
        const r = await post('payBill', { id: b.id });
        if (r && r.ok) banner('rechnungen', 'Bezahlt', `${geld(b.betrag)} an ${b.job}`); else hinweis('Zahlung fehlgeschlagen', (r && r.error) || 'Bitte Bankkonto prüfen.');
    },
    supportNeu() { ersetze('support', {}); },
    async supportOeffnen(id) {
        ersetze('support', { id: Number(id) });
        const t = await post('getReportThread', { id: Number(id) });
        if (S.app === 'support' && aktuell().p.id === Number(id)) { aktuell().p.thread = t || null; neuZeichnen(); }
    },
    async supportSenden() {
        const text = $('#sp-text').value.trim();
        if (text.length < 5) return hinweis('Zu kurz', 'Bitte beschreibe dein Anliegen (mindestens 5 Zeichen).');
        const r = await post('sendReport', { category: $('#sp-kat').value, text });
        if (r && r.ok) { banner('support', 'Anfrage gesendet', r.staffOnline ? `${r.staffOnline} Teammitglieder online` : 'Das Team meldet sich.'); }
        else hinweis('Nicht gesendet', (r && r.error) || 'Bitte später erneut versuchen.');
    },
    async supportAntworten(id) {
        const text = $('#sp-antwort').value.trim(); if (text.length < 2) return;
        const r = await post('replyReport', { id: Number(id), text });
        if (r && r.ok) aktionen.supportOeffnen(id); else hinweis('Nicht gesendet', (r && r.error) || '');
    },
    einstSeite(s) { ersetze('einstellungen', { seite: s }); },
    einstDunkel() { einstellen({ dunkel: S.e.dunkel === false }); neuZeichnen(); },
    einstStreamer() { einstellen({ streamer: !S.e.streamer }); neuZeichnen(); },
    einstHintergrund(i) { einstellen({ hintergrund: Number(i) }); neuZeichnen(); },
    async einstHomeReset() {
        if (await dialog({ titel: 'Home-Bildschirm zurücksetzen?', text: 'Ordner, Widgets und Anordnung gehen verloren.', knoepfe: [{ label: 'Abbrechen' }, { label: 'Zurücksetzen', rot: true }] }) !== 1) return;
        einstellen({ home: false });
        if (HOME) HOME.setzeLayout(homeStandard());
        einstellen({ home: HOME.layout() });
    },
});

// ------------------------------------------------------------------ Widgets
function wetterText() {
    const w = S.wetter; if (!w) return '';
    const typ = { EXTRASUNNY: 'Sonnig', CLEAR: 'Klar', NEUTRAL: 'Heiter', CLOUDS: 'Bewölkt', OVERCAST: 'Bedeckt', CLEARING: 'Aufklarend', RAIN: 'Regen', THUNDER: 'Gewitter', SMOG: 'Dunstig', FOGGY: 'Nebel', SNOW: 'Schnee', SNOWLIGHT: 'Schnee', BLIZZARD: 'Schneesturm', XMAS: 'Schnee' }[w.wetter] || 'Klar';
    const max = [20, 21, 22, 23, 24, 26, 29, 30, 29, 27, 23, 20][(w.monat || 0) % 12]; const min = [9, 10, 11, 13, 15, 17, 19, 19, 18, 15, 11, 9][(w.monat || 0) % 12];
    const t = Math.round(min + (max - min) * (1 + Math.cos(((w.h - 15) / 24) * 2 * Math.PI)) / 2) + (['RAIN', 'THUNDER'].includes(w.wetter) ? -4 : 0);
    return `${t}° ${typ}`;
}
async function widgetDatenLaden() {
    S.wetter = await post('wetter');
    if (HOME && !S.app) HOME.render();
}
Object.assign(WIDGETS, {
    uhr: { name: 'Uhr', beschreibung: 'Uhrzeit und Datum', groessen: ['klein', 'mittel'],
        render: (g) => (g === 'klein' ? `<div class="wg-titel">${esc(TAGE[S.zeit.wochentag] || '')}</div><div class="wg-gross" style="font-size:2.8em;margin-top:auto">${uhrText()}</div><div class="wg-klein">${S.zeit.tag}. ${esc(MONATE[(S.zeit.monat || 0) % 12])}</div>`
            : `<div class="wg-titel">Los Santos</div><div class="wg-gross" style="font-size:3.6em;margin-top:auto">${uhrText()}</div><div class="wg-klein">${esc(datumText())}</div>`) },
    wetter: { name: 'Wetter', beschreibung: 'Wetter in Los Santos', groessen: ['klein', 'mittel'],
        render: () => (S.wetter ? `<div class="wg-titel">Los Santos</div><div class="wg-gross" style="font-size:2.4em;margin-top:auto">${esc(wetterText().split(' ')[0])}</div><div class="wg-klein">${esc(wetterText().split(' ').slice(1).join(' '))}</div>` : '<div class="wg-titel">Wetter</div><div class="wg-klein" style="margin-top:auto">Lädt …</div>') },
    dienst: { name: 'Dienst', beschreibung: 'Job und Dienststatus', groessen: ['klein', 'mittel'],
        render: (g) => {
            const c = S.d && S.d.character; if (!c) return '';
            const k = `<div class="wg-titel">${esc(c.job.label || 'Arbeit')}</div><div style="font-size:1.25em;font-weight:600;margin-top:0.3em">${esc(c.job.grade || '')}</div><div class="wg-unten ${c.job.onduty ? 'wg-gruen' : ''}" style="font-weight:600">${c.job.onduty ? 'Im Dienst' : 'Außer Dienst'}</div>`;
            if (g === 'klein') return k;
            return `<div style="display:flex;gap:1.2em;height:100%"><div style="display:flex;flex-direction:column">${k}</div><div style="flex:1;display:flex;flex-direction:column;justify-content:center">${liste(S.d.jobApps).slice(0, 3).map((a) => `<div class="wg-zeile"><span>${esc(a.name)}</span><span>›</span></div>`).join('') || '<div class="wg-klein">Keine Job-Apps</div>'}</div></div>`;
        } },
    rechnungen: { name: 'Rechnungen', beschreibung: 'Offene Rechnungen und Bußgelder', groessen: ['klein', 'mittel'], oeffnen: () => oeffneApp('rechnungen'),
        render: (g) => {
            const l = liste(S.d && S.d.bills); const summe = l.reduce((s, b) => s + Number(b.betrag || 0), 0);
            if (g === 'klein') return `<div class="wg-titel" style="color:#ff9f0a">Rechnungen</div><div class="wg-gross" style="font-size:2.4em;margin-top:auto">${l.length}</div><div class="wg-klein">${l.length ? geld(summe) : 'Alles bezahlt'}</div>`;
            return `<div class="wg-titel" style="color:#ff9f0a">Rechnungen · ${geld(summe)}</div>${l.slice(0, 3).map((b) => `<div class="wg-zeile"><span>${esc(b.job)} – ${esc(b.grund)}</span><span>${geld(b.betrag)}</span></div>`).join('') || '<div class="wg-klein" style="margin-top:auto">Alles bezahlt</div>'}`;
        } },
    server: { name: 'Server', beschreibung: 'Spieler, Polizei und Rettungsdienst online', groessen: ['mittel', 'klein'], oeffnen: () => oeffneApp('server'),
        render: (g) => {
            const s = S.d && S.d.server; if (!s) return '';
            if (g === 'klein') return `<div class="wg-titel" style="color:#5e5ce6">Online</div><div class="wg-gross" style="font-size:2.4em;margin-top:auto">${s.online}</div><div class="wg-klein">von ${s.maxPlayers}</div>`;
            return `<div class="wg-titel" style="color:#5e5ce6">${esc(s.name)}</div><div style="display:flex;justify-content:space-around;margin-top:auto;text-align:center">
                <div><div class="wg-gross" style="font-size:2em">${s.online}</div><div class="wg-klein">Spieler</div></div><div><div class="wg-gross" style="font-size:2em">${s.police}</div><div class="wg-klein">Polizei</div></div><div><div class="wg-gross" style="font-size:2em">${s.ems}</div><div class="wg-klein">Rettung</div></div></div>`;
        } },
    support: { name: 'Support', beschreibung: 'Deine Anfragen an das Team', groessen: ['klein'], oeffnen: () => oeffneApp('support'),
        render: () => {
            const l = liste(S.d && S.d.reports).filter((r) => r.status !== 'erledigt');
            const neu = l.filter((r) => r.letzter === 'team').length;
            return `<div class="wg-titel" style="color:#64d2ff">Support</div><div class="wg-gross" style="font-size:2.4em;margin-top:auto">${l.length}</div><div class="wg-klein ${neu ? 'wg-gruen' : ''}">${neu ? `${neu} neue Antwort${neu === 1 ? '' : 'en'}` : 'offene Anfragen'}</div>`;
        } },
});
