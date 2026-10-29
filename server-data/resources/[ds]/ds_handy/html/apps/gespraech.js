// Telefonate: Anrufbildschirm (Stumm, Tasten, Lautsprecher, Halten, Konferenz, Anklopfen, Video), Anruf-Balken bei weggestecktem Handy.
// Den Zustand schickt der Server (S.tel = { aktiv, gehalten, rein, raus }); hier wird nur angezeigt und weitergegeben.
'use strict';

Object.assign(I, {
    mikroAus: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M9 9v3a3 3 0 0 0 5.1 2.1M15 10V5a3 3 0 0 0-5.7-1.3"/><path d="M19 11a7 7 0 0 1-1.2 3.9M5 11a7 7 0 0 0 11.5 5.4M12 18v3M3 3l18 18"/></svg>',
    lautsprecher: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M4 9h3.5L12 5v14l-4.5-4H4z"/><path d="M15.5 8.5a5 5 0 0 1 0 7M18 6a8.5 8.5 0 0 1 0 12" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/></svg>',
    video: '<svg viewBox="0 0 24 24" fill="currentColor"><rect x="2.5" y="6" width="13" height="12" rx="2.5"/><path d="M16.5 10.5L21.5 7v10l-5-3.5z"/></svg>',
    pause: '<svg viewBox="0 0 24 24" fill="currentColor"><rect x="6.5" y="5" width="3.6" height="14" rx="1"/><rect x="13.9" y="5" width="3.6" height="14" rx="1"/></svg>',
    zusammen: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M6 4v5a4 4 0 0 0 4 4h4a4 4 0 0 1 4 4v3M18 4v5a4 4 0 0 1-4 4"/><path d="M3 7l3-3 3 3M15 7l3-3 3 3"/></svg>',
    wechseln: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M7 4L3 8l4 4M3 8h14M17 20l4-4-4-4M21 16H7"/></svg>',
    runter: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M6 9l6 6 6-6"/></svg>',
});

// ------------------------------------------------------------------ Hilfen
const telEtwas = () => !!(S.tel.aktiv || S.tel.gehalten || S.tel.rein || S.tel.raus);
const nurEingehend = () => !!(S.tel.rein && !S.tel.aktiv && !S.tel.gehalten && !S.tel.raus);
function gespraechNummer(g) { const t = liste(g && g.teilnehmer); return t.length === 1 ? t[0].nummer : null; }
function gespraechName(g) {
    const t = liste(g && g.teilnehmer);
    if (t.length === 1) return nameVon(t[0].nummer);
    return t.length ? `Konferenz · ${t.length + 1} Personen` : 'Gespräch';
}
// Hauptanruf für Dynamic Island, Balken und Altcode (S.anruf)
function anrufAbleiten() {
    const t = S.tel;
    const g = t.aktiv || t.gehalten;
    if (t.raus) return { id: t.raus.id, nummer: t.raus.nummer, status: 'raus' };
    if (g) return { id: g.id, nummer: gespraechNummer(g) || (liste(g.teilnehmer)[0] || {}).nummer, status: 'aktiv', start: g.start };
    if (t.rein) return { id: t.rein.id, nummer: t.rein.nummer, status: 'rein' };
    return null;
}
function anrufZeigen(animation = 'auf') {
    S.stapel = S.stapel.filter((x) => x.name !== 'anruf');
    S.stapel.push({ name: 'anruf', p: {} });
    rendern(animation);
}
const dauerSeit = (g) => dauerText(Math.max(0, Math.floor((Date.now() - (g ? g.start : Date.now())) / 1000)));
// Wartet man, weil alle anderen gehalten haben?
const werdeGehalten = (g) => !!(g && liste(g.teilnehmer).length && liste(g.teilnehmer).every((x) => x.gehalten));

// ------------------------------------------------------------------ Töne
const DTMF = { 1: [697, 1209], 2: [697, 1336], 3: [697, 1477], 4: [770, 1209], 5: [770, 1336], 6: [770, 1477],
    7: [852, 1209], 8: [852, 1336], 9: [852, 1477], '*': [941, 1209], 0: [941, 1336], '#': [941, 1477] };
function dtmfTon(z, vol = 0.07) {
    const f = DTMF[z]; if (!f) return;
    const ziel = ac().destination; const t = ac().currentTime + 0.01;
    note(ziel, f[0], t, 0.16, 'sine', vol); note(ziel, f[1], t, 0.16, 'sine', vol);
}
let warteTimer = null;
function wartemusik(an) {
    if (an === !!warteTimer) return;
    if (!an) { clearInterval(warteTimer); warteTimer = null; return; }
    const spiel = () => { const z = ac().destination; const t0 = ac().currentTime + 0.05; [523, 659, 784, 659, 587, 698, 880, 698].forEach((f, i) => note(z, f, t0 + i * 0.42, 0.38, 'triangle', 0.05)); };
    spiel(); warteTimer = setInterval(spiel, 3600);
}
let klopfTimer = null;
function anklopfTon(an) {
    if (an === !!klopfTimer) return;
    if (!an) { clearInterval(klopfTimer); klopfTimer = null; return; }
    const spiel = () => { const z = ac().destination; const t = ac().currentTime + 0.02; note(z, 440, t, 0.2, 'sine', 0.09); note(z, 440, t + 0.35, 0.2, 'sine', 0.09); };
    spiel(); klopfTimer = setInterval(spiel, 4000);
}

// ------------------------------------------------------------------ Anrufbildschirm
function aKnopf(act, icon, label, { an = false, aus = false } = {}) {
    return `<div class="g-knopf ${an ? 'an' : ''} ${aus ? 'aus' : ''}" ${aus ? '' : `data-act="${act}"`}><span>${icon}</span><small>${esc(label)}</small></div>`;
}
const endeKnopf = (act = 'auflegen', label = 'Beenden') => `<div class="a-knopf"><div class="anruf-knopf rot" data-act="${act}">${I.telefon}</div>${esc(label)}</div>`;

function anklopfenHtml(t) {
    if (!t.rein || nurEingehend()) return '';
    const name = nameVon(t.rein.nummer);
    const knoepfe = [];
    if (t.aktiv) knoepfe.push(`<button data-act="annehmen" data-arg="beenden">Beenden &amp; annehmen</button>`);
    knoepfe.push(t.aktiv ? `<button data-act="annehmen" data-arg="halten">Halten &amp; annehmen</button>` : `<button data-act="annehmen">Annehmen</button>`);
    knoepfe.push(`<button class="rot" data-act="ablehnen">Ablehnen</button>`);
    return `<div class="g-klopfen"><div class="avatar">${initialen(kontaktVon(t.rein.nummer) ? name : '')}</div><div class="g-klopfen-text"><b>${esc(name)}</b><small>klopft an</small></div><div class="g-klopfen-knoepfe">${knoepfe.join('')}</div></div>`;
}

function videoAnsicht(g) {
    const name = gespraechName(g);
    const vb = S.videoBilder || {};
    const bild = S.videoStatus === 'bild' && vb.partner;
    return {
        klasse: 'anruf video', weiss: true, ohneHomebar: true,
        html: `<div class="v-bild">
                <div class="v-hg" id="v-hg" style="${bild ? `background-image:url('${vb.partner}')` : ''}"></div>
                <img id="v-partner" class="v-partner ${vb.spricht ? 'spricht' : ''}" src="${bild ? vb.partner : ''}" style="${bild ? '' : 'display:none'}" alt="">
                ${bild ? '' : `<div class="v-hinweis"><div class="avatar gross">${initialen(name)}</div>Video wird verbunden …</div>`}
            </div>
            <div class="v-oben"><b>${esc(name)}</b><span id="a-status">${esc(dauerSeit(g))}</span></div>
            <div class="v-ich"><img id="v-ich" src="${vb.ich || ''}" style="${vb.ich ? '' : 'display:none'}" alt="">${vb.ich ? '' : `<div class="avatar">${initialen(S.geraet && S.geraet.name)}</div>`}<small>Du</small></div>
            ${anklopfenHtml(S.tel)}
            <div class="v-knoepfe">${aKnopf('stumm', I.mikroAus, 'Stumm', { an: g.stumm })}${aKnopf('videoAus', I.video, 'Kamera aus', { an: true })}${aKnopf('minimieren', I.runter, 'Minimieren')}</div>
            <div class="a-knoepfe v-ende">${endeKnopf()}</div>`,
        nachher(el) { laufendeZeit(el, g); },
    };
}

function laufendeZeit(el, g) {
    const t = setInterval(() => {
        const s = el.querySelector('#a-status');
        const jetzt = S.tel.aktiv && S.tel.aktiv.id === g.id ? S.tel.aktiv : null;
        if (!s || !jetzt || werdeGehalten(jetzt)) return clearInterval(t);
        s.textContent = dauerSeit(jetzt);
    }, 1000);
}

ANSICHTEN.anruf = (p) => {
    const t = S.tel;
    const a = S.anruf;
    if (!a && !telEtwas()) return { klasse: 'anruf', html: `<div class="a-name">${esc(S.anrufEndeName || '')}</div><div class="a-status">${esc(S.anrufEndeGrund || 'Anruf beendet')}</div>`, weiss: true };

    // Besetzt / nicht erreichbar (nur hier angezeigt)
    if (a && a.id === -1) {
        return { klasse: 'anruf', weiss: true,
            html: `<div class="avatar gross">${initialen(kontaktVon(a.nummer) ? nameVon(a.nummer) : '')}</div><div class="a-name">${esc(nameVon(a.nummer))}</div><div class="a-status">${esc(a.info || '')}</div>
                <div class="a-knoepfe">${endeKnopf()}</div>` };
    }

    // Eingehender Anruf ohne laufendes Gespräch
    if (nurEingehend()) {
        const n = t.rein.nummer;
        return { klasse: 'anruf', weiss: true,
            html: `<div class="avatar gross">${initialen(kontaktVon(n) ? nameVon(n) : '')}</div><div class="a-name">${esc(nameVon(n))}</div><div class="a-status">Mobil</div>
                <div class="a-knoepfe"><div class="a-knopf"><div class="anruf-knopf rot" data-act="ablehnen">${I.telefon}</div>Ablehnen</div><div class="a-knopf"><div class="anruf-knopf" data-act="annehmen">${I.telefon}</div>Annehmen</div></div>` };
    }

    if (t.aktiv && t.aktiv.video) return videoAnsicht(t.aktiv);

    const g = t.aktiv || (!t.raus ? t.gehalten : null);
    const nummer = t.raus ? t.raus.nummer : gespraechNummer(g);
    const name = t.raus ? nameVon(t.raus.nummer) : gespraechName(g);
    let status;
    if (t.raus) status = 'wird angerufen …';
    else if (!t.aktiv) status = 'gehalten';
    else if (werdeGehalten(t.aktiv)) status = 'Du wirst gehalten …';
    else if (t.aktiv.videoWartet) status = 'Video angefragt …';
    else status = dauerSeit(t.aktiv);

    // Zweites Gespräch oben (gehalten) – tippen = wechseln
    const zweit = t.gehalten && (t.aktiv || t.raus) ? `<div class="g-zweit"><div data-act="halten"><b>${esc(gespraechName(t.gehalten))}</b><small>gehalten · tippen zum Wechseln</small></div><span class="g-zweit-x" data-act="gehaltenAuflegen">Beenden</span></div>` : '';
    const konferenz = g && liste(g.teilnehmer).length > 1
        ? `<div class="g-liste">${liste(g.teilnehmer).map((x) => `<div><span>${esc(nameVon(x.nummer))}</span><small>${x.gehalten ? 'gehalten' : x.stumm ? 'stumm' : ''}</small></div>`).join('')}</div>` : '';
    const videoFrage = t.aktiv && t.aktiv.videoAnfrage
        ? `<div class="g-frage"><b>${esc(name)} möchte einen Videoanruf</b><div><button data-act="videoAus">Ablehnen</button><button class="gruen" data-act="videoAn">Annehmen</button></div></div>` : '';

    let mitte;
    if (p.tasten) {
        const tasten = [1, 2, 3, 4, 5, 6, 7, 8, 9, '*', 0, '#'];
        mitte = `<div class="g-dtmf" id="a-dtmf">${esc(p.dtmf || '')}</div>
            <div class="tasten g-tasten">${tasten.map((z) => `<div class="taste-z" data-act="dtmf" data-arg="${z}"><b>${z}</b><small>${BUCHST[z] || '&nbsp;'}</small></div>`).join('')}</div>
            <button class="link g-ausblenden" data-act="anrufTasten">Ausblenden</button>`;
    } else {
        const aktiv = t.aktiv;
        const einzeln = aktiv && liste(aktiv.teilnehmer).length === 1;
        const k = nummer && kontaktVon(nummer);
        mitte = `<div class="g-raster">
            ${aKnopf('stumm', I.mikroAus, 'Stumm', { an: aktiv && aktiv.stumm, aus: !aktiv })}
            ${aKnopf('anrufTasten', I.tasten, 'Tasten', { aus: !aktiv })}
            ${aKnopf('lautsprecher', I.lautsprecher, 'Lautsprecher', { an: g && g.lautsprecher, aus: !g || !!t.raus })}
            ${aktiv && t.gehalten ? aKnopf('zusammenfuehren', I.zusammen, 'Zusammenführen') : aKnopf('anrufHinzu', I.plus, 'Hinzufügen', { aus: !aktiv || !!t.raus })}
            ${aKnopf('videoAn', I.video, 'Video', { an: aktiv && aktiv.videoWartet, aus: !einzeln || werdeGehalten(aktiv) })}
            ${aKnopf('halten', aktiv && t.gehalten ? I.wechseln : I.pause, aktiv && t.gehalten ? 'Wechseln' : aktiv ? 'Halten' : 'Fortsetzen', { an: !aktiv && !!t.gehalten, aus: !!t.raus || !g })}
            ${aKnopf('anrufKontakt', I.kontakt, k ? 'Kontakt' : 'Speichern', { aus: !nummer || nummer === 'Unbekannt' })}
            ${aKnopf('anrufNotiz', I.stift, 'Notiz')}
            ${aKnopf('minimieren', I.runter, 'Minimieren')}
        </div>`;
    }
    return {
        klasse: `anruf gespraech ${zweit ? 'mit-zweit' : ''}`, weiss: true,
        html: `${zweit}<div class="avatar gross">${g && liste(g.teilnehmer).length > 1 && !t.raus ? I.gruppe.replace('<svg', '<svg style="width:55%;height:55%"') : initialen(nummer && kontaktVon(nummer) ? name : '')}</div><div class="a-name">${esc(name)}</div><div class="a-status" id="a-status">${esc(status)}</div>
            ${konferenz}${videoFrage}${anklopfenHtml(t)}${mitte}
            <div class="a-knoepfe">${endeKnopf()}</div>`,
        nachher(el) { if (t.aktiv && !werdeGehalten(t.aktiv) && !t.raus && !t.aktiv.videoWartet) laufendeZeit(el, t.aktiv); },
    };
};

// ------------------------------------------------------------------ Aktionen
Object.assign(aktionen, {
    async annehmen(modus) {
        const r = S.tel.rein; if (!r) return;
        const [ok, msg] = await server('annehmen', r.id, modus || null);
        if (!ok && msg) hinweis('Anruf', msg);
    },
    ablehnen() { if (S.tel.rein) server('auflegen', 'rein'); },
    auflegen() {
        if (S.anruf && S.anruf.id === -1) { freizeichen(null); return anrufVorbei('Anruf beendet'); }
        const t = S.tel;
        if (t.raus) return server('auflegen', 'raus');
        if (t.aktiv) return server('auflegen', t.aktiv.id);
        if (t.gehalten) return server('auflegen', t.gehalten.id);
        anrufVorbei('Anruf beendet');
    },
    gehaltenAuflegen() { if (S.tel.gehalten) server('auflegen', S.tel.gehalten.id); },
    halten() { server('halten'); },
    async zusammenfuehren() { const [ok, msg] = await server('zusammenfuehren'); if (!ok && msg) hinweis('Konferenz', msg); },
    stumm() { server('stumm'); },
    lautsprecher() { server('lautsprecher'); },
    anrufTasten() { const p = aktuell().p; p.tasten = !p.tasten; neuZeichnen(); },
    dtmf(z) {
        const p = aktuell().p; if (!p.tasten) return;
        dtmfTon(z);
        p.dtmf = ((p.dtmf || '') + z).slice(-18);
        const el = $('#a-dtmf'); if (el) el.textContent = p.dtmf;
        server('ton', String(z));
    },
    anrufHinzu() {
        if (!S.entsperrt) return hinweis('Gesperrt', 'Entsperre zuerst dein Handy.');
        oeffne('telefon', { tab: 'kontakte' });
    },
    async videoAn() {
        if (S.tel.aktiv && S.tel.aktiv.videoWartet) return;
        const [ok, msg] = await server('video', true);
        if (!ok) hinweis('Videoanruf', msg || 'Nicht möglich.');
    },
    videoAus() { server('video', false); },
    anrufKontakt() {
        const t = S.tel;
        const n = t.raus ? t.raus.nummer : gespraechNummer(t.aktiv || t.gehalten);
        if (!n || n === 'Unbekannt') return;
        if (!S.entsperrt) return hinweis('Gesperrt', 'Entsperre zuerst dein Handy.');
        const k = kontaktVon(n);
        if (k) aktionen.kontaktZeigen(k.id); else aktionen.kontaktNeu(n);
    },
    async anrufNotiz() {
        if (!S.entsperrt) return hinweis('Gesperrt', 'Entsperre zuerst dein Handy.');
        if (STORE_APP('notizen') && !installiert('notizen')) return hinweis('Notizen', 'Lade zuerst die App „Notizen“ im App Store.');
        const g = S.tel.aktiv || S.tel.gehalten;
        const wer = S.tel.raus ? nameVon(S.tel.raus.nummer) : gespraechName(g);
        await notizenLaden();
        oeffne('notiz', { vorlage: `Telefonat mit ${wer} · ${uhrText()}\n` });
    },
    minimieren() { post('schliessen'); },
});

// Ziffern auf der Tastatur im Tastenfeld des Gesprächs
document.addEventListener('keydown', (e) => {
    if (aktuelleAnsicht === 'anruf' && aktuell().p && aktuell().p.tasten && /^[0-9*#]$/.test(e.key)) aktionen.dtmf(e.key);
});

// ------------------------------------------------------------------ Anruf-Balken (Handy weggesteckt)
let balkenTimer = null;
function balken() {
    const el = $('#anrufbalken'); if (!el) return;
    const zeigen = !S.offen && telEtwas() && !nurEingehend();
    el.classList.toggle('an', zeigen);
    document.body.classList.toggle('mit-balken', zeigen);
    clearInterval(balkenTimer);
    if (!zeigen) return;
    const upd = () => {
        const t = S.tel;
        const g = t.aktiv || t.gehalten;
        if (!telEtwas()) return balken();
        const name = t.raus ? nameVon(t.raus.nummer) : gespraechName(g);
        const info = [];
        if (t.raus) info.push('wird angerufen');
        else if (!t.aktiv) info.push('gehalten');
        else if (werdeGehalten(t.aktiv)) info.push('du wirst gehalten');
        if (t.aktiv && t.aktiv.stumm) info.push('stumm');
        if (g && g.lautsprecher && !t.raus) info.push('Lautsprecher');
        if (t.gehalten && t.aktiv) info.push(`${gespraechName(t.gehalten)} wartet`);
        if (t.rein) info.push(`${nameVon(t.rein.nummer)} klopft an`);
        el.innerHTML = `<span class="ab-punkt ${t.aktiv && !werdeGehalten(t.aktiv) ? '' : 'wartet'}"></span>
            <div class="ab-text"><b>${esc(name)}</b><small>${esc(info.join(' · ') || 'Gespräch läuft')}</small></div>
            <span class="ab-zeit">${t.aktiv ? esc(dauerSeit(t.aktiv)) : ''}</span><span class="taste-hinweis">M</span>`;
    };
    upd(); balkenTimer = setInterval(upd, 1000);
}

// Dynamic Island + Balken nach jedem Zeichnen
const islandOhneBalken = island;
island = function () { // eslint-disable-line no-func-assign
    islandOhneBalken();
    balken();
};

function verpasstMelden(nummer) {
    S.verpasst++;
    S.mitteilungen.push({ app: 'telefon', titel: 'Verpasster Anruf', text: nameVon(nummer), zeit: 'jetzt' });
    if (E().nichtStoeren) return;
    const rueckruf = nummer && nummer !== 'Unbekannt';
    mitteilung({ app: 'telefon', titel: 'Verpasster Anruf', text: `${esc(nameVon(nummer))}${rueckruf ? '<br><span class="m-aktion">Zurückrufen</span>' : ''}`,
        dauer: 8000, ziel: rueckruf ? () => anrufStarten(nummer) : null });
}

// ------------------------------------------------------------------ Nachrichten vom Client
Object.assign(handler, {
    telefon(d) {
        const t = d.tel || {};
        const alt = S.tel;
        S.tel = { aktiv: t.aktiv || null, gehalten: t.gehalten || null, rein: t.rein || null, raus: t.raus || null };
        for (const k of ['aktiv', 'gehalten']) {
            const g = S.tel[k];
            if (g) { g.teilnehmer = liste(g.teilnehmer); g.start = Date.now() - (Number(g.seit) || 0) * 1000; }
        }
        if (alt.raus && !S.tel.raus) freizeichen(null);
        if (!alt.raus && S.tel.raus) freizeichen('frei');
        const v = t.vorbei;
        if (v && v.verpasst) verpasstMelden(v.nummer);
        if (!S.tel.rein && S.anrufBanner) { S.anrufBanner.weg(); S.anrufBanner = null; }
        anklopfTon(!!(S.tel.rein && !nurEingehend()));
        wartemusik(werdeGehalten(S.tel.aktiv));
        if (!S.tel.aktiv || !S.tel.aktiv.video) S.videoStatus = null;

        if (!telEtwas()) {
            if (S.anruf && S.anruf.id !== -1) {
                if (v && v.art === 'raus') S.anruf = { ...S.anruf, status: 'raus', nummer: v.nummer };
                anrufVorbei(v ? v.grund : 'Anruf beendet');
            }
            return balken();
        }
        if (!S.anruf || S.anruf.id !== -1) S.anruf = anrufAbleiten();
        const neuRein = S.tel.rein && (!alt.rein || alt.rein.id !== S.tel.rein.id);
        if (neuRein && !S.offen) {
            S.anrufBanner = mitteilung({ app: 'telefon', titel: S.tel.rein.anklopfen ? 'Anklopfen' : 'Eingehender Anruf',
                text: `${esc(nameVon(S.tel.rein.nummer))}<br><span class="taste-hinweis">M</span>Handy nehmen`, dauer: 0, anruf: true, stumm: S.tel.rein.lautlos });
        }
        if (S.offen && (neuRein || (!alt.raus && S.tel.raus)) && aktuelleAnsicht !== 'anruf') anrufZeigen('auf');
        else if (aktuelleAnsicht === 'anruf') neuZeichnen();
        else island();
    },
    ton(d) { dtmfTon(d.z, 0.05); },
    // Neues Videobild: nur die Bilder tauschen, nicht neu zeichnen (sonst flackert es)
    videoBild(d) {
        S.videoBilder = S.videoBilder || {};
        S.videoBilder[d.wer] = d.bild;
        if (d.wer === 'partner') S.videoBilder.spricht = !!d.spricht;
        if (aktuelleAnsicht !== 'anruf') return;
        const img = $(d.wer === 'partner' ? '#v-partner' : '#v-ich');
        if (!img) return;
        if (img.style.display === 'none') return neuZeichnen();
        const neu = new Image();
        neu.onload = () => {
            img.src = d.bild;
            if (d.wer === 'partner') { const hg = $('#v-hg'); if (hg) hg.style.backgroundImage = `url('${d.bild}')`; img.classList.toggle('spricht', !!d.spricht); }
        };
        neu.src = d.bild;
    },
    video(d) {
        S.videoStatus = d.status === 'aus' ? null : d.status;
        if (d.status === 'aus' || d.status === 'verbinde') S.videoBilder = {};
        if (aktuelleAnsicht === 'anruf') neuZeichnen(); else island();
    },
});

// Handy während eines Gesprächs öffnen: direkt zum Anruf, mit Face ID im Hintergrund entsperren
const oeffnenOhneGespraech = handler.oeffnen;
handler.oeffnen = (d) => {
    oeffnenOhneGespraech(d);
    if (S.anruf && S.geraet && S.geraet.eingerichtet && S.geraet.faceId) {
        server('entsperren', null).then(([ok, inh]) => {
            if (!ok || !S.offen || S.entsperrt) return;
            setzeInhalte(inh);
            S.entsperrt = true;
            S.stapel = [{ name: 'home' }, ...S.stapel.filter((x) => x.name !== 'sperre')];
        });
    }
    balken();
};
const schliessenOhneBalken = handler.schliessen;
handler.schliessen = (d) => { schliessenOhneBalken(d); balken(); };
