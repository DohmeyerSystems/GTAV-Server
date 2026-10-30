// Crew-App im Tablet: Übersicht, Mitglieder, Gebiete, Kasse, Ansagen. Daten und Rechte: ds_gangs (Export TabletApi, Brücke „crew“).
'use strict';

const C = { d: null, tab: 'start', filter: 'einfluss', fehler: null };
const crew = async (name, daten = {}) => post('crew', { name, daten });
const crewCall = async (name, ...args) => { const r = await crew('call', { name, args }); return Array.isArray(r) ? r : [false]; };
const zahl0 = (v) => Math.round(Number(v) || 0);

function zeitRel(t) {
    const s = Math.max(0, Date.now() / 1000 - Number(t || 0));
    if (s < 60) return 'gerade eben';
    if (s < 3600) return `vor ${Math.floor(s / 60)} Min.`;
    if (s < 86400) return `vor ${Math.floor(s / 3600)} Std.`;
    const d = Math.floor(s / 86400);
    return d === 1 ? 'gestern' : `vor ${d} Tagen`;
}

const CREW_TABS = [
    ['start', 'Übersicht', '#8e8e93', '<path d="M12 3l9 7.5-1.3 1.5L18 10.6V20h-5v-5h-2v5H6v-9.4L4.3 12 3 10.5z"/>'],
    ['leute', 'Mitglieder', '#5856d6', '<path d="M9 4a3.5 3.5 0 1 1 0 7 3.5 3.5 0 0 1 0-7zm-7 16c.6-4 3.4-6 7-6s6.4 2 7 6zm15-9a3 3 0 1 1 0-6 3 3 0 0 1 0 6zm1.5 2.2c2.3.4 3.9 2.3 4.4 5.8h-4.7c-.3-2.2-1.1-4.2-2.4-5.6z"/>'],
    ['gebiete', 'Gebiete', '#34c759', '<path d="M3 6.5 9 4l6 2.5L21 4v13.5L15 20l-6-2.5L3 20zm6-.3v11.1l6 2.5V8.7z"/>'],
    ['kasse', 'Kasse', '#ff9500', '<path d="M3 6h18v13H3zm0 3v2h18V9zm13 5.5a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3z"/>'],
    ['ansagen', 'Ansagen', '#ff3b30', '<path d="M3 10v4a1 1 0 0 0 1 1h2l7 5V4L6 9H4a1 1 0 0 0-1 1zm13.5-2.5v9a5 5 0 0 0 0-9z"/>'],
];

async function crewLaden() {
    const r = await crew('neu');
    if (Array.isArray(r) && r[0]) { C.d = r[1]; C.fehler = null; return true; }
    C.fehler = (Array.isArray(r) && r[1]) || 'Keine Verbindung.';
    return false;
}

const balken = (wert, schwelle) => `<div class="crew-balken"><span style="width:${Math.min(100, Math.max(0, wert))}%"></span>${schwelle ? `<i style="left:${schwelle}%"></i>` : ''}</div>`;

function crewAnsicht() {
    if (!C.d) return { html: `<div class="inhalt"><div class="leer"><b>Crew</b>${esc(C.fehler || 'Lädt …')}</div></div>` };
    const d = C.d; const g = d.gang || {};
    const zahlen = { leute: liste(d.mitglieder).length, gebiete: liste(d.gebiete).filter((x) => x.unser).length, ansagen: liste(d.ansagen).length };
    const nav = CREW_TABS.map(([k, l, farbe, pfad]) => `<button class="nav ${C.tab === k ? 'an' : ''}" data-act="crewTab" data-arg="${k}"><span class="ico-k" style="background:${farbe}">${SVG(pfad)}</span>${esc(l)}${zahlen[k] ? `<span class="zahl">${zahlen[k]}</span>` : ''}</button>`).join('');
    const t = CREW_TABS.find((x) => x[0] === C.tab) || CREW_TABS[0];
    return {
        html: `<div class="seitenleiste"><div class="crew-kopf"><span class="crew-emblem" style="background:${esc(g.hex || '#ff7a45')}">${SVG('<path d="M12 2 4 5v6c0 5 3.4 9.4 8 11 4.6-1.6 8-6 8-11V5z"/>')}</span>
                <div><h1 style="margin:0;font-size:1.6em">${esc(g.label || 'Crew')}</h1><small>${g.kuerzel ? `[${esc(g.kuerzel)}] · ` : ''}${esc(d.rangName || '')}</small></div></div>
            <div class="gruppe-fuss" style="margin:0 0.4em 0.8em">${d.online || 0} von ${liste(d.mitglieder).length} online</div>${nav}</div>
        <div class="inhalt"><div class="kopf"><h1>${esc(t[1])}</h1><div class="rechts"><button class="link" data-act="crewNeu">Aktualisieren</button></div></div>${(CREW_VIEWS[C.tab] || CREW_VIEWS.start)()}</div>`,
        nachher: CREW_NACHHER[C.tab],
    };
}

const CREW_VIEWS = {};
const CREW_NACHHER = {};

CREW_VIEWS.start = () => {
    const d = C.d; const k = d.kasse || {};
    const gebiete = liste(d.gebiete);
    const top = gebiete.filter((x) => x.eigen > 0).slice(0, 6);
    const ansage = liste(d.ansagen)[0];
    return `<div class="kacheln vier"><div class="kachel"><small>Mitglieder</small><b>${liste(d.mitglieder).length}<span class="crew-klein"> / ${d.maxMitglieder}</span></b></div>
            <div class="kachel"><small>Gebiete</small><b>${gebiete.filter((x) => x.unser).length}</b></div>
            <div class="kachel"><small>Bargeld</small><b>${S.e.streamer ? '••••' : geld(k.bar)}</b></div>
            <div class="kachel"><small>Schwarzgeld</small><b>${S.e.streamer ? '••••' : geld(k.schwarz)}</b></div></div>
        <div class="gruppe-titel">Stärkster Einfluss</div>
        <div class="gruppe">${top.map((x) => `<div class="reihe"><div class="label">${esc(x.teil)}${x.unser ? ' <span class="chip gruen">Euer Gebiet</span>' : ''}</div><div style="width:40%">${balken(x.eigen, d.besitzAb)}</div><span class="wert betrag">${zahl0(x.eigen)} %</span></div>`).join('')
            || '<div class="reihe"><div class="label" style="color:var(--text2)">Noch kein Einfluss. Er wächst durch Präsenz, Verkäufe und Tags und verfällt, wenn ihr euch nicht blicken lasst.</div></div>'}</div>
        <div class="gruppe-titel">Letzte Ansage</div>
        <div class="gruppe">${ansage ? `<div class="reihe"><div class="label"><div class="dt-text">${esc(ansage.text)}</div><small>${esc(ansage.name)} · ${esc(zeitRel(ansage.zeit))}</small></div></div>` : '<div class="reihe"><div class="label" style="color:var(--text2)">Noch keine Ansage.</div></div>'}</div>
        <div class="gruppe-titel">Versteck</div>
        <div class="gruppe">${d.versteck ? `<div class="reihe"><div class="label">Lager und Kasse sind im Versteck.</div><button class="link" data-act="crewNavi" data-arg="${d.versteck.x}|${d.versteck.y}|Versteck">Navi</button></div>`
            : '<div class="reihe"><div class="label" style="color:var(--text2)">Ihr habt noch kein Versteck. Sucht euch einen Ort und sprecht das Team an.</div></div>'}</div>`;
};

CREW_VIEWS.leute = () => {
    const d = C.d;
    const raenge = liste(d.raenge);
    const offen = liste(d.einladungenOffen);
    return `<div class="gruppe">${liste(d.mitglieder).map((x) => {
        const ich = x.citizenid === d.ich;
        const rang = d.boss && !ich
            ? `<select class="feld" data-crew-rang="${esc(x.citizenid)}" style="width:auto;text-align:right">${raenge.map((r) => `<option value="${r.rang}" ${r.rang === x.rang ? 'selected' : ''}>${esc(r.name)}</option>`).join('')}</select>`
            : `<span class="wert">${esc(x.rangName)}</span>`;
        return `<div class="reihe"><span class="dt-punkt ${x.online ? 'dt-gruen' : ''}" style="${x.online ? '' : 'background:var(--text3)'}"></span><div class="label">${esc(x.name)}${ich ? ' <span class="chip">du</span>' : ''}<small>${x.online ? 'online' : 'offline'}</small></div>
            ${rang}${d.verwalten && !ich && x.rang < d.rang ? `<button class="link" style="color:var(--rot)" data-act="crewRaus" data-arg="${esc(x.citizenid)}|${esc(x.name)}">Rauswerfen</button>` : ''}</div>`;
    }).join('')}</div>
        ${d.verwalten ? `<div class="gruppe-titel">Jemanden einladen</div>
            <div class="gruppe"><div class="reihe"><div class="label">Person neben dir<small>bis ${String(d.einladenAbstand || 3).replace('.', ',')} m; die Einladung landet in der Crew-App ihres Handys</small></div><button class="knopf" data-act="crewEinladenNah">Einladen</button></div>
                <div class="reihe"><input class="feld" id="crew-nr" type="tel" maxlength="20" placeholder="Per Handynummer (Person muss ihr Handy dabeihaben)"><button class="knopf" data-act="crewEinladenNr">Einladen</button></div></div>
            ${offen.length ? `<div class="gruppe-titel">Offene Einladungen (${offen.length})</div><div class="gruppe">${offen.map((e) => `<div class="reihe"><div class="label">${esc(e.name)}<small>von ${esc(e.von)} · ${esc(zeitRel(e.zeit))}</small></div><button class="link" data-act="crewZurueck" data-arg="${esc(e.citizenid)}">Zurückziehen</button></div>`).join('')}</div>` : ''}`
            : `<div class="gruppe-fuss">Einladen und Rauswerfen können nur ${esc(d.verwaltenAb)} und Boss.</div>`}
        <div class="gruppe-titel">Gang verlassen</div>
        <div class="gruppe"><div class="reihe"><div class="label"><small>${d.boss ? 'Als Boss musst du zuerst den Posten übergeben (Rang eines Mitglieds auf „Boss“ setzen).' : 'Zurück kommst du nur mit einer neuen Einladung.'}</small></div>
            <button class="knopf rot" data-act="crewAustreten" ${d.boss ? 'disabled' : ''}>Gang verlassen</button></div></div>`;
};
CREW_NACHHER.leute = (f) => f.querySelectorAll('[data-crew-rang]').forEach((s) => s.addEventListener('change', () => aktionen.crewRang(s)));

CREW_VIEWS.gebiete = () => {
    const d = C.d;
    let l = liste(d.gebiete);
    if (C.filter === 'einfluss') l = l.filter((x) => x.eigen > 0 || x.unser);
    if (C.filter === 'besetzt') l = l.filter((x) => x.besitzer);
    return `<div class="reihe ws-segment" style="padding:0;margin-bottom:0.6em">${[['einfluss', 'Mit Einfluss'], ['besetzt', 'Besetzt'], ['alle', 'Alle']].map(([k, t]) => `<button class="${C.filter === k ? 'an' : ''}" data-act="crewFilter" data-arg="${k}">${t}</button>`).join('')}</div>
        <div class="gruppe">${l.map((x) => `<div class="reihe"><div class="label">${esc(x.teil)}<small>${x.unser ? 'Euer Gebiet' : x.besitzer ? `<span class="crew-farbe" style="background:${esc(x.hex)}"></span>${esc(x.besitzer)}` : 'frei'}</small></div>
            <div style="width:34%">${balken(x.eigen, d.besitzAb)}</div><span class="wert betrag" style="min-width:3em">${zahl0(x.eigen)} %</span>
            ${x.x ? `<button class="link" data-act="crewNavi" data-arg="${x.x}|${x.y}|${esc(x.teil)}">Navi</button>` : ''}</div>`).join('')
            || `<div class="leer">${C.filter === 'einfluss' ? 'Noch nirgends Einfluss.' : 'Keine Gebiete.'}</div>`}</div>
        <div class="gruppe-fuss">Ein Gebiet gehört euch ab ${d.besitzAb} % Einfluss, wenn ihr dort am stärksten seid (Strich im Balken).</div>`;
};

CREW_VIEWS.kasse = () => {
    const d = C.d; const k = d.kasse || {};
    const b = liste(k.buchungen);
    return `<div class="kacheln"><div class="kachel"><small>Bargeld</small><b>${S.e.streamer ? '••••' : geld(k.bar)}</b></div><div class="kachel"><small>Schwarzgeld</small><b>${S.e.streamer ? '••••' : geld(k.schwarz)}</b></div></div>
        <div class="gruppe-fuss">Ein- und Auszahlen nur vor Ort im Versteck. Auszahlen ab Rang „${esc(d.auszahlenAb || '')}“.
            ${d.versteck ? `<button class="link" data-act="crewNavi" data-arg="${d.versteck.x}|${d.versteck.y}|Versteck">Navi zum Versteck</button>` : ''}</div>
        <div class="gruppe-titel">Buchungen (${b.length})</div>
        <div class="gruppe">${b.map((x) => `<div class="reihe"><div class="label">${esc(x.name)}<small>${esc(zeitRel(x.zeit))} · ${x.waehrung === 'bar' ? 'Bargeld' : 'Schwarzgeld'}</small></div>
            <span class="betrag ${x.art === 'ein' ? 'dt-gruen' : 'dt-rot'}">${x.art === 'ein' ? '+' : '−'} ${geld(x.betrag)}</span></div>`).join('') || '<div class="leer">Noch keine Buchungen.</div>'}</div>`;
};

CREW_VIEWS.ansagen = () => {
    const d = C.d;
    return `${d.verwalten ? `<div class="gruppe"><div class="reihe"><textarea class="feld" id="crew-ansage" maxlength="300" placeholder="Neue Ansage, z. B. Treffen heute 21 Uhr im Versteck." style="min-height:4em"></textarea></div>
            <div class="reihe"><div class="label"><small>Alle Mitglieder sehen sie hier; wer online ist, bekommt eine Mitteilung aufs Handy.</small></div><button class="knopf" data-act="crewAnsage">Senden</button></div></div>` : ''}
        <div class="gruppe-titel">Ansagen</div>
        <div class="gruppe">${liste(d.ansagen).map((a) => `<div class="reihe"><div class="label"><div class="dt-text">${esc(a.text)}</div><small>${esc(a.name)} · ${esc(zeitRel(a.zeit))}</small></div>
            ${d.verwalten ? `<button class="link" style="color:var(--rot)" data-act="crewAnsageWeg" data-arg="${a.id}">Löschen</button>` : ''}</div>`).join('') || '<div class="leer">Noch keine Ansagen.</div>'}</div>`;
};

async function crewAusfuehren(name, args, erfolg) {
    const [ok, msg] = await crewCall(name, ...args);
    if (!ok) { hinweis('Nicht möglich', msg || 'Bitte erneut versuchen.'); return false; }
    if (erfolg) banner(S.app, erfolg, '');
    await crewLaden(); neuZeichnen();
    return true;
}

Object.assign(aktionen, {
    crewTab(t) { C.tab = t; neuZeichnen(); },
    crewFilter(f) { C.filter = f; neuZeichnen(); },
    async crewNeu() { if (await crewLaden()) { neuZeichnen(); banner(S.app, 'Aktualisiert', ''); } },
    crewNavi(arg) { const [x, y, name] = String(arg).split('|'); crew('wegpunkt', { x, y, name }); },
    async crewRaus(arg) {
        const [cid, name] = String(arg).split('|');
        if (!(await dtFrage(`${name} rauswerfen?`, 'Die Person verliert sofort den Zugang zu Lager, Kasse und Crew-App.', 'Rauswerfen', true))) return;
        crewAusfuehren('rauswerfen', [cid], 'Rausgeworfen');
    },
    crewZurueck(cid) { crewAusfuehren('einladungZurueck', [cid], 'Einladung zurückgezogen'); },
    async crewEinladenNah() {
        const r = await crew('nachbar');
        if (!Array.isArray(r) || !r[0]) return hinweis('Niemand da', 'Niemand steht direkt neben dir.');
        if (!(await dtFrage('Einladen?', `Die Person ${Number(r[2] || 0).toFixed(1).replace('.', ',')} m neben dir bekommt eine Einladung in ihre Crew-App.`, 'Einladen'))) return;
        crewAusfuehren('einladen', ['nah', r[1]], 'Einladung gesendet');
    },
    crewEinladenNr() {
        const nr = $('#crew-nr').value.trim();
        if (!nr) return hinweis('Nummer fehlt', 'Bitte eine Handynummer eingeben.');
        crewAusfuehren('einladen', ['nummer', nr], 'Einladung gesendet');
    },
    async crewAustreten() {
        if (!(await dtFrage('Gang verlassen?', 'Zurück kommst du nur mit einer neuen Einladung.', 'Verlassen', true))) return;
        const [ok, msg] = await crewCall('austreten');
        if (!ok) return hinweis('Nicht möglich', msg || '');
        heim();
    },
    async crewAnsage() {
        const text = $('#crew-ansage').value.trim();
        if (text.length < 3) return hinweis('Text fehlt', 'Bitte mindestens 3 Zeichen.');
        crewAusfuehren('ansage', [text], 'Ansage gesendet');
    },
    async crewAnsageWeg(id) {
        if (!(await dtFrage('Ansage löschen?', 'Die Ansage verschwindet für alle.', 'Löschen', true))) return;
        crewAusfuehren('ansageLoeschen', [Number(id)]);
    },
    async crewRang(sel) {
        const neu = Number(sel.value);
        const raenge = liste(C.d.raenge);
        const r = raenge.find((x) => x.rang === neu) || {};
        const boss = neu === Math.max(...raenge.map((x) => x.rang));
        const ja = await dtFrage(boss ? 'Boss übergeben?' : `Rang auf „${r.name}“ setzen?`, boss ? 'Du wirst Rechte Hand und kannst das nicht selbst rückgängig machen.' : 'Der Rang ändert sich sofort.', boss ? 'Übergeben' : 'Setzen', boss);
        if (!ja) return neuZeichnen();
        if (!(await crewAusfuehren('rang', [sel.dataset.crewRang, neu], 'Rang geändert'))) neuZeichnen();
    },
});

function crewApp(a) {
    return {
        name: a.name, klasse: `t-${a.icon}`, icon: JOB_ICON[a.icon] || JOB_ICON.crew,
        badge: () => 0,
        async start() { C.d = null; C.tab = 'start'; await crewLaden(); },
        ansicht: crewAnsicht,
    };
}
