// Kamera + Fotos: Aufnahme im Spiel (client/main.lua), Mediathek im iFruit-Konto, Teilen per iMessage, Foto als Hintergrund.
'use strict';

APPS.kamera = { name: 'Kamera', klasse: 'g-kamera', icon: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M9 4h6l1.5 2H20a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h3.5zm3 4.5a4.5 4.5 0 1 0 0 9 4.5 4.5 0 0 0 0-9zm0 2a2.5 2.5 0 1 1 0 5 2.5 2.5 0 0 1 0-5z"/></svg>' };
APPS.fotos = { name: 'Fotos', klasse: 'g-fotos', icon: '<svg viewBox="0 0 24 24"><g transform="translate(12 12)">' + ['#ff9f0a', '#ffd60a', '#30d158', '#64d2ff', '#0a84ff', '#bf5af2', '#ff375f', '#ff453a'].map((c, i) => `<ellipse rx="3" ry="6.5" cy="-4.5" fill="${c}" opacity=".85" transform="rotate(${i * 45})"/>`).join('') + '</g></svg>' };

const FOTOS = { liste: [], bilder: {} }; // bilder[id] = data-URI (Zwischenspeicher)
const FOTO_RE = /^\[foto:(\d+)\]$/;
const istFotoNachricht = (t) => FOTO_RE.test(String(t || ''));

async function fotoBildHolen(id) {
    if (FOTOS.bilder[id]) return FOTOS.bilder[id];
    const [ok, bild, eigen, ort, zeit] = await server('fotoBild', Number(id));
    if (!ok) return null;
    FOTOS.bilder[id] = { bild, eigen, ort, zeit };
    const keys = Object.keys(FOTOS.bilder); if (keys.length > 40) delete FOTOS.bilder[keys[0]]; // Speicher begrenzen
    return FOTOS.bilder[id];
}

// Vorschaubild (240 px) im Browser erzeugen und am Server ablegen
function vorschauErzeugen(id, bild) {
    return new Promise((resolve) => {
        const img = new Image();
        img.onload = () => {
            const s = 240 / Math.max(img.width, img.height);
            const c = document.createElement('canvas'); c.width = Math.round(img.width * s); c.height = Math.round(img.height * s);
            c.getContext('2d').drawImage(img, 0, 0, c.width, c.height);
            const v = c.toDataURL('image/webp', 0.7);
            server('fotoVorschau', Number(id), v);
            resolve(v);
        };
        img.onerror = () => resolve(null);
        img.src = bild;
    });
}

ANSICHTEN.fotos = () => {
    const l = FOTOS.liste;
    return {
        klasse: 'fotos-app',
        html: `<div class="kopf"><h1>Mediathek</h1><div class="w-klein" style="color:var(--text2)">${l.length} Foto${l.length === 1 ? '' : 's'}</div></div>
            <div class="inhalt" style="padding:0 0.15em 2.6em">${l.length ? `<div class="foto-raster">${l.map((f) => `<div class="foto-kachel" data-act="fotoZeigen" data-arg="${f.id}">${f.vorschau ? `<img src="${f.vorschau}">` : `<img data-vorschau="${f.id}">`}</div>`).join('')}</div>`
                : `<div class="leer"><b>Keine Fotos</b>${installiert('kamera') ? 'Fotos, die du mit der Kamera machst, erscheinen hier.' : 'Lade die Kamera-App im App Store.'}</div>`}</div>`,
        nachher(el) {
            el.querySelectorAll('img[data-vorschau]').forEach(async (img) => {
                const id = img.dataset.vorschau; const b = await fotoBildHolen(id); if (!b) return;
                const v = await vorschauErzeugen(id, b.bild);
                const f = FOTOS.liste.find((x) => String(x.id) === String(id)); if (f && v) f.vorschau = v;
                if (v && img.isConnected) img.src = v;
            });
        },
    };
};

ANSICHTEN.foto = (p) => ({
    klasse: 'foto-ansicht', weiss: true,
    html: `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck"><span class="chev"></span>${p.ausChat ? 'Zurück' : 'Mediathek'}</button><span class="titel" id="foto-info"></span><span></span></div></div>
        <div class="foto-gross"><img id="foto-bild" alt=""></div>
        <div class="foto-leiste">${p.eigen === false
            ? `<button class="link" data-act="fotoSichern" data-arg="${p.id}">In Mediathek sichern</button>`
            : `<button class="link" data-act="fotoTeilen" data-arg="${p.id}">Senden</button><button class="link" data-act="fotoHintergrund" data-arg="${p.id}">Als Hintergrund</button><button class="link rot" data-act="fotoLoeschen" data-arg="${p.id}">Löschen</button>`}</div>`,
    async nachher(el) {
        const b = await fotoBildHolen(p.id); if (!b || !el.isConnected) return;
        el.querySelector('#foto-bild').src = b.bild;
        const d = b.zeit ? new Date(b.zeit * 1000) : null;
        el.querySelector('#foto-info').innerHTML = `${esc(d ? d.toLocaleDateString('de-DE', { day: 'numeric', month: 'long' }) : '')}<small style="display:block;font-weight:400;font-size:0.75em;opacity:0.7">${esc(b.ort || (d ? `${zwei(d.getHours())}:${zwei(d.getMinutes())}` : ''))}</small>`;
        if (p.eigen === undefined && b.eigen === false) ersetze('foto', { ...p, eigen: false });
    },
});

async function fotosLaden() { const [l] = await server('fotos'); FOTOS.liste = liste(l); }

APP_OEFFNEN.fotos = async () => { await fotosLaden(); oeffne('fotos', {}, 'auf'); };
APP_OEFFNEN.kamera = () => post('kamera');

Object.assign(aktionen, {
    fotoZeigen(id) { oeffne('foto', { id: Number(id), eigen: true }); },
    fotoChat(id) { oeffne('foto', { id: Number(id), ausChat: true }); },
    async fotoLoeschen(id) {
        const r = await alertBox({ titel: 'Foto löschen?', text: 'Das Foto wird aus deinem iFruit-Konto gelöscht.', knoepfe: [{ label: 'Abbrechen' }, { label: 'Löschen', rot: true }] }); if (r.i !== 1) return;
        await server('fotoLoeschen', Number(id));
        FOTOS.liste = FOTOS.liste.filter((f) => String(f.id) !== String(id)); delete FOTOS.bilder[id];
        if (Number(E().hintergrundFoto) === Number(id)) { E().hintergrundFoto = 0; hintergrund(); }
        zurueck();
    },
    async fotoHintergrund(id) {
        await einstellung('hintergrundFoto', Number(id));
        hintergrund();
        mitteilung({ app: 'fotos', titel: 'Hintergrundbild', text: 'Das Foto ist jetzt dein Hintergrundbild.', dauer: 3000 });
    },
    async fotoTeilen(id) {
        const r = await alertBox({ titel: 'Foto senden', text: `Per iMessage an (Nummer). Kostet ca. 1 MB, über WLAN nichts.${S.inhalte.kontakte.length ? `\nKontakte: ${S.inhalte.kontakte.slice(0, 4).map((k) => k.name).join(', ')}` : ''}`,
            eingabe: { platzhalter: 'Nummer oder Kontaktname', max: 30 }, knoepfe: [{ label: 'Abbrechen' }, { label: 'Senden' }] });
        if (r.i !== 1 || !r.wert) return;
        const k = S.inhalte.kontakte.find((x) => x.name.toLowerCase() === r.wert.trim().toLowerCase());
        const an = k ? k.nummer : r.wert.replace(/[^\d+]/g, '');
        const [ok, n] = await server('fotoSenden', Number(id), an);
        if (!ok) return hinweis('Nicht gesendet', n || 'Foto konnte nicht gesendet werden.');
        const c = S.inhalte.chats.find((x) => x.partner === an);
        if (c) { c.letzte = n.text; c.zeit = n.zeit; } else S.inhalte.chats.unshift({ partner: an, letzte: n.text, zeit: n.zeit, ungelesen: 0 });
        mitteilung({ app: 'nachrichten', titel: nameVon(an), text: 'Foto gesendet.', dauer: 3000 });
    },
    async fotoSichern(id) {
        const [ok, msg] = await server('fotoSichern', Number(id));
        hinweis(ok ? 'Gesichert' : 'Nicht möglich', ok ? 'Das Foto ist jetzt in deiner Mediathek.' : msg || '');
    },
});

// Kamera-Modus: Handy ausblenden, Vollbild-Sucher zeigen (Bedienung über Tasten im Spiel)
const MIMIK_NAMEN = ['Neutral', 'Lächeln', 'Wütend', 'Gestresst'];
handler.kameraModus = (d) => {
    const ku = $('#kamera-ui');
    $('#handy').classList.toggle('kamera-modus', !!d.an);
    ku.classList.toggle('aus', !d.an);
    ku.classList.toggle('selfie', !!d.selfie);
    ku.querySelector('.ku-mimik').textContent = '';
    ku.querySelector('.ku-hilfe').innerHTML = d.selfie
        ? '<b>Enter</b> / <b>Klick</b> Auslösen · <b>↑</b> Rückkamera · <b>1–4</b> Mimik · <b>Rücktaste</b> Zurück'
        : '<b>Enter</b> / <b>Klick</b> Auslösen · <b>↑</b> Selfie · <b>Maus</b> Ausrichten · <b>Rücktaste</b> Zurück';
    const letztes = FOTOS.liste[0];
    if (d.an && letztes) fotoBildHolen(letztes.id).then((x) => { if (x) ku.querySelector('.ku-vorschau img').src = x.bild; });
};
handler.kameraUI = (d) => {
    const ku = $('#kamera-ui');
    ku.classList.toggle('versteckt', !d.sichtbar);
    if (d.blitz) { ku.classList.remove('blitzt'); void ku.offsetWidth; ku.classList.add('blitzt'); }
};
handler.kameraMimik = (d) => { $('#kamera-ui .ku-mimik').textContent = MIMIK_NAMEN[d.index - 1] || ''; };
handler.fotoNeu = async (d) => {
    if (!d.id) return;
    FOTOS.liste.unshift({ id: d.id, zeit: Math.floor(Date.now() / 1000) });
    const x = await fotoBildHolen(d.id);
    if (x) { const img = $('#kamera-ui .ku-vorschau img'); img.src = x.bild; img.parentElement.classList.remove('neu'); void img.offsetWidth; img.parentElement.classList.add('neu'); }
};

// Hintergrundbild aus der Mediathek
const hintergrundOhneFoto = hintergrund;
hintergrund = function () { // eslint-disable-line no-func-assign
    hintergrundOhneFoto();
    const id = Number(E().hintergrundFoto) || 0; const wp = $('#wallpaper');
    if (!id) { wp.style.backgroundImage = ''; return; }
    fotoBildHolen(id).then((b) => { if (b && Number(E().hintergrundFoto) === id) wp.style.backgroundImage = `url("${b.bild}")`; });
};

// Fotos in Nachrichten: Vorschau im Chat, „📷 Foto“ in Listen und Mitteilungen
const kurztext = (t) => (istFotoNachricht(t) ? '📷 Foto' : t);
const chatOhneFoto = ANSICHTEN.chat;
ANSICHTEN.chat = (p) => {
    const res = chatOhneFoto(p);
    res.html = res.html.replace(/<div class="blase (ich|du)[^"]*">\[foto:(\d+)\]<\/div>/g, (_, wer, id) => `<div class="blase ${wer} foto" data-act="fotoChat" data-arg="${id}"><img data-chatfoto="${id}" alt="Foto"></div>`);
    const nachher = res.nachher;
    res.nachher = (el) => {
        if (nachher) nachher(el);
        el.querySelectorAll('img[data-chatfoto]').forEach(async (img) => { const b = await fotoBildHolen(img.dataset.chatfoto); if (b && img.isConnected) img.src = b.bild; });
    };
    return res;
};
const nachrichtenOhneFoto = ANSICHTEN.nachrichten;
ANSICHTEN.nachrichten = (p) => {
    const alt = S.inhalte.chats.map((c) => c.letzte);
    S.inhalte.chats.forEach((c) => { c.letzte = kurztext(c.letzte); });
    const res = nachrichtenOhneFoto(p);
    S.inhalte.chats.forEach((c, i) => { c.letzte = alt[i]; });
    return res;
};
const nachrichtOhneFoto = handler.nachricht;
handler.nachricht = (d) => {
    if (d.nachricht && istFotoNachricht(d.nachricht.text)) {
        const kopie = { ...d, nachricht: { ...d.nachricht } };
        // Banner/Sperrbildschirm zeigen „📷 Foto“, der Chat-Verlauf bekommt den Originaltext
        const orig = mitteilung;
        mitteilung = (m) => orig({ ...m, text: m.text === esc(d.nachricht.text) ? '📷 Foto' : m.text }); // eslint-disable-line no-func-assign
        nachrichtOhneFoto(kopie);
        mitteilung = orig; // eslint-disable-line no-func-assign
        const m = S.mitteilungen[S.mitteilungen.length - 1]; if (m && m.text === d.nachricht.text) m.text = '📷 Foto';
        return;
    }
    nachrichtOhneFoto(d);
};
