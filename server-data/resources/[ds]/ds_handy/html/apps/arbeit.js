// Arbeit: Job und Dienst, Laufbahn und Beförderung (ds_karriere), Bewerbungen und Stellenangebote, Firma (ds_firmen), Immobilien (ds_immobilien)
'use strict';

APPS.arbeit = { name: 'Arbeit', klasse: 'g-arbeit', icon: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M9 3h6a2 2 0 0 1 2 2v2h3a2 2 0 0 1 2 2v4h-8v-1h-4v1H2V9a2 2 0 0 1 2-2h3V5a2 2 0 0 1 2-2zm0 2v2h6V5zM2 14.5h8V16h4v-1.5h8V19a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2z"/></svg>' };

const ARBEIT = { d: null, k: null };
const BSTATUS = { offen: 'Eingegangen', gespraech: 'Einladung zum Gespräch', angenommen: 'Zusage', abgelehnt: 'Absage', zurueckgezogen: 'Zurückgezogen' };
const okIcon = (ok) => `<span class="ico-inline" style="color:${ok ? 'var(--gruen)' : 'var(--text3)'}">${ok ? I.haken : I.kreis}</span>`;

ANSICHTEN.arbeit = (p) => {
    if (p.fehler) return { html: `<div class="kopf"><h1>Arbeit</h1></div><div class="leer"><b>Keine Verbindung</b>${esc(p.fehler)}</div>` };
    const d = ARBEIT.d || {}; const j = d.job || {};
    const k = ARBEIT.k || {}; const lb = k.laufbahn;
    const bew = liste(k.bewerbungen);
    const immo = liste(d.immobilien);
    let laufbahn = '';
    if (lb) {
        const anf = liste(lb.anforderungen);
        laufbahn = `<div class="gruppe-titel">Laufbahn · ${esc(lb.label || '')}</div><div class="gruppe">
            <div class="reihe" style="cursor:default"><div class="label"><b>${esc(lb.rangName || '')}</b><small>${lb.stunden ?? 0} Dienststunden</small></div>${lb.max ? '<span class="chip gruen">Höchster Rang</span>' : ''}</div>
            ${lb.max ? '' : `<div class="reihe" style="cursor:default"><div class="label">Nächster Rang<small>${esc(lb.zielName || '')}${lb.nurChef ? ' · nur durch die Leitung' : ''}</small></div></div>
            ${anf.map((a) => `<div class="reihe" style="cursor:default">${okIcon(a.ok)}<div class="label">${esc(a.label)}</div><span class="wert">${a.ist} / ${a.soll}</span></div>`).join('')}
            ${lb.theorie ? `<div class="reihe" style="cursor:default">${okIcon(!!lb.theorie.bestanden)}<div class="label">${esc(lb.theorie.label)}<small>Theorie im Karriere-Tablet</small></div></div>` : ''}
            ${lb.praxis ? `<div class="reihe" style="cursor:default">${okIcon(!!lb.praxis.bestanden)}<div class="label">Praktische Prüfung<small>Prüfer ab ${esc(lb.praxis.prueferRang || '')}</small></div></div>` : ''}
            ${lb.befoerderbar ? '<div class="reihe" style="cursor:default;color:var(--gruen)"><div class="label"><b>Alle Voraussetzungen erfüllt</b><small>Die Beförderung spricht deine Leitung aus.</small></div></div>' : ''}`}
        </div>`;
    }
    return {
        html: `<div class="kopf"><div class="zeile"><span></span><button class="link" data-act="arbeitNeu">Aktualisieren</button></div><h1>Arbeit</h1></div>
            <div class="inhalt">
                <div class="gruppe">
                    <div class="reihe" style="cursor:default"><div class="label"><b>${esc(j.label || 'Arbeitslos')}</b><small>${esc(j.rang || '')}${j.chef ? ' · Leitung' : ''}</small></div>
                        <span class="chip ${j.dienst ? 'gruen' : 'grau'}">${j.dienst ? 'Im Dienst' : 'Außer Dienst'}</span></div>
                </div>
                ${laufbahn}
                <div class="gruppe-titel">Bewerbungen</div>
                <div class="gruppe">
                    ${bew.map((b) => `<div class="reihe" ${b.status === 'offen' ? `data-act="arbeitZurueckziehen" data-arg="${b.id}"` : 'style="cursor:default"'}><div class="label"><b>${esc(b.label)}</b><small>${esc(b.datum || '')}${b.antwort ? ` · ${esc(b.antwort)}` : ''}</small></div>
                        <span class="chip ${b.status === 'angenommen' ? 'gruen' : b.status === 'abgelehnt' ? 'rot' : b.status === 'gespraech' ? 'blau' : 'grau'}">${esc(BSTATUS[b.status] || b.status)}</span></div>`).join('')}
                    <div class="reihe blau" data-act="arbeitStellen">Stellenangebote ansehen</div>
                </div>
                ${d.firma ? `<div class="gruppe-titel">Firma</div><div class="gruppe"><div class="reihe" style="cursor:default"><div class="label"><b>${esc(d.firma.name)}</b><small>${d.firma.inhaber ? 'Inhaber/in' : 'Mitarbeiter/in'}</small></div>
                    <span class="chip ${d.firma.dienst ? 'gruen' : 'grau'}">${d.firma.dienst ? 'Im Dienst' : 'Außer Dienst'}</span></div></div>
                    <div class="gruppe-fuss">Dienst beginnst du im Büro der Firma.</div>` : ''}
                ${immo.length ? `<div class="gruppe-titel">Immobilien</div><div class="gruppe">${immo.map((o) => `<div class="reihe" ${o.x ? `data-act="wegpunkt" data-arg="${o.x}|${o.y}|${esc(o.name)}"` : ''}>
                    <div class="label"><b>${esc(o.name)}</b><small>${esc(o.adresse || '')} · ${o.art === 'miete' ? 'Miete' : 'Eigentum'}</small></div>${o.x ? '<span class="link" style="font-size:0.85em">Navi</span>' : ''}</div>`).join('')}</div>` : ''}
            </div>`,
    };
};

ANSICHTEN.arbeitStellen = () => {
    const st = liste((ARBEIT.k || {}).stellen);
    return {
        html: `${kopfZurueck('Arbeit')}<div class="inhalt"><h1 style="font-size:1.6em;margin:0 0 0.6em">Stellenangebote</h1>
            ${st.length ? `<div class="gruppe">${st.map((s) => `<div class="reihe ${s.offen && !s.meinJob ? '' : 'aus'}" data-act="arbeitStelle" data-arg="${esc(s.job)}"><div class="label"><b>${esc(s.label)}</b><small>${esc(s.beruf)}${s.meinJob ? ' · dein Arbeitgeber' : s.offen ? '' : ' · keine Bewerbungen'}</small></div><span class="pfeil"></span></div>`).join('')}</div>`
                : '<div class="leer"><b>Keine Angebote</b>Das Karriere-Portal ist gerade nicht erreichbar.</div>'}</div>`,
    };
};

ANSICHTEN.arbeitBewerben = (p) => {
    const s = liste((ARBEIT.k || {}).stellen).find((x) => x.job === p.job) || {};
    return {
        html: `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck">Abbrechen</button><span class="titel">Bewerbung</span><button class="link" data-act="arbeitSenden" data-arg="${esc(p.job)}" style="font-weight:600">Senden</button></div></div>
            <div class="inhalt" style="padding-top:0.6em">
                <div class="gruppe"><div class="reihe" style="cursor:default"><div class="label"><b>${esc(s.label || '')}</b><small>${esc(s.beruf || '')}</small></div></div></div>
                <div class="gruppe-fuss" style="margin-top:-0.4em">${esc(s.text || '')}</div>
                <textarea id="ab-text" class="notiz-text" maxlength="1500" placeholder="Ein paar Sätze über dich: Erfahrung, Verfügbarkeit, warum diese Stelle (mind. 40 Zeichen)"></textarea>
            </div>`,
        nachher(el) { setTimeout(() => el.querySelector('#ab-text').focus(), 80); },
    };
};

async function arbeitLaden() {
    const [[ok, d], k] = await Promise.all([server('arbeit'), post('karriere', {})]);
    if (!ok) return d || 'Keine Verbindung.';
    ARBEIT.d = d || {};
    ARBEIT.k = k && k.ok ? k.daten || {} : {};
    return null;
}

APP_OEFFNEN.arbeit = async () => {
    const fehler = await arbeitLaden();
    oeffne('arbeit', fehler ? { fehler } : {}, 'auf');
};

Object.assign(aktionen, {
    async arbeitNeu() { const f = await arbeitLaden(); if (f) return hinweis('Arbeit', f); neuZeichnen(); },
    arbeitStellen() { oeffne('arbeitStellen', {}); },
    arbeitStelle(job) { oeffne('arbeitBewerben', { job }); },
    async arbeitSenden(job) {
        const text = $('#ab-text').value.trim();
        if (text.length < 40) return hinweis('Zu kurz', 'Schreib bitte mindestens 40 Zeichen über dich.');
        const r = await post('karriere', { art: 'bewerben', job, text });
        if (!r || !r.ok) return hinweis('Nicht gesendet', (r && r.msg) || 'Bitte später erneut versuchen.');
        await arbeitLaden();
        S.stapel.splice(-2, 2);
        rendern('zurueck');
        mitteilung({ app: 'arbeit', titel: 'Bewerbung gesendet', text: esc(r.msg || 'Die Antwort kommt per Mail.'), dauer: 5000 });
    },
    async arbeitZurueckziehen(id) {
        const a = await alertBox({ titel: 'Bewerbung zurückziehen?', knoepfe: [{ label: 'Abbrechen' }, { label: 'Zurückziehen', rot: true }] });
        if (a.i !== 1) return;
        await post('karriere', { art: 'zurueckziehen', id: Number(id) });
        await arbeitLaden(); neuZeichnen();
    },
});
