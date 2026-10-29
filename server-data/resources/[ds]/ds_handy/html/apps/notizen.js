// Notizen: im iFruit-Konto gespeichert (bleiben beim Löschen der App oder Gerätewechsel erhalten). Erste Zeile = Titel.
'use strict';

APPS.notizen = { name: 'Notizen', klasse: 'g-notizen', icon: '<svg viewBox="0 0 24 24"><rect x="3" y="3" width="18" height="18" rx="3" fill="#fff"/><path d="M3 6a3 3 0 0 1 3-3h12a3 3 0 0 1 3 3v2H3z" fill="#ffd60a"/><path d="M6 12h12M6 15.5h12M6 19h8" stroke="#c7c7cc" stroke-width="1.2"/></svg>' };

const NOTIZEN = { liste: [] };
const notizTitel = (t) => (String(t || '').split('\n').find((z) => z.trim()) || 'Neue Notiz').trim().slice(0, 60);
const notizRest = (t) => String(t || '').split('\n').filter((z) => z.trim()).slice(1).join(' ').slice(0, 80);
function datumKurz(sek) {
    const d = new Date(sek * 1000);
    return new Date().toDateString() === d.toDateString() ? `${zwei(d.getHours())}:${zwei(d.getMinutes())}` : `${zwei(d.getDate())}.${zwei(d.getMonth() + 1)}.${String(d.getFullYear()).slice(2)}`;
}

ANSICHTEN.notizen = (p) => {
    const q = (p.suche || '').toLowerCase();
    const l = NOTIZEN.liste.filter((n) => !q || n.text.toLowerCase().includes(q));
    return {
        klasse: 'notizen-app',
        html: `<div class="kopf"><h1>Notizen</h1><div class="suche"><span class="ico-inline">${I.lupe}</span><input id="suche" placeholder="Suchen" value="${esc(p.suche || '')}"></div></div>
            <div class="inhalt">${l.length ? `<div class="gruppe">${l.map((n) => `<div class="reihe" data-act="notizOeffnen" data-arg="${n.id}"><div class="label"><b>${esc(notizTitel(n.text))}</b>
                <small>${esc(datumKurz(n.geaendert))}&nbsp;&nbsp;${esc(notizRest(n.text) || 'Kein weiterer Text')}</small></div></div>`).join('')}</div>`
            : `<div class="leer"><b>${q ? 'Keine Treffer' : 'Keine Notizen'}</b>${q ? '' : 'Tippe unten rechts, um eine Notiz zu schreiben.'}</div>`}</div>
            <div class="notiz-leiste"><span></span><span>${NOTIZEN.liste.length} Notiz${NOTIZEN.liste.length === 1 ? '' : 'en'}</span><button class="link" data-act="notizNeu" style="width:1.5em">${I.stift}</button></div>`,
    };
};

ANSICHTEN.notiz = (p) => {
    const n = NOTIZEN.liste.find((x) => String(x.id) === String(p.id));
    return {
        klasse: 'notizen-app',
        html: `<div class="kopf"><div class="zeile"><button class="link" data-act="notizZurueck"><span class="chev"></span>Notizen</button><span></span>
                <span style="display:flex;gap:1.2em">${n ? `<button class="link rot" data-act="notizLoeschen">Löschen</button>` : ''}<button class="link" data-act="notizZurueck" style="font-weight:600">Fertig</button></span></div></div>
            <div class="inhalt" style="display:flex;flex-direction:column"><div class="notiz-datum">${n ? esc(new Date(n.geaendert * 1000).toLocaleString('de-DE', { dateStyle: 'long', timeStyle: 'short' })) : ''}</div>
                <textarea id="notiz-text" class="notiz-text" maxlength="5000" placeholder="Notiz">${esc(n ? n.text : (p.vorlage || ''))}</textarea></div>`,
        nachher(el) { const t = el.querySelector('textarea'); if (!n) setTimeout(() => { t.focus(); t.selectionStart = t.selectionEnd = t.value.length; }, 80); },
    };
};

async function notizenLaden() {
    const [l] = await server('notizen');
    NOTIZEN.liste = liste(l);
}

APP_OEFFNEN.notizen = async () => {
    await notizenLaden();
    oeffne('notizen', {}, 'auf');
};

// Speichern beim Verlassen (wie iOS: kein extra Knopf nötig)
async function notizSichern() {
    const p = aktuell().p; const t = $('#notiz-text'); if (!t) return;
    const text = t.value; const alt = NOTIZEN.liste.find((x) => String(x.id) === String(p.id));
    if (alt ? alt.text === text : (!text.trim() || text === p.vorlage)) return; // Vorlage (z. B. „Telefonat mit …“) allein nicht speichern
    const [ok, id, zeit] = await server('notiz', { id: p.id, text });
    if (!ok) return hinweis('Notiz', id || 'Speichern nicht möglich.');
    if (!text.trim()) NOTIZEN.liste = NOTIZEN.liste.filter((x) => String(x.id) !== String(p.id));
    else if (alt) Object.assign(alt, { text, geaendert: zeit });
    else NOTIZEN.liste.unshift({ id, text, geaendert: zeit });
    NOTIZEN.liste.sort((a, b) => b.geaendert - a.geaendert);
    p.id = id;
}

Object.assign(aktionen, {
    notizNeu() { oeffne('notiz', {}); },
    notizOeffnen(id) { oeffne('notiz', { id: Number(id) }); },
    async notizZurueck() { await notizSichern(); zurueck(); },
    async notizLoeschen() {
        const p = aktuell().p;
        const r = await alertBox({ titel: 'Notiz löschen?', knoepfe: [{ label: 'Abbrechen' }, { label: 'Löschen', rot: true }] }); if (r.i !== 1) return;
        await server('notiz', { id: p.id, loeschen: true });
        NOTIZEN.liste = NOTIZEN.liste.filter((x) => String(x.id) !== String(p.id));
        zurueck();
    },
});

// Handy schließen oder Home-Taste: offene Notiz trotzdem sichern
const schliessenOhneNotiz = handler.schliessen;
handler.schliessen = (d) => { if (aktuelleAnsicht === 'notiz') notizSichern(); schliessenOhneNotiz(d); };
const heimOhneNotiz = aktionen.home;
aktionen.home = () => { if (aktuelleAnsicht === 'notiz') notizSichern(); heimOhneNotiz(); };
