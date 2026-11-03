// Notfallversorgung – Oberfläche: Menü am Patienten, Patientenansicht, Minispiele, Defibrillator.
// Der Server kennt den echten Zustand; hier wird nur angezeigt, gemessen und weitergegeben.
'use strict';

const $ = (s, r = document) => r.querySelector(s);
const esc = (t) => String(t ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_medical';
const post = (name, data = {}) => fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data) })
    .then((r) => r.json()).catch(() => null);

const ZONEN = { kopf: 'Kopf', brust: 'Brust', bauch: 'Bauch', arm_l: 'Linker Arm', arm_r: 'Rechter Arm', bein_l: 'Linkes Bein', bein_r: 'Rechtes Bein' };
const ARTEN = { prellung: 'Prellung', schnitt: 'Schnittwunde', schuss: 'Schusswunde', bruch: 'Knochenbruch', verbrennung: 'Verbrennung' };
const STUFE = ['Unauffällig', 'Leicht', 'Schwer', 'Kritisch'];

const ICON = {
    puls: '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M3 12h4l2-5 4 10 2-5h6"/></svg>',
    atmung: '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M12 4v8M12 12c-2 0-6 1-7 6-.4 2 1 3 3 2l4-3M12 12c2 0 6 1 7 6 .4 2-1 3-3 2l-4-3"/></svg>',
    blutung: '<svg class="ico" viewBox="0 0 24 24" fill="currentColor"><path d="M12 3s6 7 6 11a6 6 0 0 1-12 0c0-4 6-11 6-11z"/></svg>',
    hdm: '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z"/><path d="M9 11h6M12 8v6"/></svg>',
    defi: '<svg class="ico" viewBox="0 0 24 24" fill="currentColor"><path d="M13 2L4 14h7l-1 8 9-12h-7z"/></svg>',
    adrenalin: '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M18 2l4 4M17 7l3-3M19 9l-9 9-4 1 1-4 9-9zM11 9l4 4"/></svg>',
    infusion: '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M8 2h8v9a4 4 0 0 1-8 0zM12 15v7M8 7h8"/></svg>',
    untersuchen: '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><circle cx="11" cy="11" r="6"/><path d="M20 20l-4.5-4.5"/></svg>',
    aufhelfen: '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M7 11V8a2 2 0 0 1 4 0v3M11 10V6a2 2 0 0 1 4 0v5M15 9a2 2 0 0 1 4 0v4a7 7 0 0 1-7 7h-1a6 6 0 0 1-5-3l-2-4a1.8 1.8 0 0 1 3-2l1 1"/></svg>',
    tragen: '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><circle cx="12" cy="5" r="2"/><path d="M5 11h14M12 11v5l-3 5M12 16l3 5"/></svg>',
    sack: '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round"><rect x="6" y="3" width="12" height="18" rx="5"/><path d="M12 6v12"/></svg>',
    behandeln: '<svg class="ico" viewBox="0 0 24 24" fill="currentColor"><path d="M9 3h6v6h6v6h-6v6H9v-6H3V9h6z"/></svg>',
};

let MODUS = null; // 'menu' | 'ansicht' | 'spiel' | 'defi'

// ------------------------------------------------------------------ Töne (Piepen, Defi)
let AC = null;
function ton(f, d = 0.08, vol = 0.12, typ = 'sine') {
    if (!AC) AC = new (window.AudioContext || window.webkitAudioContext)();
    if (AC.state === 'suspended') AC.resume();
    const o = AC.createOscillator(); const g = AC.createGain(); const t = AC.currentTime + 0.01;
    o.type = typ; o.frequency.value = f; g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(vol, t + 0.01); g.gain.exponentialRampToValueAtTime(0.0001, t + d);
    o.connect(g); g.connect(AC.destination); o.start(t); o.stop(t + d + 0.05);
}

// ------------------------------------------------------------------ Menü am Patienten
const MENU = { eintraege: [], an: 0 };
function menuZeichnen() {
    const el = $('#menu');
    el.innerHTML = `<div class="kopf"><span class="taste">E</span></div><div><div class="titel">${esc(MENU.name)}</div><ul>${MENU.eintraege.map((e, i) =>
        `<li class="${i === MENU.an ? 'an' : ''} ${e.aus ? 'gesperrt' : ''}" data-i="${i}">${ICON[e.icon] || ''}<span>${esc(e.label)}</span>${e.hinweis ? `<small>${esc(e.hinweis)}</small>` : ''}</li>`).join('')}</ul></div>`;
    // Hover nur markieren, nicht neu zeichnen: neue Elemente zwischen Drücken und Loslassen schlucken den Klick
    el.querySelectorAll('li').forEach((li) => {
        li.addEventListener('mouseenter', () => { MENU.an = Number(li.dataset.i); menuMarkieren(); });
        li.addEventListener('click', () => menuWaehlen(Number(li.dataset.i)));
    });
}
function menuMarkieren() { $('#menu').querySelectorAll('li').forEach((li) => li.classList.toggle('an', Number(li.dataset.i) === MENU.an)); }
function menuWaehlen(i) {
    const e = MENU.eintraege[i]; if (!e || e.aus) return;
    post('menuWahl', { id: e.id });
}

// ------------------------------------------------------------------ Patientenansicht
const A = { info: null, pos: {} };
function stufeVon(z) { if (!z) return 0; return Math.min(3, z.stufe || 0); }

function markenZeichnen() {
    const info = A.info; if (!info) return;
    const marken = $('#marken'); const svg = $('#linien');
    let html = ''; let linien = '';
    for (const zone of Object.keys(ZONEN)) {
        const p = A.pos[zone]; if (!p) continue;
        const z = (info.zonen || {})[zone]; const s = stufeVon(z);
        const links = p[0] < 0.5;
        const x = p[0] * innerWidth; const y = p[1] * innerHeight;
        const lx = x + (links ? -1 : 1) * innerWidth * 0.09;
        const farbe = s === 3 ? '#ff453a' : s === 2 ? '#ff9f0a' : s === 1 ? '#ffd60a' : 'rgba(200,205,215,0.55)';
        linien += `<line x1="${x}" y1="${y}" x2="${lx}" y2="${y}" stroke="${farbe}" stroke-opacity="0.75"/><circle cx="${x}" cy="${y}" r="5" stroke="${farbe}"/>`;
        html += `<div class="marke ${links ? 'links' : ''} s${s} ${z && z.blutet ? 'blutet' : ''}" style="left:${lx}px;top:${y}px"><i></i>${esc(ZONEN[zone])}<small>${z && z.blutet ? 'blutet' : STUFE[s]}</small></div>`;
    }
    marken.innerHTML = html; svg.innerHTML = linien;
}

function passendeBehandlungen(v) {
    const l = [];
    for (const b of A.info.behandlungen || []) {
        if (b.global || !b.arten) continue;
        const max = b.arten[v.art];
        if (max && v.stufe <= max) l.push(b);
    }
    return l;
}

function listeZeichnen() {
    const info = A.info; const el = $('#liste');
    if (!info.verletzungen) { el.innerHTML = ''; return; }
    const offen = info.verletzungen.filter((v) => !v.versorgt || v.blutet).sort((a, b) => (b.blutet - a.blutet) || (b.stufe - a.stufe));
    if (!offen.length) { el.innerHTML = '<h2>Zu versorgen</h2><div class="leer">Keine unversorgten Verletzungen.</div>'; return; }
    el.innerHTML = '<h2>Zu versorgen</h2>' + offen.map((v) => {
        const beh = passendeBehandlungen(v);
        const knopf = v.blutet
            ? `<button class="knopf rot" data-act="blutung">${ICON.blutung} Blutung stillen</button>`
            : klinikKnopf(v) || (beh.length ? `<button class="knopf" data-act="behandeln" data-zone="${v.zone}" data-index="${v.index}" data-beh="${esc((beh.find((b) => b.vorhanden > 0) || beh[0]).key)}" ${beh.some((b) => b.vorhanden > 0) ? '' : 'disabled'}>${ICON.behandeln} Versorgen</button>`
                : '<button class="knopf leise" disabled>Nur im Krankenhaus</button>');
        return `<div class="karte s${v.stufe}"><div class="oben"><span>${esc(ZONEN[v.zone] || v.zone)}</span><span class="stufe s${v.stufe}">${STUFE[v.stufe]}</span></div>
            <h3>${esc(ARTEN[v.art] || v.art)}</h3>
            <div class="zusatz">${v.blutet ? '<span class="chip rot">blutet</span>' : ''}${v.versorgt ? '<span class="chip gruen">versorgt</span>' : ''}${v.gips ? `<span class="chip">${esc(v.gips)}</span>` : ''}</div>
            ${beh.length ? `<div class="mittel">${beh.slice(0, 3).map((b) => `<div class="${b.vorhanden > 0 ? '' : 'fehlt'}"><span>${esc(b.label)}</span><b>${esc(b.itemLabel)} · ${b.vorhanden}</b></div>`).join('')}</div>` : ''}
            ${knopf}</div>`;
    }).join('');
}

// Klinik: OP / Gips am Behandlungsplatz (Knopf direkt an der Verletzung)
function klinikKnopf(v) {
    const i = A.info; const k = i.klinik; const kann = (i.platz && i.platz.kann) || {};
    if (!k) return '';
    const d = `data-zone="${v.zone}" data-index="${v.index}"`;
    if ((v.art === 'schuss' || (v.art === 'schnitt' && v.stufe >= 2)) && !v.versorgt) {
        if (kann.op && k.rechte.op) return `<button class="knopf" data-act="k_opdirekt" data-art="op" ${d}>${ICON.op || ''} Operieren</button>`;
        return `<button class="knopf leise" disabled>OP-Tisch nötig${v.projektil ? ' · Projektil sichtbar' : ''}</button>`;
    }
    if (v.art === 'bruch' && v.stufe >= 2 && v.gips !== 'gips') {
        if (!v.geroentgt) return '<button class="knopf leise" disabled>Erst röntgen</button>';
        if (kann.gips && k.rechte.gips) return `<button class="knopf" data-act="k_opdirekt" data-art="gips" ${d}>${ICON.roentgen || ''} Reponieren und gipsen</button>`;
        return '<button class="knopf leise" disabled>Gips im Schockraum/OP</button>';
    }
    return '';
}
function befundText(b, art) {
    if (!b) return '<span>nicht geprüft</span>';
    const min = Math.max(0, Math.round((Date.now() / 1000 - b.zeit) / 60));
    if (art === 'puls') return `<b>${b.wert > 0 ? `${b.wert}/min` : 'kein Puls'}</b> · ${esc(b.ort)} · vor ${min} min`;
    return `<b>${esc({ normal: 'normal', flach: 'flach', keine: 'keine Atmung' }[b.wert] || b.wert)}</b> · vor ${min} min`;
}

function klinikBefunde(info) {
    if (!info.klinik) return '';
    const v = info.vital || {}; const k = info.klinik.rechte || {};
    let h = `<div>Blutgruppe: ${info.blutgruppe ? `<b>${esc(info.blutgruppe)}</b>` : '<span>unbekannt</span>'}</div>`;
    if (info.platz && (k.ultraschall || k.transfusion)) h += `<div>Monitor: <b>HF ${v.hf || '–'}</b> · SpO₂ ${v.spo2 || '–'} % · RR ${v.sys ? `${v.sys}/${v.dia}` : '–'}</div>`;
    if (info.transfusion) h += `<div>Transfusion: <b>${esc(info.transfusion.gruppe)}</b> · noch ${info.transfusion.rest} s</div>`;
    return h;
}
function klinikAktionen(info, b) {
    const k = info.klinik; if (!k) return '';
    const r = k.rechte; const m = k.material; const kann = (info.platz && info.platz.kann) || {};
    return [
        r.blutgruppe && !info.blutgruppe ? b('k_blutgruppe', 'Blutgruppe', 'blut', m.test > 0) : '',
        r.transfusion ? b('k_transfusion', 'Blutkonserve', 'beutel', (m.konserven || []).length > 0 && !info.transfusion) : '',
        r.ultraschall ? b('k_ultraschall', 'Ultraschall', 'schall', kann.ultraschall || m.ultraschall > 0) : '',
        r.roentgen && kann.roentgen ? b('k_roentgen', 'Röntgen', 'roentgen', true) : '',
    ].join('');
}
function leisteZeichnen() {
    const info = A.info; const r = info.rechte || {}; const m = info.material || {};
    const anzahl = Object.values(info.zonen || {}).reduce((n, z) => n + (z.anzahl || 0), 0);
    const puls = info.befunde && info.befunde.puls; const atm = info.befunde && info.befunde.atmung;
    let titel = info.tot ? 'Tod feststellbar' : info.ansprechbar ? 'Patient ansprechbar' : 'Patient bewusstlos';
    let tipp;
    if (info.tot) tipp = 'Reanimation ohne Erfolg: Tod feststellen (Leichensack).';
    else if (info.blutet) tipp = 'Zuerst die Blutung stillen, sonst kommt der Kreislauf nicht zurück.';
    else if (!puls || !atm) tipp = 'Puls und Atmung prüfen.';
    else if (puls.wert === 0) tipp = 'Kein Puls: Herzdruckmassage, Defibrillator anschließen, Adrenalin. Ursachen behandeln.';
    else if (info.ansprechbar) tipp = 'Patient kommt zu sich: aufhelfen oder auf die Trage.';
    else tipp = 'Kreislauf stabilisieren: Volumen (Infusion), weiter beobachten.';
    const b = (id, label, icon, ok, wichtig) => `<button class="aktion ${wichtig ? 'wichtig' : ''}" data-act="${id}" ${ok ? '' : 'disabled'}>${ICON[icon]}${esc(label)}</button>`;
    $('#leiste').innerHTML = `<div class="status"><h1>${esc(titel)}</h1>
            <div class="unter">${esc(info.name)} · ${info.blutet ? '<b>Starke Blutung</b> · ' : ''}${anzahl} Verletzung${anzahl === 1 ? '' : 'en'}</div>
            <div class="tipp">${esc(tipp)}</div>
            <div class="zu"><span class="taste">Esc</span> Schließen</div></div>
        <div class="befunde"><div>Puls: ${befundText(puls, 'puls')}</div><div>Atmung: ${befundText(atm, 'atmung')}</div>${klinikBefunde(info)}</div>
        <div class="aktionen">
            ${b('puls', 'Puls fühlen', 'puls', r.puls)}${b('atmung', 'Atmung prüfen', 'atmung', r.atmung)}
            ${b('blutung', 'Blutung stillen', 'blutung', r.blutung && info.blutet && m.verband > 0, info.blutet)}
            ${b('hdm', 'Herzdruckmassage', 'hdm', r.hdm, puls && puls.wert === 0 && !info.blutet)}
            ${b('defi', 'Defibrillator', 'defi', r.defi && m.defi > 0)}
            ${b('adrenalin', 'Adrenalin', 'adrenalin', r.adrenalin && m.adrenalin > 0)}
            ${b('infusion', 'Infusion', 'infusion', r.infusion && m.infusion > 0)}
            ${info.ansprechbar ? b('aufhelfen', 'Aufhelfen', 'aufhelfen', r.aufhelfen, true) : ''}
            ${info.tot ? b('leichensack', 'Leichensack', 'sack', r.leichensack && m.leichensack > 0) : ''}
            ${klinikAktionen(info, b)}
        </div>`;
}

function ansichtZeichnen() { if (!A.info) return; markenZeichnen(); listeZeichnen(); leisteZeichnen(); }

document.addEventListener('click', (e) => {
    const el = e.target.closest('[data-act]'); if (!el || el.disabled) return;
    const act = el.dataset.act;
    if (MODUS === 'ansicht') {
        if (act === 'behandeln') post('ansichtAktion', { id: 'behandeln', beh: el.dataset.beh, zone: el.dataset.zone, index: Number(el.dataset.index) });
        else if (act === 'k_opdirekt') post('ansichtAktion', { id: act, art: el.dataset.art, zone: el.dataset.zone, index: Number(el.dataset.index) });
        else post('ansichtAktion', { id: act });
    }
});

// ------------------------------------------------------------------ Minispiele
const SP = { typ: null, timer: null, raf: 0 };
function spielEnde() { cancelAnimationFrame(SP.raf); clearInterval(SP.timer); SP.typ = null; $('#spiel').classList.add('aus'); }

// Kurve „unter den Fingern“ (Puls) bzw. Brustkorb (Atmung)
function kurveStarten(canvas, wert) {
    const ctx = canvas.getContext('2d');
    canvas.width = canvas.clientWidth * 2; canvas.height = canvas.clientHeight * 2;
    const punkte = new Array(240).fill(0.5);
    let letzt = performance.now();
    const schritt = (t) => {
        SP.raf = requestAnimationFrame(schritt);
        if (t - letzt < 25) return; letzt = t;
        punkte.shift(); punkte.push(wert(t));
        ctx.clearRect(0, 0, canvas.width, canvas.height);
        ctx.strokeStyle = '#39e27a'; ctx.lineWidth = 3; ctx.shadowColor = '#39e27a'; ctx.shadowBlur = 8; ctx.beginPath();
        punkte.forEach((p, i) => { const x = i / (punkte.length - 1) * canvas.width; const y = canvas.height * (0.85 - p * 0.7); if (i) ctx.lineTo(x, y); else ctx.moveTo(x, y); });
        ctx.stroke();
    };
    SP.raf = requestAnimationFrame(schritt);
}

// --- Puls: finden (Ort, Druck) → 15 s zählen → Befund
function pulsSpiel(d) {
    const cfg = d.cfg; const daten = d.daten;
    const S = { schritt: 1, ort: 'carotis', druck: 15, gefundenSeit: 0, gezaehlt: 0, ende: 0, letzterSchlag: 0, schlagT: 0 };
    SP.typ = 'puls'; SP.zustand = S;
    const intervall = daten.puls > 0 ? 60000 / daten.puls : 0;
    const tastbar = () => (S.ort === 'carotis' ? daten.carotis : daten.radialis);
    const signal = () => {
        if (!tastbar()) return 0;
        const d0 = cfg.druck[S.ort]; const ab = Math.abs(S.druck - d0.ideal);
        return ab > d0.toleranz ? 0 : (1 - ab / d0.toleranz) * daten.staerke;
    };
    const el = $('#spiel'); el.className = 'breit';
    const zeichnen = () => {
        const sch = (n, t) => `<span class="s ${S.schritt === n ? 'an' : S.schritt > n ? 'fertig' : ''}"><i>${S.schritt > n ? '✓' : n}</i>${t}</span>`;
        let anweisung;
        if (S.schritt === 1) anweisung = `Mit dem <span class="taste">Mausrad</span> den Druck einstellen, bis du den Puls spürst. <span class="taste">Tab</span> wechselt den Ort. Spürst du nichts: <span class="taste">N</span>.`;
        else if (S.schritt === 2) anweisung = `Bei jedem Schlag <span class="taste">Leertaste</span> drücken. Noch <b id="p-rest">${Math.max(0, Math.ceil((S.ende - Date.now()) / 1000))}</b> s.`;
        else anweisung = `<div class="ergebnis">${S.ergebnis > 0 ? `Gezählt: <span class="mono">${S.gezaehlt}</span> in ${cfg.zaehlSek} s → <span class="mono">ca. ${S.ergebnis}/min</span>` : 'Kein Puls tastbar'}</div>
            <div class="knopfreihe"><button class="knopf" data-p="speichern">Befund speichern <span class="taste">Enter</span></button><button class="knopf leise" data-p="neu">Neu messen</button></div>`;
        el.innerHTML = `<div class="kopf"><b>Puls fühlen</b><small>${esc(d.name)}</small></div>
            <div class="zweispaltig"><div><div class="schritte">${sch(1, 'Puls finden')}<span class="trenner"></span>${sch(2, `${cfg.zaehlSek} s zählen`)}<span class="trenner"></span>${sch(3, 'Befund')}</div>
                <div class="anweisung">${anweisung}</div></div>
            <div><div class="werte"><div><label>Ort</label><b>${S.ort === 'carotis' ? 'Halsschlagader' : 'Handgelenk'}</b></div>
                <div><label>Druck</label><b id="p-druck">${S.druck < 25 ? 'leicht' : S.druck < 60 ? 'mittel' : 'fest'}</b><div class="balken"><i style="width:${S.druck}%"></i></div></div>
                <div><label>Gezählt</label><b id="p-zahl">${S.gezaehlt} <small>Schläge</small></b></div></div>
                <div class="kurve"><label>Unter deinen Fingern</label><canvas id="p-kurve"></canvas></div></div></div>
            <div class="fuss"><span><span class="taste">Leertaste</span> Schlag</span><span><span class="taste">N</span> kein Puls</span><span class="rechts"><span class="taste">Esc</span> abbrechen</span></div>`;
        el.querySelectorAll('[data-p]').forEach((b) => b.addEventListener('click', () => (b.dataset.p === 'speichern' ? pulsSpeichern() : pulsNeu())));
        cancelAnimationFrame(SP.raf);
        kurveStarten($('#p-kurve'), (t) => {
            const amp = signal();
            if (!intervall || !amp) return 0.5 + (Math.random() - 0.5) * 0.04;
            const phase = (t % intervall) / intervall;
            return 0.5 + amp * 0.45 * Math.exp(-Math.pow((phase - 0.1) * 14, 2)) + (Math.random() - 0.5) * 0.03;
        });
    };
    const pulsSpeichern = () => { post('pulsFertig', { wert: S.ergebnis, ort: S.ort }); spielEnde(); };
    const pulsNeu = () => { Object.assign(S, { schritt: 1, gezaehlt: 0, gefundenSeit: 0 }); zeichnen(); };
    S.speichern = pulsSpeichern;
    S.taste = (k) => {
        if (S.schritt === 1 && k === 'Tab') { S.ort = S.ort === 'carotis' ? 'radialis' : 'carotis'; zeichnen(); return true; }
        if ((S.schritt === 1 || S.schritt === 2) && (k === 'n' || k === 'N')) { S.ergebnis = 0; S.schritt = 3; zeichnen(); return true; }
        if (S.schritt === 2 && k === ' ') { S.gezaehlt++; ton(880, 0.04, 0.05); const z = $('#p-zahl'); if (z) z.innerHTML = `${S.gezaehlt} <small>Schläge</small>`; return true; }
        if (S.schritt === 3 && k === 'Enter') { pulsSpeichern(); return true; }
        return false;
    };
    S.rad = (dy) => {
        if (S.schritt !== 1) return;
        S.druck = Math.max(0, Math.min(100, S.druck + (dy > 0 ? -4 : 4)));
        const b = $('#spiel .balken i'); if (b) b.style.width = S.druck + '%';
        const t = $('#p-druck'); if (t) t.textContent = S.druck < 25 ? 'leicht' : S.druck < 60 ? 'mittel' : 'fest';
    };
    clearInterval(SP.timer);
    SP.timer = setInterval(() => {
        if (S.schritt === 1) {
            if (signal() > 0.35) { S.gefundenSeit = S.gefundenSeit || Date.now(); if (Date.now() - S.gefundenSeit > 1500) { S.schritt = 2; S.ende = Date.now() + cfg.zaehlSek * 1000; zeichnen(); } }
            else S.gefundenSeit = 0;
        } else if (S.schritt === 2) {
            const r = $('#p-rest'); if (r) r.textContent = Math.max(0, Math.ceil((S.ende - Date.now()) / 1000));
            if (Date.now() >= S.ende) { S.ergebnis = Math.round(S.gezaehlt * 60 / cfg.zaehlSek); S.schritt = 3; zeichnen(); }
        }
    }, 100);
    el.classList.remove('aus');
    zeichnen();
}

// --- Atmung: 10 s beobachten (Sehen, Hören, Fühlen), dann einschätzen
function atmungSpiel(d) {
    const S = { ende: Date.now() + d.cfg.sek * 1000, fertig: false };
    SP.typ = 'atmung'; SP.zustand = S;
    const amp = d.daten.atmung === 'normal' ? 1 : d.daten.atmung === 'flach' ? 0.35 : 0;
    const per = d.daten.frequenz > 0 ? 60000 / d.daten.frequenz : 0;
    const el = $('#spiel'); el.className = '';
    const zeichnen = () => {
        el.innerHTML = `<div class="kopf"><b>Atmung prüfen</b><small>Sehen · Hören · Fühlen</small><span class="zahl" id="a-rest">${S.fertig ? '' : Math.ceil((S.ende - Date.now()) / 1000)}<small>${S.fertig ? '' : ' s'}</small></span></div>
            <div class="anweisung">${S.fertig ? 'Wie atmet der Patient?' : 'Kopf überstrecken, Wange über Mund und Nase, Blick auf den Brustkorb.'}</div>
            <div class="kurve"><label>Brustkorb</label><canvas id="a-kurve"></canvas></div>
            ${S.fertig ? `<div class="wahl"><button data-w="normal">Normal <span class="taste">1</span></button><button data-w="flach">Flach / schnell <span class="taste">2</span></button><button data-w="keine">Keine Atmung <span class="taste">3</span></button></div>` : ''}
            <div class="fuss"><span class="rechts"><span class="taste">Esc</span> abbrechen</span></div>`;
        el.querySelectorAll('[data-w]').forEach((b) => b.addEventListener('click', () => waehle(b.dataset.w)));
        cancelAnimationFrame(SP.raf);
        kurveStarten($('#a-kurve'), (t) => 0.5 + (per ? amp * 0.35 * Math.sin(t / per * 2 * Math.PI) : 0) + (Math.random() - 0.5) * 0.02);
    };
    const waehle = (w) => { post('atmungFertig', { wert: w }); spielEnde(); };
    S.taste = (k) => { if (!S.fertig) return false; const w = { 1: 'normal', 2: 'flach', 3: 'keine' }[k]; if (w) { waehle(w); return true; } return false; };
    clearInterval(SP.timer);
    SP.timer = setInterval(() => {
        const r = $('#a-rest'); if (r && !S.fertig) r.firstChild.textContent = Math.max(0, Math.ceil((S.ende - Date.now()) / 1000));
        if (!S.fertig && Date.now() >= S.ende) { S.fertig = true; zeichnen(); }
    }, 200);
    el.classList.remove('aus');
    zeichnen();
}

// --- Blutung: Zeiger im grünen Bereich stoppen (Druck, Verband, fixieren)
function blutungSpiel(d) {
    const cfg = d.cfg; const stufe = d.daten.stufe || 2;
    const S = { durchgang: 0, fehler: 0, ergebnisse: [], pos: 0, richtung: 1, ziel: 0, breite: 0 };
    SP.typ = 'blutung'; SP.zustand = S;
    const SCHRITTE = ['Wunde abdrücken', 'Wundauflage', 'Druckpolster', 'Verband fixieren'];
    const neu = () => { S.breite = Math.max(0.08, (0.24 - stufe * 0.04) - S.durchgang * 0.015); S.ziel = 0.15 + Math.random() * (0.7 - S.breite); S.tempo = 0.55 + stufe * 0.12 + S.durchgang * 0.12; };
    const el = $('#spiel'); el.className = '';
    const zeichnen = () => {
        el.innerHTML = `<div class="kopf"><b>Blutung stillen</b><small>${esc(ZONEN[d.daten.zone] || '')} · ${esc(SCHRITTE[Math.min(S.durchgang, SCHRITTE.length - 1)])}</small>
            <span class="zahl">${Math.min(S.durchgang + 1, cfg.durchgaenge)}<small>/${cfg.durchgaenge}</small></span></div>
            <div class="leiste-spiel"><div class="ziel" style="left:${S.ziel * 100}%;width:${S.breite * 100}%"></div><div class="zeiger" id="b-zeiger"></div></div>
            <div class="segmente">${Array.from({ length: cfg.durchgaenge }, (_, i) => `<i class="${S.ergebnisse[i] === true ? 'ok' : i === S.durchgang ? 'an' : ''}"></i>`).join('')}</div>
            <div class="fuss"><span><span class="taste">Leertaste</span> festziehen</span><span>${S.fehler ? `Fehlgriffe: ${S.fehler}/${cfg.fehlerErlaubt}` : ''}</span><span class="rechts"><span class="taste">Esc</span> abbrechen</span></div>`;
    };
    let letzt = performance.now();
    const lauf = (t) => {
        SP.raf = requestAnimationFrame(lauf);
        const dt = (t - letzt) / 1000; letzt = t;
        S.pos += S.richtung * S.tempo * dt;
        if (S.pos > 1) { S.pos = 1; S.richtung = -1; } if (S.pos < 0) { S.pos = 0; S.richtung = 1; }
        const z = $('#b-zeiger'); if (z) z.style.left = `calc(${S.pos * 100}% - 0.16em)`;
    };
    S.taste = (k) => {
        if (k !== ' ') return false;
        const treffer = S.pos >= S.ziel && S.pos <= S.ziel + S.breite;
        if (treffer) { S.ergebnisse[S.durchgang] = true; S.durchgang++; ton(660, 0.08, 0.08); }
        else { S.fehler++; ton(180, 0.15, 0.1, 'square'); }
        if (S.fehler > cfg.fehlerErlaubt) { post('blutungFertig', { erfolg: false }); spielEnde(); return true; }
        if (S.durchgang >= cfg.durchgaenge) { post('blutungFertig', { erfolg: true }); spielEnde(); return true; }
        neu(); zeichnen(); return true;
    };
    neu(); zeichnen();
    el.classList.remove('aus');
    cancelAnimationFrame(SP.raf); SP.raf = requestAnimationFrame(lauf);
}

// --- Herzdruckmassage: 30 Kompressionen im Takt 100–120/min, dann 2× beatmen
function hdmSpiel(d) {
    const cfg = d.cfg;
    const S = { n: 0, gut: 0, letzte: 0, zyklen: 0, beatmen: 0, qualitaet: null, freq: 0, block: 0, pause: false, ende: null };
    const blockMax = cfg.block || 5;
    SP.typ = 'hdm'; SP.zustand = S;
    const el = $('#spiel'); el.className = '';
    const zeichnen = () => {
        // Ende (Kreislauf zurück / kein Stillstand) oder Pause nach 2 Minuten: Rhythmus prüfen
        if (S.ende || S.pause) {
            el.innerHTML = `<div class="kopf"><b>Herzdruckmassage</b><small>${S.zyklen} Zyklen · letzter ${S.qualitaet == null ? '–' : Math.round(S.qualitaet * 100) + ' %'}</small></div>
                <div class="takt"><div class="herz ${S.ende ? 'gut' : ''}">${S.ende ? '✓' : '2:00'}</div><div style="flex:1"><div class="anweisung">${S.ende
                    || 'Zwei Minuten vorbei: Rhythmus prüfen – Puls tasten oder mit dem Defibrillator analysieren. Ohne Kreislauf sofort weiterdrücken.'}</div></div></div>
                <div class="fuss">${S.ende ? '<span>Zurück zum Patienten …</span>' : '<span><span class="taste">Enter</span> weitere 2 Minuten</span>'}<span class="rechts"><span class="taste">Esc</span> ${S.ende ? 'schließen' : 'aufhören, Rhythmus prüfen'}</span></div>`;
            return;
        }
        el.innerHTML = `<div class="kopf"><b>Herzdruckmassage</b><small>30 : 2 · 100–120 pro Minute</small><span class="zahl">${S.block + 1}<small> / ${blockMax} Zyklen</small></span></div>
            <div class="takt"><div class="herz" id="h-herz">${S.beatmen ? 'B' : S.n}</div>
                <div style="flex:1"><div class="anweisung" id="h-text">${S.beatmen ? `Kopf überstrecken und beatmen: <span class="taste">B</span> ${2 - S.beatmen + 1}×` : 'Fest und gleichmäßig drücken: <span class="taste">Leertaste</span> im Takt.'}</div>
                <div class="werte" style="border:0;padding:0;margin-top:0.4em"><div><label>Frequenz</label><b id="h-freq">${S.freq || '–'} <small>/min</small></b></div>
                <div><label>Im Takt</label><b id="h-gut">${S.n ? Math.round(S.gut / S.n * 100) : 0} <small>%</small></b></div>
                <div><label>Letzter Zyklus</label><b>${S.qualitaet == null ? '–' : Math.round(S.qualitaet * 100) + ' %'}</b></div></div></div></div>
            <div class="fuss"><span><span class="taste">Leertaste</span> drücken</span><span><span class="taste">B</span> beatmen</span><span class="rechts"><span class="taste">Esc</span> aufhören</span></div>`;
    };
    S.taste = (k) => {
        if (S.ende) return true;
        if (S.pause) {
            if (k === 'Enter' || k === ' ') { S.pause = false; S.block = 0; zeichnen(); }
            return true;
        }
        if (k === ' ' && !S.beatmen) {
            const t = performance.now();
            if (S.letzte) {
                const ms = t - S.letzte; S.freq = Math.round(60000 / ms);
                if (ms >= cfg.zielMs[0] && ms <= cfg.zielMs[1] + 60) S.gut++;
            } else S.gut++;
            S.letzte = t; S.n++;
            const h = $('#h-herz'); if (h) { h.textContent = S.n; h.classList.add('schlag'); h.classList.toggle('gut', S.freq >= 95 && S.freq <= 125); setTimeout(() => h.classList.remove('schlag'), 90); }
            const f = $('#h-freq'); if (f) f.innerHTML = `${S.freq} <small>/min</small>`;
            const g = $('#h-gut'); if (g) g.innerHTML = `${Math.round(S.gut / S.n * 100)} <small>%</small>`;
            ton(S.freq >= 95 && S.freq <= 125 ? 520 : 300, 0.05, 0.05);
            if (S.n >= cfg.zyklus) { S.beatmen = 1; zeichnen(); }
            return true;
        }
        if ((k === 'b' || k === 'B') && S.beatmen) {
            S.beatmen++;
            if (S.beatmen > 2) {
                S.qualitaet = S.gut / Math.max(1, S.n); S.zyklen++; S.block++;
                post('hdmZyklus', { q: S.qualitaet });
                Object.assign(S, { n: 0, gut: 0, letzte: 0, beatmen: 0 });
                if (S.block >= blockMax) S.pause = true;
            }
            zeichnen(); return true;
        }
        return false;
    };
    // Rückmeldung vom Server nach jedem Zyklus
    S.status = (st) => {
        if (S.ende || !(st.rosc || st.stillstand === false)) return;
        S.ende = st.rosc ? 'Kreislauf ist zurück – Puls tastbar. Massage beenden, Atmung und Puls überwachen.'
            : 'Der Patient hat einen Kreislauf – Herzdruckmassage ist nicht nötig. Puls und Atmung prüfen.';
        ton(880, 0.15, 0.08); zeichnen();
        setTimeout(() => { if (SP.typ === 'hdm' && S.ende) { post('hdmEnde'); spielEnde(); } }, 3500);
    };
    zeichnen();
    el.classList.remove('aus');
}

// ------------------------------------------------------------------ Defibrillator
const D = { info: null, energie: 1, geladen: false, lade: 0, ladeStart: 0, analyse: false, meldung: '', raf: 0, cfg: null, codeStart: 0 };
const RHYTHMUS = { sinus: 'SINUSRHYTHMUS', tachy: 'SINUSTACHYKARDIE', vf: 'KAMMERFLIMMERN', pea: 'PEA', asystolie: 'ASYSTOLIE' };

function ekgWert(r, f, t) {
    const n = (Math.random() - 0.5) * 0.02;
    if (!r || r === 'asystolie') return n + Math.sin(t / 900) * 0.01;
    if (r === 'vf') return Math.sin(t / 47) * 0.22 + Math.sin(t / 31 + 1.3) * 0.15 + Math.sin(t / 83) * 0.1 + n;
    const per = 60000 / Math.max(20, f || 70); const p = (t % per) / per;
    const g = (m, b, h) => h * Math.exp(-Math.pow((p - m) / b, 2));
    return g(0.12, 0.025, 0.08) - g(0.22, 0.008, 0.08) + g(0.24, 0.012, 0.9) - g(0.27, 0.01, 0.22) + g(0.48, 0.05, 0.16) + n;
}

function defiZeichnen() {
    const i = D.info; const el = $('#defi');
    const r = i && i.rhythmus; const alarm = r === 'vf' || r === 'asystolie' || r === 'pea';
    const sek = D.codeStart ? Math.floor((Date.now() - D.codeStart) / 1000) : 0;
    el.innerHTML = `<div class="geraet"><div class="marke-g"><span>ds · LIFEPAK-ART</span><span class="led ${D.geladen ? '' : 'gruen'}"></span></div>
        <div class="bild"><div class="z1"><span>ERW · PADS</span><span class="rhythmus ${alarm ? 'alarm' : ''}">${D.analyse ? 'ANALYSE …' : r ? RHYTHMUS[r] : 'PADS ANLEGEN'}</span><span id="d-code">CODE ${String(Math.floor(sek / 60)).padStart(2, '0')}:${String(sek % 60).padStart(2, '0')}</span></div>
            <div class="z2"><canvas id="d-ekg"></canvas><div class="zahlen"><div><label>HF</label><b class="hf">${i && i.frequenz && r !== 'vf' && r !== 'asystolie' ? i.frequenz : '– –'}</b></div>
                <div><label>ENERGIE</label><b>${D.cfg.energie[D.energie]} J</b></div><div><label>SCHOCKS</label><b>${i ? i.schocks : 0}</b></div></div></div>
            <div class="meldung ${D.meldung.startsWith('Schock empfohlen') ? 'alarm' : D.meldung.startsWith('Kein') ? 'gut' : ''}">${esc(D.meldung)}</div>
            <div class="laden"><span>LADEN</span><div class="balken ${D.geladen ? 'voll' : ''}"><i style="width:${D.geladen ? 100 : D.lade}%"></i></div><span>${D.geladen ? 'BEREIT' : Math.round(D.lade) + ' %'}</span></div>
            <div class="hilfe"><span><span class="taste">A</span> analysieren</span><span><span class="taste">Leertaste</span> halten: laden</span><span><span class="taste">S</span> Schock</span><span><span class="taste">↑↓</span> Energie</span><span><span class="taste">Esc</span> ab</span></div></div>
        <div class="seite"><div class="drehknopf">${D.cfg.energie[D.energie]}J</div><button class="gknopf" data-d="analyse">ANALYSE</button><button class="gknopf laden" data-d="laden">LADEN</button>
            <button class="gknopf schock ${D.geladen ? 'bereit' : ''}" data-d="schock" ${D.geladen ? '' : 'disabled'}>⚡</button></div></div>`;
    el.querySelectorAll('[data-d]').forEach((b) => {
        if (b.dataset.d === 'laden') { b.addEventListener('mousedown', () => ladenStart()); b.addEventListener('mouseup', () => ladenStop()); }
        else b.addEventListener('click', () => (b.dataset.d === 'analyse' ? defiAnalyse() : defiSchock()));
    });
    ekgStarten();
}

function ekgStarten() {
    const c = $('#d-ekg'); if (!c) return;
    c.width = c.clientWidth * 2; c.height = c.clientHeight * 2;
    const ctx = c.getContext('2d'); const y = new Array(c.width).fill(null); let x = 0; let letzt = performance.now(); let tAkt = 0;
    cancelAnimationFrame(D.raf);
    const schritt = (t) => {
        D.raf = requestAnimationFrame(schritt);
        const dt = t - letzt; letzt = t;
        const pro = Math.max(1, Math.round(dt * 0.25));
        for (let k = 0; k < pro; k++) { tAkt += 4; y[x] = ekgWert(D.info && D.info.rhythmus, D.info && D.info.frequenz, tAkt); x = (x + 1) % c.width; for (let g = 1; g < 18; g++) y[(x + g) % c.width] = null; }
        ctx.clearRect(0, 0, c.width, c.height);
        ctx.strokeStyle = '#39e27a'; ctx.lineWidth = 3; ctx.shadowColor = '#39e27a'; ctx.shadowBlur = 6; ctx.beginPath();
        let auf = false;
        for (let i = 0; i < c.width; i++) {
            if (y[i] == null) { auf = false; continue; }
            const yy = c.height * (0.62 - y[i] * 0.55);
            if (auf) ctx.lineTo(i, yy); else { ctx.moveTo(i, yy); auf = true; }
        }
        ctx.stroke();
        const code = $('#d-code'); if (code && D.codeStart) { const s = Math.floor((Date.now() - D.codeStart) / 1000); code.textContent = `CODE ${String(Math.floor(s / 60)).padStart(2, '0')}:${String(s % 60).padStart(2, '0')}`; }
    };
    D.raf = requestAnimationFrame(schritt);
}

async function defiAnalyse() {
    if (D.analyse) return;
    D.analyse = true; D.meldung = 'Analyse läuft – Patient nicht berühren!'; defiZeichnen();
    ton(440, 0.2, 0.08);
    await new Promise((r) => setTimeout(r, D.cfg.analyse));
    const i = await post('defiAnalyse');
    D.analyse = false;
    if (i && i.rhythmus) {
        D.info = i;
        if (!D.codeStart && i.seit > 0) D.codeStart = Date.now() - i.seit * 1000;
        D.meldung = i.schock ? 'Schock empfohlen – laden!' : 'Kein Schock empfohlen – Herzdruckmassage fortsetzen.';
        ton(i.schock ? 980 : 520, 0.25, 0.1);
    } else D.meldung = (i && i.fehler) || 'Analyse nicht möglich.';
    defiZeichnen();
}
function ladenStart() {
    if (D.geladen || D.ladeStart) return;
    D.ladeStart = Date.now();
    clearInterval(D.ladeTimer);
    D.ladeTimer = setInterval(() => {
        D.lade = Math.min(100, (Date.now() - D.ladeStart) / D.cfg.laden * 100);
        const b = $('#defi .laden .balken i'); if (b) b.style.width = D.lade + '%';
        if (D.lade >= 100) { D.geladen = true; D.ladeStart = 0; clearInterval(D.ladeTimer); ton(1200, 0.3, 0.08); D.meldung = 'Geladen – „Weg vom Patienten!“'; defiZeichnen(); }
    }, 50);
}
function ladenStop() { if (!D.geladen) { clearInterval(D.ladeTimer); D.ladeStart = 0; D.lade = 0; defiZeichnen(); } }
async function defiSchock() {
    if (!D.geladen) return;
    D.geladen = false; D.lade = 0; D.meldung = 'Schock abgegeben.';
    ton(140, 0.3, 0.18, 'sawtooth');
    const i = await post('defiSchock', { energie: D.cfg.energie[D.energie] });
    if (i && i.rhythmus) { D.info = i; D.meldung = 'Schock abgegeben – sofort Herzdruckmassage für 2 Minuten, dann erneut analysieren.'; }
    else if (i && i.fehler) D.meldung = i.fehler;
    defiZeichnen();
}

// ------------------------------------------------------------------ Tastatur
document.addEventListener('keydown', (e) => {
    if (e.repeat && e.key !== ' ') return;
    if (MODUS === 'menu') {
        if (e.key === 'ArrowDown') { MENU.an = (MENU.an + 1) % MENU.eintraege.length; menuMarkieren(); }
        else if (e.key === 'ArrowUp') { MENU.an = (MENU.an - 1 + MENU.eintraege.length) % MENU.eintraege.length; menuMarkieren(); }
        else if (e.key === 'Enter' || e.key === 'e' || e.key === 'E') menuWaehlen(MENU.an);
        else if (e.key === 'Escape' || e.key === 'Backspace') post('schliessen');
        return;
    }
    if (MODUS === 'spiel') {
        if (e.key === 'Escape') { if (SP.typ === 'hdm') post('hdmEnde'); else post('spielAbbruch', { typ: SP.typ }); spielEnde(); return; }
        if (SP.zustand && SP.zustand.taste && SP.zustand.taste(e.key)) e.preventDefault();
        return;
    }
    if (MODUS === 'defi') {
        if (e.key === 'Escape') { post('defiZu'); return; }
        if (e.key === 'a' || e.key === 'A') defiAnalyse();
        else if (e.key === ' ' && !e.repeat) ladenStart();
        else if (e.key === 's' || e.key === 'S') defiSchock();
        else if (e.key === 'ArrowUp') { D.energie = Math.min(D.cfg.energie.length - 1, D.energie + 1); defiZeichnen(); }
        else if (e.key === 'ArrowDown') { D.energie = Math.max(0, D.energie - 1); defiZeichnen(); }
        e.preventDefault();
        return;
    }
    if (MODUS === 'ansicht' && (e.key === 'Escape' || e.key === 'Backspace')) post('schliessen');
});
document.addEventListener('keyup', (e) => { if (MODUS === 'defi' && e.key === ' ') ladenStop(); });
document.addEventListener('wheel', (e) => { if (MODUS === 'spiel' && SP.zustand && SP.zustand.rad) SP.zustand.rad(e.deltaY); });

// ------------------------------------------------------------------ Nachrichten vom Client
function alleZu() {
    ['#menu', '#ansicht', '#spiel', '#defi'].forEach((s) => $(s).classList.add('aus'));
    spielEnde(); cancelAnimationFrame(D.raf); clearInterval(D.ladeTimer);
}
const handler = {
    menu(d) {
        alleZu(); MODUS = 'menu';
        MENU.eintraege = d.eintraege || []; MENU.name = d.name || 'Patient';
        MENU.an = Math.max(0, MENU.eintraege.findIndex((x) => !x.aus));
        const el = $('#menu'); el.style.left = `${(d.x ?? 0.55) * 100}%`; el.style.top = `${(d.y ?? 0.5) * 100}%`;
        el.dataset.x = d.x ?? 0.55; el.dataset.y = d.y ?? 0.5;
        el.classList.remove('aus'); menuZeichnen();
    },
    // Menü folgt dem Patienten – aber nicht, solange die Maus darauf ist, und ohne Zittern bei kleinen Bewegungen
    menuPos(d) {
        const el = $('#menu');
        if (MAUS.ueberMenu || MAUS.unten) return;
        const x = Number(el.dataset.x || 0); const y = Number(el.dataset.y || 0);
        if (Math.abs(d.x - x) < 0.006 && Math.abs(d.y - y) < 0.006) return;
        el.dataset.x = d.x; el.dataset.y = d.y;
        el.style.left = `${d.x * 100}%`; el.style.top = `${d.y * 100}%`;
    },
    ansicht(d) { alleZu(); MODUS = 'ansicht'; A.info = d.info; A.json = JSON.stringify(d.info); $('#ansicht').classList.remove('aus'); ansichtZeichnen(); },
    // Neue Daten alle 2,5 s: nur neu zeichnen, wenn sich etwas geändert hat und gerade nicht geklickt wird
    ansichtDaten(d) {
        const json = JSON.stringify(d.info);
        if (json === A.json) return;
        A.info = d.info;
        if (MODUS !== 'ansicht') return;
        if (MAUS.unten) { MAUS.nachher = () => { A.json = JSON.stringify(A.info); ansichtZeichnen(); }; return; }
        A.json = json; ansichtZeichnen();
    },
    marken(d) { A.pos = d.pos || {}; if (MODUS === 'ansicht') markenZeichnen(); },
    spiel(d) {
        alleZu(); MODUS = 'spiel';
        ({ puls: pulsSpiel, atmung: atmungSpiel, blutung: blutungSpiel, hdm: hdmSpiel })[d.typ](d);
    },
    defi(d) {
        alleZu(); MODUS = 'defi';
        Object.assign(D, { info: null, geladen: false, lade: 0, ladeStart: 0, analyse: false, meldung: 'Pads aufkleben und analysieren.', cfg: d.cfg, energie: 1, codeStart: 0 });
        $('#defi').classList.remove('aus'); defiZeichnen();
    },
    hdmStatus(d) { if (SP.typ === 'hdm' && SP.zustand && SP.zustand.status) SP.zustand.status(d); },
    zu() { alleZu(); MODUS = null; },
};
window.addEventListener('message', (e) => { const d = e.data || {}; if (handler[d.aktion]) handler[d.aktion](d); });

// Maus gedrückt / über dem Menü: währenddessen nichts unter dem Zeiger austauschen
const MAUS = { unten: false, ueberMenu: false, nachher: null };
document.addEventListener('pointerdown', () => { MAUS.unten = true; }, true);
document.addEventListener('pointerup', () => { MAUS.unten = false; if (MAUS.nachher) { const f = MAUS.nachher; MAUS.nachher = null; setTimeout(f, 0); } }, true);
$('#menu').addEventListener('mouseenter', () => { MAUS.ueberMenu = true; });
$('#menu').addEventListener('mouseleave', () => { MAUS.ueberMenu = false; });
