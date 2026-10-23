// Uhr: Wecker (Spielzeit, am Gerät gespeichert, klingelt auch bei geschlossenem Handy), Stoppuhr und Timer (echte Sekunden)
'use strict';

APPS.uhr = { name: 'Uhr', klasse: 'g-uhr', icon: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round"><circle cx="12" cy="12" r="9.5" fill="#fff" stroke="none"/><path d="M12 5.5V12l4 2.5" stroke="#000" stroke-width="1.8"/><path d="M12 12 8.5 16" stroke="#ff9f0a" stroke-width="1.2"/></svg>' };

const UHR = {
    stopp: { laeuft: false, start: 0, vorher: 0, runden: [] },
    timer: { laeuft: false, ende: 0, rest: 0, dauer: 0, takt: null },
};
const weckerListe = () => liste(E().wecker);
const zeitMs = (ms, zehntel) => {
    const s = Math.floor(ms / 1000);
    const t = `${zwei(Math.floor(s / 60))}:${zwei(s % 60)}`;
    return zehntel ? `${t},${zwei(Math.floor((ms % 1000) / 10))}` : t;
};
const stoppZeit = () => UHR.stopp.vorher + (UHR.stopp.laeuft ? Date.now() - UHR.stopp.start : 0);
const timerRest = () => (UHR.timer.laeuft ? Math.max(0, UHR.timer.ende - Date.now()) : UHR.timer.rest);
const hms = (ms) => { const s = Math.ceil(ms / 1000); const h = Math.floor(s / 3600); return h ? `${h}:${zwei(Math.floor((s % 3600) / 60))}:${zwei(s % 60)}` : `${zwei(Math.floor(s / 60))}:${zwei(s % 60)}`; };

ANSICHTEN.uhr = (p) => {
    const tab = p.tab || 'wecker';
    let inhalt = '';
    if (tab === 'wecker') {
        const l = weckerListe();
        inhalt = `<div class="kopf"><div class="zeile"><span></span><button class="link" data-act="weckerNeu" style="font-size:1.6em">+</button></div><h1>Wecker</h1></div>
            <div class="inhalt">${l.length ? `<div class="gruppe">${l.map((w, i) => `<div class="reihe wecker-zeile ${w.an ? '' : 'aus-grau'}" data-act="weckerBearbeiten" data-arg="${i}">
                <div class="label"><span class="w-zeit">${zwei(w.h)}:${zwei(w.m)}</span><small>${esc(w.name || 'Wecker')}${w.taeglich ? ', täglich' : ''}</small></div>
                <div class="schalter ${w.an ? 'an' : ''}" data-act="weckerSchalter" data-arg="${i}"></div></div>`).join('')}</div>`
            : '<div class="leer"><b>Keine Wecker</b>Tippe auf +, um einen Wecker zu stellen.</div>'}
            <div class="gruppe-fuss">Der Wecker richtet sich nach der Uhrzeit des Handys und klingelt auch, wenn das Handy in der Tasche ist – sofern der Akku nicht leer ist.</div></div>`;
    } else if (tab === 'stoppuhr') {
        const st = UHR.stopp; const r = st.runden;
        inhalt = `<div class="uhr-gross" id="uhr-anzeige">${zeitMs(stoppZeit(), true)}</div>
            <div class="uhr-knoepfe"><div class="uhr-knopf grau" data-act="stoppRunde">${st.laeuft ? 'Runde' : 'Zurücksetzen'}</div><div class="uhr-knopf ${st.laeuft ? 'rot' : 'gruen'}" data-act="stoppStart">${st.laeuft ? 'Stopp' : 'Start'}</div></div>
            <div class="inhalt">${r.length ? `<div class="gruppe">${r.map((z, i) => `<div class="reihe"><div class="label">Runde ${r.length - i}</div><span class="wert" style="font-variant-numeric:tabular-nums">${zeitMs(z, true)}</span></div>`).join('')}</div>` : ''}</div>`;
    } else {
        const t = UHR.timer; const aktiv = t.laeuft || t.rest > 0;
        inhalt = aktiv
            ? `<div class="uhr-gross" id="uhr-anzeige">${hms(timerRest())}</div>
                <div class="uhr-knoepfe"><div class="uhr-knopf grau" data-act="timerAbbrechen">Abbrechen</div><div class="uhr-knopf ${t.laeuft ? 'orange' : 'gruen'}" data-act="timerPause">${t.laeuft ? 'Pause' : 'Fortsetzen'}</div></div>`
            : `<div class="timer-wahl"><label>Std.<input type="number" id="t-h" min="0" max="23" value="0"></label><label>Min.<input type="number" id="t-m" min="0" max="59" value="${p.min ?? 5}"></label><label>Sek.<input type="number" id="t-s" min="0" max="59" value="0"></label></div>
                <div class="uhr-knoepfe"><div class="uhr-knopf grau" style="visibility:hidden">–</div><div class="uhr-knopf gruen" data-act="timerStart">Start</div></div>
                <div class="inhalt"><div class="gruppe-titel">Schnell</div><div class="gruppe">${[1, 3, 5, 10, 15, 30].map((m) => `<div class="reihe blau" data-act="timerSchnell" data-arg="${m * 60}"><div class="label">${m} Minute${m === 1 ? '' : 'n'}</div></div>`).join('')}</div></div>`;
    }
    const tabs = [['wecker', 'Wecker', '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 4a8 8 0 1 0 0 16 8 8 0 0 0 0-16zm1 8.4 3 1.8-.8 1.3L11 13V7.5h2zM6.3 2.3 2.3 5.6l1.3 1.5 4-3.3zm11.4 0-1.3 1.5 4 3.3 1.3-1.5z"/></svg>'],
        ['stoppuhr', 'Stoppuhr', I.uhr], ['timer', 'Timer', '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M9 1h6v2H9zm3 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zm1 9.4V8h-2v6.6l4.2 2.5 1-1.7z"/></svg>']];
    return {
        klasse: 'uhr-app',
        html: `<div style="flex:1;display:flex;flex-direction:column;min-height:0">${inhalt}</div>
            <div class="tabs">${tabs.map(([k, l, ic]) => `<div class="tab ${k === tab ? 'an' : ''}" data-act="uhrTab" data-arg="${k}">${ic}<span>${l}</span></div>`).join('')}</div>`,
        nachher(el) {
            if (tab === 'wecker') return;
            const t = setInterval(() => {
                const a = el.querySelector('#uhr-anzeige');
                if (!a || aktuelleAnsicht !== 'uhr') return clearInterval(t);
                a.textContent = tab === 'stoppuhr' ? zeitMs(stoppZeit(), true) : hms(timerRest());
            }, 50);
        },
    };
};

ANSICHTEN.weckerForm = (p) => {
    const w = p.index !== undefined ? weckerListe()[p.index] : { h: S.status.uhr.h, m: S.status.uhr.m, name: 'Wecker', taeglich: false };
    return {
        html: `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck">Abbrechen</button><span class="titel">${p.index !== undefined ? 'Wecker bearbeiten' : 'Wecker hinzufügen'}</span><button class="link" data-act="weckerSpeichern" style="font-weight:600">Sichern</button></div></div>
            <div class="inhalt" style="padding-top:1em">
                <input type="time" id="w-zeit" class="w-zeit-eingabe" value="${zwei(w.h)}:${zwei(w.m)}">
                <div class="gruppe">
                    <div class="reihe"><div class="label">Bezeichnung</div><input id="w-name" class="feld-rechts" maxlength="30" value="${esc(w.name || 'Wecker')}"></div>
                    <div class="reihe" data-act="weckerTaeglich"><div class="label">Täglich wiederholen</div><div class="schalter ${w.taeglich ? 'an' : ''}" id="w-taeglich"></div></div>
                </div>
                ${p.index !== undefined ? `<div class="gruppe"><div class="reihe rot" data-act="weckerLoeschen" data-arg="${p.index}">Wecker löschen</div></div>` : ''}
            </div>`,
    };
};

ANSICHTEN.weckerKlingelt = (p) => ({
    klasse: 'sperre transparent', weiss: true, unscharf: true,
    html: `<div class="datum" style="margin-top:5em">${esc(p.name || 'Wecker')}</div><div class="uhr">${esc(p.zeit || uhrText())}</div>
        <div style="margin-top:auto;margin-bottom:5em;width:80%"><button class="knopf" data-act="weckerStopp" style="background:rgba(255,255,255,0.25)">Stopp</button></div>`,
});

async function weckerSichern(l) {
    const [ok, neu] = await server('wecker', l);
    if (!ok) return hinweis('Wecker', 'Speichern nicht möglich.');
    S.geraet.einstellungen.wecker = liste(neu);
}

Object.assign(aktionen, {
    uhrTab(t) { aktuell().p.tab = t; neuZeichnen(); },
    weckerNeu() { oeffne('weckerForm', {}); },
    weckerBearbeiten(i) { oeffne('weckerForm', { index: Number(i) }); },
    async weckerSchalter(i) {
        const l = weckerListe().map((w) => ({ ...w })); const w = l[Number(i)]; if (!w) return;
        w.an = !w.an; await weckerSichern(l); neuZeichnen();
    },
    weckerTaeglich() { $('#w-taeglich').classList.toggle('an'); },
    async weckerSpeichern() {
        const p = aktuell().p; const [h, m] = ($('#w-zeit').value || '07:00').split(':').map(Number);
        const w = { h, m, an: true, name: $('#w-name').value.trim() || 'Wecker', taeglich: $('#w-taeglich').classList.contains('an') };
        const l = weckerListe().map((x) => ({ ...x }));
        if (p.index !== undefined) l[p.index] = w; else { if (l.length >= 10) return hinweis('Wecker', 'Maximal 10 Wecker.'); l.push(w); }
        l.sort((a, b) => a.h * 60 + a.m - (b.h * 60 + b.m));
        await weckerSichern(l); zurueck();
    },
    async weckerLoeschen(i) {
        const l = weckerListe().filter((_, x) => x !== Number(i));
        await weckerSichern(l); zurueck();
    },
    weckerStopp() {
        post('weckerStopp'); S.weckerKlingelt = null;
        if (aktuelleAnsicht === 'weckerKlingelt') { S.stapel.pop(); if (!S.stapel.length) S.stapel = [{ name: 'sperre', p: {} }]; rendern('zurueck'); }
    },
    stoppStart() {
        const st = UHR.stopp;
        if (st.laeuft) { st.vorher += Date.now() - st.start; st.laeuft = false; } else { st.start = Date.now(); st.laeuft = true; }
        neuZeichnen();
    },
    stoppRunde() {
        const st = UHR.stopp;
        if (st.laeuft) { const gesamt = stoppZeit(); const bisher = st.runden.reduce((a, b) => a + b, 0); st.runden.unshift(gesamt - bisher); } else Object.assign(st, { vorher: 0, runden: [] });
        neuZeichnen();
    },
    timerStart() {
        const v = (id, max) => Math.max(0, Math.min(max, Number(($(`#${id}`) || {}).value) || 0));
        const s = v('t-h', 23) * 3600 + v('t-m', 59) * 60 + v('t-s', 59);
        if (s > 0) timerLos(s * 1000);
    },
    timerSchnell(s) { timerLos(Number(s) * 1000); },
    timerPause() {
        const t = UHR.timer;
        if (t.laeuft) { t.rest = timerRest(); t.laeuft = false; clearTimeout(t.takt); } else timerLos(t.rest, true);
        neuZeichnen();
    },
    timerAbbrechen() { clearTimeout(UHR.timer.takt); Object.assign(UHR.timer, { laeuft: false, rest: 0 }); neuZeichnen(); },
});

function timerLos(ms, fortsetzen) {
    const t = UHR.timer; clearTimeout(t.takt);
    Object.assign(t, { laeuft: true, ende: Date.now() + ms, rest: ms, dauer: fortsetzen ? t.dauer : ms });
    t.takt = setTimeout(() => {
        Object.assign(t, { laeuft: false, rest: 0 });
        if (!E().lautlos) { klingelnStart('timer', 5, 0.7); setTimeout(() => klingelnStop('timer'), 6000); }
        mitteilung({ app: 'uhr', titel: 'Timer', text: 'Der Timer ist abgelaufen.', dauer: 8000, stumm: E().lautlos });
        if (aktuelleAnsicht === 'uhr' && S.offen) neuZeichnen();
    }, ms);
    if (aktuelleAnsicht === 'uhr') neuZeichnen();
}

// Wecker vom Client (client/apps.lua)
handler.wecker = (d) => {
    S.weckerKlingelt = { name: d.name, zeit: d.zeit };
    if (S.offen) { oeffne('weckerKlingelt', S.weckerKlingelt, 'auf'); return; }
    S.weckerBanner = mitteilung({ app: 'uhr', titel: d.name || 'Wecker', text: `${esc(d.zeit)}<br><span class="taste-hinweis">M</span>Handy nehmen zum Ausschalten`, dauer: 35000, anruf: true });
};
handler.weckerAus = () => {
    S.weckerKlingelt = null;
    if (S.weckerBanner) { S.weckerBanner.weg(); S.weckerBanner = null; }
    if (aktuelleAnsicht === 'weckerKlingelt') aktionen.weckerStopp();
};
const oeffnenOhneWecker = handler.oeffnen;
handler.oeffnen = (d) => {
    oeffnenOhneWecker(d);
    if (S.weckerBanner) { S.weckerBanner.weg(); S.weckerBanner = null; }
    if (S.weckerKlingelt) oeffne('weckerKlingelt', S.weckerKlingelt, '');
};
