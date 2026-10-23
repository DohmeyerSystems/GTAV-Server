// Rechner (wie iOS: AC/C, ±, %, Grundrechenarten, Komma)
'use strict';

APPS.rechner = { name: 'Rechner', klasse: 'g-rechner', icon: '<svg viewBox="0 0 24 24" fill="currentColor"><rect x="3" y="3" width="8" height="8" rx="2" opacity=".55"/><rect x="13" y="3" width="8" height="8" rx="2" fill="#ff9f0a"/><rect x="3" y="13" width="8" height="8" rx="2" opacity=".55"/><rect x="13" y="13" width="8" height="8" rx="2" opacity=".55"/><path d="M15 7h4M7 15v4M5 17h4M15.5 15.5l3 3M18.5 15.5l-3 3" stroke="#fff" stroke-width="1.4"/></svg>' };

const R_OPS = { '+': (a, b) => a + b, '−': (a, b) => a - b, '×': (a, b) => a * b, '÷': (a, b) => (b === 0 ? NaN : a / b) };
const rGruppen = (g) => g.replace(/\B(?=(\d{3})+(?!\d))/g, '.');

// Ergebnis: 12 signifikante Stellen, deutsches Format
function rText(n) {
    if (!Number.isFinite(n)) return 'Fehler';
    const t = Math.abs(n) >= 1e12 || (Math.abs(n) < 1e-9 && n !== 0) ? n.toExponential(5) : String(Number(n.toPrecision(12)));
    if (t.includes('e')) return t.replace('.', ',');
    const [g, k] = t.split('.');
    return `${g.startsWith('-') ? '-' + rGruppen(g.slice(1)) : rGruppen(g)}${k ? ',' + k : ''}`;
}
// Eingabe wie getippt (z. B. „1.250,50“)
function rEingabe(roh) {
    const neg = roh.startsWith('-'); const [g, k] = roh.replace('-', '').split('.');
    return `${neg ? '-' : ''}${rGruppen(g)}${roh.includes('.') ? ',' + k : ''}`;
}
const rAnzeige = (r) => (r.eingabe !== null ? rEingabe(r.eingabe) : rText(r.wert));
const rAktuell = (r) => (r.eingabe !== null ? Number(r.eingabe) : r.wert);

ANSICHTEN.rechner = (p) => {
    const r = p.r || (p.r = { eingabe: null, wert: 0, speicher: null, op: null });
    const k = (t, cls = '', arg = t) => `<div class="r-taste ${cls} ${r.op === t && r.eingabe === null ? 'aktiv' : ''}" data-act="rechner" data-arg="${esc(arg)}">${esc(t)}</div>`;
    const text = rAnzeige(r); const lang = text.replace(/[^\d]/g, '').length;
    return {
        klasse: 'rechner', weiss: true,
        html: `<div class="r-anzeige" style="font-size:${lang > 9 ? 2.6 : lang > 6 ? 3.4 : 4.4}em">${esc(text)}</div>
            <div class="r-tasten">
                ${k(r.eingabe === null || r.eingabe === '0' ? 'AC' : 'C', 'hell', 'C')}${k('±', 'hell')}${k('%', 'hell')}${k('÷', 'op')}
                ${k('7')}${k('8')}${k('9')}${k('×', 'op')}
                ${k('4')}${k('5')}${k('6')}${k('−', 'op')}
                ${k('1')}${k('2')}${k('3')}${k('+', 'op')}
                ${k('0', 'null')}${k(',')}${k('=', 'op')}
            </div>`,
    };
};

function rechnerTaste(t) {
    const r = aktuell().p.r; if (!r) return;
    if (/^\d$/.test(t)) {
        if (r.eingabe === null || r.eingabe === '0') r.eingabe = t;
        else if (r.eingabe === '-0') r.eingabe = '-' + t;
        else if (r.eingabe.replace(/\D/g, '').length < 12) r.eingabe += t;
    } else if (t === ',') {
        if (r.eingabe === null) r.eingabe = '0.'; else if (!r.eingabe.includes('.')) r.eingabe += '.';
    } else if (t === 'C') {
        if (r.eingabe !== null && r.eingabe !== '0') r.eingabe = '0';
        else Object.assign(r, { eingabe: null, wert: 0, speicher: null, op: null });
    } else if (t === '±') {
        if (r.eingabe !== null) r.eingabe = r.eingabe.startsWith('-') ? r.eingabe.slice(1) : '-' + r.eingabe;
        else r.wert = -r.wert;
    } else if (t === '%') {
        const v = rAktuell(r);
        r.wert = r.speicher !== null && (r.op === '+' || r.op === '−') ? r.speicher * v / 100 : v / 100; r.eingabe = null;
    } else if (R_OPS[t] || t === '=') {
        const v = rAktuell(r);
        r.wert = r.op && r.eingabe !== null ? R_OPS[r.op](r.speicher, v) : v;
        r.speicher = t === '=' ? null : r.wert;
        r.op = t === '=' ? null : t; r.eingabe = null;
    }
    neuZeichnen();
}

aktionen.rechner = rechnerTaste;

TASTEN.rechner = (e) => {
    const map = { '+': '+', '-': '−', '*': '×', '/': '÷', Enter: '=', '=': '=', ',': ',', '.': ',', Delete: 'C', '%': '%' };
    if (/^\d$/.test(e.key)) { rechnerTaste(e.key); return true; }
    if (e.key === 'Backspace') {
        const r = aktuell().p.r;
        if (r && r.eingabe !== null) { r.eingabe = r.eingabe.slice(0, -1); if (r.eingabe === '' || r.eingabe === '-') r.eingabe = '0'; neuZeichnen(); }
        return true;
    }
    if (map[e.key]) { rechnerTaste(map[e.key]); return true; }
    return false;
};
