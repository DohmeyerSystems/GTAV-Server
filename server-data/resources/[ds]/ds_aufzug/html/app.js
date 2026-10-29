// Aufzug-Bedienfeld (Vanilla JS). Der Server steuert die Kabine; hier wird nur angezeigt und weitergegeben.
'use strict';

const $ = (s) => document.querySelector(s);
const esc = (t) => String(t ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_aufzug';
const post = (name, data = {}) => fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data) }).catch(() => null);

const ICON = {
    ruf: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 4l6 7H6zM12 20l-6-7h12z"/></svg>',
    schloss: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M7 10V8a5 5 0 0 1 10 0v2h1a1 1 0 0 1 1 1v9a1 1 0 0 1-1 1H6a1 1 0 0 1-1-1v-9a1 1 0 0 1 1-1zm2 0h6V8a3 3 0 0 0-6 0z"/></svg>',
    auf: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 4v16M8 8l-4 4 4 4M16 8l4 4-4 4"/></svg>',
    zu: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 4v16M4 8l4 4-4 4M20 8l-4 4 4 4"/></svg>',
};

let F = null;          // { modus, hier, aufzug, zugang, verwalten, takt }
let Z = null;          // letzter Zustand der Kabine
let zEmpfangen = 0;    // Zeitpunkt des Empfangs (für die Anzeige während der Fahrt)
let timer = null;

// ------------------------------------------------------------------ Gong
let AC = null;
function gong(vol = 1) {
    if (!AC) AC = new (window.AudioContext || window.webkitAudioContext)();
    if (AC.state === 'suspended') AC.resume();
    const t0 = AC.currentTime + 0.02;
    [[1318.5, 0], [1046.5, 0.38]].forEach(([f, d]) => {
        const o = AC.createOscillator(); const g = AC.createGain();
        o.type = 'sine'; o.frequency.value = f;
        g.gain.setValueAtTime(0.0001, t0 + d); g.gain.exponentialRampToValueAtTime(0.22 * vol, t0 + d + 0.015); g.gain.exponentialRampToValueAtTime(0.0001, t0 + d + 1.3);
        o.connect(g); g.connect(AC.destination); o.start(t0 + d); o.stop(t0 + d + 1.4);
    });
}

// ------------------------------------------------------------------ Anzeige
const etagen = () => (F && F.aufzug ? F.aufzug.etagen : []);
const kurz = (i) => { const e = etagen()[i - 1]; return e ? (e.kurz || String(i)) : '–'; };

// Aktuelle Etage während der Fahrt aus Startzeit und Takt
function aktuelleEtage() {
    if (!Z) return { i: 1, richtung: 0 };
    if (Z.zustand !== 'faehrt') return { i: Z.pos, richtung: 0 };
    const vergangen = (Z.dauer - Z.rest) + (Date.now() - zEmpfangen);
    const strecke = Math.abs(Z.nach - Z.von);
    const r = Z.nach > Z.von ? 1 : -1;
    const n = Math.max(0, Math.min(strecke, Math.floor((vergangen - F.takt.schliessen) / F.takt.proEtage)));
    return { i: Z.von + r * n, richtung: r };
}

function anzeige() {
    if (!F) return;
    const a = aktuelleEtage();
    $('#f-etage').textContent = kurz(a.i);
    const pf = $('#f-pfeil');
    pf.textContent = a.richtung > 0 ? '▲' : a.richtung < 0 ? '▼' : '';
    pf.classList.toggle('blinkt', a.richtung !== 0);
    $('#f-tuer').innerHTML = Z && Z.zustand === 'steht' && Z.tuer === 'offen' ? ICON.auf : '';
    let st = '';
    if (Z) {
        const hier = F.modus === 'halle' ? F.hier : null;
        if (Z.zustand === 'faehrt') st = Z.nach === hier ? 'Kommt …' : `Fährt nach ${esc(etagen()[Z.nach - 1] ? etagen()[Z.nach - 1].name : Z.nach)}`;
        else if (hier && Z.pos === hier && Z.tuer === 'offen') st = 'Türen offen – einsteigen';
        else if (hier && (Z.rufe || []).includes(hier)) st = 'Gerufen – kommt gleich';
        else if (F.modus === 'kabine' && Z.tuer === 'offen') st = `Türen offen · ${esc(etagen()[Z.pos - 1] ? etagen()[Z.pos - 1].name : '')}`;
        else if (F.modus === 'kabine') st = Z.meinZiel ? 'Türen schließen …' : 'Etage wählen';
        else st = `Kabine steht: ${esc(etagen()[Z.pos - 1] ? etagen()[Z.pos - 1].name : '')}`;
    }
    $('#f-status').innerHTML = st;
}

function zeichnen() {
    if (!F) return;
    const el = $('#feld');
    el.classList.toggle('kabine', F.modus === 'kabine');
    $('#f-name').textContent = F.aufzug.name;
    const e = etagen()[F.hier - 1];
    $('#f-hier').textContent = F.modus === 'kabine' ? 'In der Kabine' : (e ? e.name : '');
    const inhalt = $('#f-inhalt');
    if (F.modus === 'halle') {
        const da = Z && Z.zustand === 'steht' && Z.pos === F.hier && Z.tuer === 'offen';
        const gerufen = Z && (Z.rufe || []).includes(F.hier);
        inhalt.innerHTML = `<div class="ruf">
            <div class="ruftaste ${gerufen || (Z && Z.zustand === 'faehrt' && Z.nach === F.hier) ? 'an' : ''}" data-act="rufen" title="Rufen">${ICON.ruf}</div>
            <button class="knopf" data-act="einsteigen" ${da ? '' : 'disabled'}>Einsteigen <span class="taste-k">E</span></button>
        </div>`;
        $('#f-fuss').innerHTML = `<span><span class="taste-k">E</span>${da ? 'Einsteigen' : 'Rufen'}</span><span><span class="taste-k">Esc</span>Schließen</span>${F.verwalten ? '<button data-act="verwalten">Etage verwalten</button>' : ''}`;
    } else {
        const a = aktuelleEtage();
        const ziele = new Set((Z && Z.ziele) || []);
        const tasten = [];
        for (let i = etagen().length; i >= 1; i--) {
            const x = etagen()[i - 1];
            const gesperrt = F.zugang && F.zugang[i - 1] === false;
            const kl = [Z && Z.meinZiel === i ? 'ziel' : (ziele.has(i) ? 'anderes' : ''), a.i === i ? 'hier' : '', gesperrt ? 'gesperrt' : ''].join(' ');
            tasten.push(`<div class="etaste ${kl}" data-act="waehlen" data-arg="${i}"><span class="rund">${esc(x.kurz || i)}</span><span class="name">${esc(x.name)}</span>${gesperrt ? `<span class="schloss">${ICON.schloss}</span>` : ''}</div>`);
        }
        const offen = Z && Z.zustand === 'steht' && Z.tuer === 'offen';
        const steht = Z && Z.zustand === 'steht';
        inhalt.innerHTML = `<div class="tasten">${tasten.join('')}</div>
            <div class="tuerreihe">
                <button class="knopf leise" data-act="tuerAuf" ${steht ? '' : 'disabled'} title="Tür auf">${ICON.auf}</button>
                <button class="knopf leise" data-act="tuerZu" ${offen ? '' : 'disabled'} title="Tür zu">${ICON.zu}</button>
                <button class="knopf" data-act="aussteigen" ${offen ? '' : 'disabled'}>Aussteigen</button>
            </div>
            <div class="personen">${Z && Z.personen > 1 ? `${Z.personen} Personen in der Kabine` : 'Allein in der Kabine'}</div>`;
        $('#f-fuss').innerHTML = '<span>Etage antippen · Türen offen: aussteigen</span>';
    }
    anzeige();
}

let hinweisTimer = null;
function hinweis(text) {
    const h = $('#f-hinweis'); h.textContent = text || '';
    clearTimeout(hinweisTimer); hinweisTimer = setTimeout(() => { h.textContent = ''; }, 3500);
}

// ------------------------------------------------------------------ Bedienung
const aktionen = {
    rufen() { post('rufen'); },
    einsteigen() { post('einsteigen'); },
    waehlen(i) {
        const n = Number(i);
        if (F.zugang && F.zugang[n - 1] === false && !(Z && Z.drin && n === F.einstieg)) { hinweis('Für diese Etage brauchst du eine Berechtigung.'); }
        post('waehlen', { i: n });
    },
    tuerAuf() { post('tuer', { auf: true }); },
    tuerZu() { post('tuer', { auf: false }); },
    aussteigen() { post('aussteigen'); },
    verwalten() { post('verwalten'); },
};

document.addEventListener('click', (e) => {
    const el = e.target.closest('[data-act]'); if (!el || el.disabled) return;
    const fn = aktionen[el.dataset.act]; if (fn) fn(el.dataset.arg);
});

document.addEventListener('keydown', (e) => {
    if (!F || e.repeat) return;
    if (e.key === 'Escape' || e.key === 'Backspace') { if (F.modus === 'halle') post('schliessen'); return; }
    if ((e.key === 'e' || e.key === 'E') && F.modus === 'halle') {
        const da = Z && Z.zustand === 'steht' && Z.pos === F.hier && Z.tuer === 'offen';
        if (da) aktionen.einsteigen(); else aktionen.rufen();
    }
});

// ------------------------------------------------------------------ Nachrichten vom Client
const handler = {
    oeffnen(d) {
        F = { modus: d.modus, hier: d.hier, einstieg: d.hier, aufzug: d.aufzug, zugang: d.zugang, verwalten: d.verwalten, takt: d.takt };
        Z = d.zustand; zEmpfangen = Date.now();
        $('#f-hinweis').textContent = '';
        $('#feld').classList.remove('aus');
        zeichnen();
        clearInterval(timer); timer = setInterval(anzeige, 250);
    },
    kabine(d) {
        if (!F) return;
        F.modus = 'kabine';
        if (d.zugang) F.zugang = d.zugang;
        if (d.aufzug) F.aufzug = d.aufzug;
        zeichnen();
    },
    status(d) {
        const vorher = Z;
        Z = d.zustand; zEmpfangen = Date.now();
        // neu zeichnen nur, wenn sich Tasten ändern (sonst flackert es)
        const schluessel = (z) => z && [z.zustand, z.tuer, z.pos, z.meinZiel, (z.ziele || []).join(','), (z.rufe || []).join(','), z.personen].join('|');
        if (schluessel(vorher) !== schluessel(Z)) zeichnen(); else anzeige();
    },
    schliessen() {
        F = null; Z = null; clearInterval(timer);
        $('#feld').classList.add('aus');
    },
    hinweis(d) { hinweis(d.text); },
    ding(d) { gong(d.lautstaerke ?? 1); },
};

window.addEventListener('message', (e) => { const d = e.data || {}; if (handler[d.aktion]) handler[d.aktion](d); });
