// Crew-Tablet: Übersicht, Mitglieder, Gebiete, Kasse, Ansagen. Daten kommen vom Server (ds_gangs:server:tablet), Rechte prüft der Server.
'use strict';

const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_gangs';
const $ = (s) => document.querySelector(s);
const esc = (v) => String(v ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const liste = (v) => (Array.isArray(v) ? v : v && typeof v === 'object' ? Object.values(v) : []);
const geld = (v) => `$ ${Math.floor(Number(v) || 0).toLocaleString('de-DE')}`;
const zahl = (v) => Math.round(Number(v) || 0).toLocaleString('de-DE');

async function nui(name, data = {}) {
    try {
        const r = await fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(data) });
        return await r.json();
    } catch { return null; }
}
async function call(name, ...args) { const r = await nui('call', { name, args }); return Array.isArray(r) ? r : [false]; }

function zeitRel(t) {
    const s = Math.max(0, Date.now() / 1000 - Number(t || 0));
    if (s < 60) return 'gerade eben';
    if (s < 3600) return `vor ${Math.floor(s / 60)} Min.`;
    if (s < 86400) return `vor ${Math.floor(s / 3600)} Std.`;
    const d = Math.floor(s / 86400);
    return d === 1 ? 'gestern' : `vor ${d} Tagen`;
}

// Symbole (Linien, currentColor)
const I = {
    start: '<path d="M4 11.5 12 5l8 6.5V20h-5v-5H9v5H4z"/>',
    leute: '<circle cx="9" cy="8" r="3.2"/><path d="M3 19c.8-3.2 3.2-5 6-5s5.2 1.8 6 5"/><path d="M16 5.2a3 3 0 0 1 0 5.6M18 14c1.6.7 2.6 2.4 3 5"/>',
    gebiete: '<path d="M3 6.5 9 4l6 2.5L21 4v13.5L15 20l-6-2.5L3 20z"/><path d="M9 4v13.5M15 6.5V20"/>',
    kasse: '<rect x="3" y="6" width="18" height="13" rx="2.5"/><path d="M3 10h18"/><circle cx="16.5" cy="14.5" r="1.4"/>',
    ansagen: '<path d="M4 10v4a1 1 0 0 0 1 1h2l6 4V5L7 9H5a1 1 0 0 0-1 1z"/><path d="M17 9a4 4 0 0 1 0 6"/>',
    navi: '<path d="M12 21s-6.5-6-6.5-11a6.5 6.5 0 0 1 13 0c0 5-6.5 11-6.5 11z"/><circle cx="12" cy="10" r="2.3"/>',
    schild: '<path d="M12 2 4 5v6c0 5 3.4 9.4 8 11 4.6-1.6 8-6 8-11V5z"/>',
};
const ico = (n) => `<svg class="i" viewBox="0 0 24 24" aria-hidden="true">${I[n]}</svg>`;

const TABS = [['start', 'Übersicht'], ['leute', 'Mitglieder'], ['gebiete', 'Gebiete'], ['kasse', 'Kasse'], ['ansagen', 'Ansagen']];
const S = { d: null, tab: 'start', filter: 'einfluss' };

// ---------- Rahmen ----------
function rahmen() {
    const d = S.d || {}; const g = d.gang || {};
    document.documentElement.style.setProperty('--gang', g.hex || '#ff7a45');
    $('#emblem').innerHTML = `<svg viewBox="0 0 24 24">${I.schild}</svg>`;
    $('#gang').textContent = g.label || '–';
    $('#kuerzel').textContent = g.kuerzel ? `[${g.kuerzel}]` : '';
    $('#me-rang').textContent = d.rangName || '–';
    $('#me-info').textContent = `${d.online || 0} von ${liste(d.mitglieder).length} online`;
    const badge = { leute: liste(d.mitglieder).length, gebiete: liste(d.gebiete).filter((x) => x.unser).length, ansagen: liste(d.ansagen).length };
    $('#nav').innerHTML = TABS.map(([k, l]) => `<button class="nav ${k === S.tab ? 'active' : ''}" data-tab="${k}">${ico(k)}${l}${badge[k] ? `<span class="badge">${badge[k]}</span>` : ''}</button>`).join('');
    $('#titel').textContent = (TABS.find(([k]) => k === S.tab) || [, ''])[1];
}

function zeichnen() {
    rahmen();
    const v = $('#view');
    v.innerHTML = ({ start: vStart, leute: vLeute, gebiete: vGebiete, kasse: vKasse, ansagen: vAnsagen }[S.tab] || vStart)();
    v.scrollTop = 0;
}

// ---------- Übersicht ----------
function balken(wert, schwelle) {
    return `<div class="balken"><span style="width:${Math.min(100, Math.max(0, wert))}%"></span>${schwelle ? `<i class="schwelle" style="left:${schwelle}%"></i>` : ''}</div>`;
}

function vStart() {
    const d = S.d; const k = d.kasse || {};
    const gebiete = liste(d.gebiete);
    const unsere = gebiete.filter((x) => x.unser);
    const top = gebiete.filter((x) => x.eigen > 0).slice(0, 6);
    const ansage = liste(d.ansagen)[0];
    return `<div class="grid g4">
            <div class="card stat"><span class="k">Mitglieder</span><span class="v">${liste(d.mitglieder).length}<small> / ${d.maxMitglieder}</small></span><span class="s">${d.online} online</span></div>
            <div class="card stat"><span class="k">Gebiete</span><span class="v">${unsere.length}</span><span class="s">${d.tags || 0} Tags an den Wänden</span></div>
            <div class="card stat"><span class="k">Bargeld</span><span class="v mono">${geld(k.bar)}</span><span class="s">Kasse im Versteck</span></div>
            <div class="card stat"><span class="k">Schwarzgeld</span><span class="v mono">${geld(k.schwarz)}</span><span class="s">Kasse im Versteck</span></div>
        </div>
        <div class="grid g2">
            <div class="card">
                <div class="card-kopf"><h2>Stärkster Einfluss</h2><button class="ghost klein" data-tab="gebiete">Alle Gebiete</button></div>
                ${top.length ? `<table class="tabelle"><tbody>${top.map((x) => `<tr><td>${esc(x.teil)}${x.unser ? ' <span class="chip unser">Euer Gebiet</span>' : ''}</td>
                    <td style="width:45%">${balken(x.eigen, d.besitzAb)}</td><td class="r mono">${Math.round(x.eigen)} %</td></tr>`).join('')}</tbody></table>`
                    : '<p class="hint">Noch kein Einfluss. Einfluss wächst durch Präsenz, Verkäufe im Gebiet und Tags – und verfällt, wenn ihr euch nicht blicken lasst.</p>'}
            </div>
            <div class="card">
                <div class="card-kopf"><h2>Letzte Ansage</h2><button class="ghost klein" data-tab="ansagen">Alle Ansagen</button></div>
                ${ansage ? `<div class="ansage"><div class="meta"><span>${esc(ansage.name)}</span><span>${esc(zeitRel(ansage.zeit))}</span></div><p>${esc(ansage.text)}</p></div>` : '<p class="hint">Noch keine Ansage.</p>'}
                <h2>Versteck</h2>
                ${d.versteck ? `<div class="zeile"><span class="hint" style="flex:1">Lager und Kasse sind im Versteck.</span><button class="ghost klein" data-navi="${d.versteck.x}|${d.versteck.y}|Versteck">${ico('navi')}Navi</button></div>`
                    : '<p class="hint">Ihr habt noch kein Versteck. Sucht euch einen Ort und sprecht das Team an.</p>'}
            </div>
        </div>`;
}

// ---------- Mitglieder ----------
function vLeute() {
    const d = S.d;
    const m = liste(d.mitglieder);
    const raenge = liste(d.raenge);
    const zeilen = m.map((x) => {
        const ich = x.citizenid === d.ich;
        const rang = d.boss && !ich
            ? `<select data-rang="${esc(x.citizenid)}" aria-label="Rang von ${esc(x.name)}">${raenge.map((r) => `<option value="${r.rang}" ${r.rang === x.rang ? 'selected' : ''}>${esc(r.name)}</option>`).join('')}</select>`
            : esc(x.rangName);
        const raus = d.verwalten && !ich && x.rang < d.rang ? `<button class="danger klein" data-raus="${esc(x.citizenid)}" data-name="${esc(x.name)}">Rauswerfen</button>` : '';
        return `<tr><td><span class="punkt ${x.online ? 'an' : ''}" title="${x.online ? 'online' : 'offline'}"></span>${esc(x.name)}${ich ? ' <span class="chip">du</span>' : ''}</td>
            <td>${rang}</td><td>${x.online ? 'online' : 'offline'}</td><td><div class="aktionen">${raus}</div></td></tr>`;
    }).join('');
    const offen = liste(d.einladungenOffen);
    return `<table class="tabelle"><thead><tr><th>Name</th><th>Rang</th><th>Status</th><th></th></tr></thead><tbody>${zeilen}</tbody></table>
        ${d.verwalten ? `<h2>Jemanden einladen</h2>
            <div class="grid g2">
                <div class="card"><b>Person neben dir</b><p class="hint">Steht direkt bei dir (bis ${String(d.einladenAbstand || 3).replace('.', ',')} m). Die Einladung landet in der Crew-App ihres Handys.</p>
                    <div><button class="primary" id="ein-nah">Person neben mir einladen</button></div></div>
                <div class="card"><b>Per Handynummer</b><p class="hint">Die Person muss ihr Handy dabeihaben.</p>
                    <div class="zeile"><input type="tel" id="ein-nr" maxlength="20" placeholder="Nummer" style="flex:1"><button class="primary" id="ein-nr-los">Einladen</button></div></div>
            </div>
            ${offen.length ? `<h2>Offene Einladungen <span class="count">${offen.length}</span></h2>
                <table class="tabelle"><tbody>${offen.map((e) => `<tr><td>${esc(e.name)}</td><td class="hint">von ${esc(e.von)} · ${esc(zeitRel(e.zeit))}</td>
                    <td><div class="aktionen"><button class="ghost klein" data-zurueck="${esc(e.citizenid)}">Zurückziehen</button></div></td></tr>`).join('')}</tbody></table>` : ''}`
            : `<p class="hint">Einladen und Rauswerfen können nur ${esc(d.verwaltenAb)} und Boss.</p>`}
        <h2>Gang verlassen</h2>
        <div class="zeile"><span class="hint" style="flex:1">${d.boss ? 'Als Boss musst du zuerst den Posten übergeben (Rang eines Mitglieds auf „Boss“ setzen).' : 'Zurück kommst du nur mit einer neuen Einladung.'}</span>
            <button class="danger" id="austreten" ${d.boss ? 'disabled' : ''}>Gang verlassen</button></div>`;
}

// ---------- Gebiete ----------
function vGebiete() {
    const d = S.d;
    let l = liste(d.gebiete);
    if (S.filter === 'einfluss') l = l.filter((x) => x.eigen > 0 || x.unser);
    if (S.filter === 'besetzt') l = l.filter((x) => x.besitzer);
    return `<div class="zeile"><div class="filter">${[['einfluss', 'Mit Einfluss'], ['besetzt', 'Besetzt'], ['alle', 'Alle']].map(([k, t]) => `<button class="${S.filter === k ? 'an' : ''}" data-filter="${k}">${t}</button>`).join('')}</div>
            <span class="hint" style="margin-left:auto">Ein Gebiet gehört euch ab ${d.besitzAb} % Einfluss, wenn ihr dort am stärksten seid (Strich im Balken).</span></div>
        <table class="tabelle"><thead><tr><th>Stadtteil</th><th>Kontrolle</th><th style="width:34%">Euer Einfluss</th><th class="r">%</th><th></th></tr></thead><tbody>
        ${l.map((x) => `<tr><td>${esc(x.teil)}</td>
            <td>${x.unser ? '<span class="chip unser">Euer Gebiet</span>' : x.besitzer ? `<span class="farbe" style="background:${esc(x.hex)}"></span>${esc(x.besitzer)}` : '<span class="hint">frei</span>'}</td>
            <td>${balken(x.eigen, d.besitzAb)}</td><td class="r mono">${Math.round(x.eigen)}</td>
            <td><div class="aktionen">${x.x ? `<button class="ghost klein" data-navi="${x.x}|${x.y}|${esc(x.teil)}" aria-label="Navi nach ${esc(x.teil)}">${ico('navi')}</button>` : ''}</div></td></tr>`).join('')
            || `<tr><td colspan="5" class="leer">${S.filter === 'einfluss' ? 'Noch nirgends Einfluss.' : 'Keine Gebiete.'}</td></tr>`}
        </tbody></table>`;
}

// ---------- Kasse ----------
function vKasse() {
    const d = S.d; const k = d.kasse || {};
    const b = liste(k.buchungen);
    return `<div class="grid g2">
            <div class="card stat"><span class="k">Bargeld</span><span class="v mono">${geld(k.bar)}</span></div>
            <div class="card stat"><span class="k">Schwarzgeld</span><span class="v mono">${geld(k.schwarz)}</span></div>
        </div>
        <div class="zeile"><span class="hint" style="flex:1">Ein- und Auszahlen nur vor Ort im Versteck. Auszahlen ab Rang „${esc(d.auszahlenAb || '')}“.</span>
            ${d.versteck ? `<button class="ghost klein" data-navi="${d.versteck.x}|${d.versteck.y}|Versteck">${ico('navi')}Navi zum Versteck</button>` : ''}</div>
        <h2>Buchungen <span class="count">${b.length}</span></h2>
        <table class="tabelle"><thead><tr><th>Wann</th><th>Wer</th><th>Art</th><th class="r">Betrag</th></tr></thead><tbody>
        ${b.map((x) => `<tr><td class="hint">${esc(zeitRel(x.zeit))}</td><td>${esc(x.name)}</td><td>${x.waehrung === 'bar' ? 'Bargeld' : 'Schwarzgeld'}</td>
            <td class="r mono ${x.art === 'ein' ? 'plus' : 'minus'}">${x.art === 'ein' ? '+' : '−'} ${geld(x.betrag)}</td></tr>`).join('') || '<tr><td colspan="4" class="leer">Noch keine Buchungen.</td></tr>'}
        </tbody></table>`;
}

// ---------- Ansagen ----------
function vAnsagen() {
    const d = S.d;
    const l = liste(d.ansagen);
    return `${d.verwalten ? `<div class="card"><b>Neue Ansage</b><p class="hint">Alle Mitglieder sehen sie hier; wer online ist, bekommt eine Mitteilung aufs Handy.</p>
            <textarea id="ansage-text" maxlength="300" placeholder="z. B. Treffen heute 21 Uhr im Versteck."></textarea>
            <div class="zeile"><span class="hint" id="ansage-zahl" style="flex:1">0 / 300</span><button class="primary" id="ansage-los">Senden</button></div></div>` : ''}
        ${l.map((a) => `<div class="ansage"><div class="meta"><span>${esc(a.name)} · ${esc(zeitRel(a.zeit))}</span>
            ${d.verwalten ? `<button class="ghost klein" data-ansage-weg="${a.id}">Löschen</button>` : ''}</div><p>${esc(a.text)}</p></div>`).join('')
            || '<p class="hint">Noch keine Ansagen.</p>'}`;
}

// ---------- Dialog / Meldungen ----------
function toast(text, art = '') {
    const t = document.createElement('div');
    t.className = `toast ${art}`; t.textContent = text;
    $('#toasts').appendChild(t);
    setTimeout(() => t.remove(), 3500);
}

function frage(titel, text, knopf, gefahr) {
    return new Promise((ok) => {
        $('#sheet-card').innerHTML = `<h3>${esc(titel)}</h3>${text ? `<p class="hint">${esc(text)}</p>` : ''}
            <div class="knoepfe"><button class="ghost" data-a="0">Abbrechen</button><button class="${gefahr ? 'danger' : 'primary'}" data-a="1">${esc(knopf)}</button></div>`;
        $('#sheet').classList.remove('hidden');
        const fertig = (w) => { $('#sheet').classList.add('hidden'); $('#sheet').onclick = null; ok(w); };
        $('#sheet').onclick = (e) => { const b = e.target.closest('[data-a]'); if (b) fertig(b.dataset.a === '1'); else if (e.target.id === 'sheet') fertig(false); };
        $('#sheet-card [data-a="1"]').focus();
    });
}

async function neuLaden() {
    const r = await nui('neu');
    if (Array.isArray(r) && r[0]) { S.d = r[1]; zeichnen(); return true; }
    toast((Array.isArray(r) && r[1]) || 'Keine Verbindung.', 'fehler');
    return false;
}

async function ausfuehren(name, args, erfolg) {
    const [ok, msg] = await call(name, ...args);
    if (!ok) { toast(msg || 'Nicht möglich.', 'fehler'); return false; }
    if (erfolg) toast(erfolg, 'ok');
    await neuLaden();
    return true;
}

// ---------- Ereignisse ----------
document.addEventListener('click', async (e) => {
    const t = e.target.closest('button');
    if (!t || t.disabled) return;
    if (t.dataset.tab) { S.tab = t.dataset.tab; zeichnen(); return; }
    if (t.dataset.filter) { S.filter = t.dataset.filter; zeichnen(); return; }
    if (t.dataset.navi) { const [x, y, name] = t.dataset.navi.split('|'); nui('wegpunkt', { x, y, name }); return; }
    if (t.id === 'close') return nui('schliessen');
    if (t.id === 'neu') { if (await neuLaden()) toast('Aktualisiert.', 'ok'); return; }
    if (t.dataset.raus) {
        if (!(await frage(`${t.dataset.name} rauswerfen?`, 'Die Person verliert sofort den Zugang zu Lager, Kasse und Tablet.', 'Rauswerfen', true))) return;
        return ausfuehren('rauswerfen', [t.dataset.raus], 'Rausgeworfen.');
    }
    if (t.dataset.zurueck) return ausfuehren('einladungZurueck', [t.dataset.zurueck], 'Einladung zurückgezogen.');
    if (t.dataset.ansageWeg) {
        if (!(await frage('Ansage löschen?', '', 'Löschen', true))) return;
        return ausfuehren('ansageLoeschen', [Number(t.dataset.ansageWeg)]);
    }
    if (t.id === 'ein-nah') {
        const r = await nui('nachbar');
        if (!Array.isArray(r) || !r[0]) return toast('Niemand steht direkt neben dir.', 'fehler');
        if (!(await frage('Einladen?', `Die Person ${Number(r[2] || 0).toFixed(1).replace('.', ',')} m neben dir bekommt eine Einladung in ihre Crew-App.`, 'Einladen'))) return;
        return ausfuehren('einladen', ['nah', r[1]], 'Einladung gesendet.');
    }
    if (t.id === 'ein-nr-los') {
        const nr = $('#ein-nr').value.trim();
        if (!nr) return toast('Nummer eingeben.', 'fehler');
        return ausfuehren('einladen', ['nummer', nr], 'Einladung gesendet.');
    }
    if (t.id === 'austreten') {
        if (!(await frage('Gang verlassen?', 'Zurück kommst du nur mit einer neuen Einladung.', 'Verlassen', true))) return;
        const [ok, msg] = await call('austreten');
        if (!ok) return toast(msg || 'Nicht möglich.', 'fehler');
        return nui('schliessen');
    }
    if (t.id === 'ansage-los') {
        const text = $('#ansage-text').value.trim();
        if (text.length < 3) return toast('Text fehlt.', 'fehler');
        return ausfuehren('ansage', [text], 'Ansage gesendet.');
    }
});

document.addEventListener('change', async (e) => {
    const s = e.target.closest('select[data-rang]');
    if (!s) return;
    const neu = Number(s.value);
    const r = liste(S.d.raenge).find((x) => x.rang === neu) || {};
    const boss = neu === Math.max(...liste(S.d.raenge).map((x) => x.rang));
    const ja = await frage(boss ? 'Boss übergeben?' : `Rang auf „${r.name}“ setzen?`, boss ? 'Du wirst Rechte Hand und kannst das nicht selbst rückgängig machen.' : '', boss ? 'Übergeben' : 'Setzen', boss);
    if (!ja) return zeichnen();
    if (!(await ausfuehren('rang', [s.dataset.rang, neu], 'Rang geändert.'))) zeichnen();
});

document.addEventListener('input', (e) => {
    if (e.target.id === 'ansage-text') $('#ansage-zahl').textContent = `${e.target.value.length} / 300`;
});

document.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape' || $('#app').classList.contains('hidden')) return;
    if (!$('#sheet').classList.contains('hidden')) { $('#sheet [data-a="0"]').click(); return; }
    nui('schliessen');
});

window.addEventListener('message', (e) => {
    const m = e.data || {};
    if (m.aktion === 'oeffnen') {
        S.d = m.daten || {}; S.tab = 'start';
        $('#sheet').classList.add('hidden');
        $('#app').classList.remove('hidden');
        zeichnen();
    } else if (m.aktion === 'schliessen') {
        $('#app').classList.add('hidden');
    }
});

setInterval(() => { const d = new Date(); $('#clock').textContent = `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`; }, 1000);
