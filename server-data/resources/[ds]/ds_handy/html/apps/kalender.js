// Kalender: Termine nach echter Uhrzeit (planbar über Spieltage hinweg), Erinnerung als Mitteilung. Im iFruit-Konto gespeichert.
'use strict';

APPS.kalender = { name: 'Kalender', klasse: 'g-kalender', icon: '<svg viewBox="0 0 24 24"><rect x="2" y="2" width="20" height="20" rx="4" fill="#fff"/><text x="12" y="8.3" text-anchor="middle" font-size="4.6" font-weight="700" fill="#ff3b30" font-family="Inter,Arial">KAL</text><text x="12" y="18.8" text-anchor="middle" font-size="10" font-weight="300" fill="#000" font-family="Inter,Arial">31</text></svg>' };

const KAL = { termine: [] };
const ERINNERUNGEN = [[0, 'Keine'], [5, '5 Minuten vorher'], [15, '15 Minuten vorher'], [30, '30 Minuten vorher'], [60, '1 Stunde vorher'], [120, '2 Stunden vorher'], [1440, '1 Tag vorher']];
const tagKey = (d) => `${d.getFullYear()}-${d.getMonth()}-${d.getDate()}`;
const termineAm = (d) => KAL.termine.filter((t) => tagKey(new Date(t.beginn * 1000)) === tagKey(d)).sort((a, b) => a.beginn - b.beginn);
const isoDatum = (d) => `${d.getFullYear()}-${zwei(d.getMonth() + 1)}-${zwei(d.getDate())}`;

ANSICHTEN.kalender = (p) => {
    const heute = new Date();
    const gewaehlt = p.tag ? new Date(p.tag) : heute;
    const monat = new Date(gewaehlt.getFullYear(), gewaehlt.getMonth() + (p.versatz || 0), 1);
    const erster = (monat.getDay() + 6) % 7; // Montag zuerst
    const tage = new Date(monat.getFullYear(), monat.getMonth() + 1, 0).getDate();
    const zellen = [];
    for (let i = 0; i < erster; i++) zellen.push('<div></div>');
    for (let t = 1; t <= tage; t++) {
        const d = new Date(monat.getFullYear(), monat.getMonth(), t);
        const cls = [tagKey(d) === tagKey(heute) ? 'heute' : '', tagKey(d) === tagKey(gewaehlt) && !p.versatz ? 'gewaehlt' : '', termineAm(d).length ? 'termin' : ''].join(' ');
        zellen.push(`<div class="kal-tag ${cls}" data-act="kalTag" data-arg="${d.getTime()}"><span>${t}</span></div>`);
    }
    const amTag = termineAm(gewaehlt);
    return {
        klasse: 'kalender-app',
        html: `<div class="kopf"><div class="zeile"><button class="link" data-act="kalMonat" data-arg="-1"><span class="chev"></span>${esc(MONATE[(monat.getMonth() + 11) % 12])}</button>
                <button class="link" data-act="kalHeute">Heute</button><button class="link" data-act="kalNeu" style="font-size:1.6em">+</button></div>
                <h1>${esc(MONATE[monat.getMonth()])} <span style="color:var(--rot)">${monat.getFullYear()}</span></h1></div>
            <div class="kal-raster kal-kopf">${['M', 'D', 'M', 'D', 'F', 'S', 'S'].map((x) => `<div>${x}</div>`).join('')}</div>
            <div class="kal-raster" data-swipe="kal">${zellen.join('')}</div>
            <div class="zeile" style="display:flex;justify-content:flex-end;padding:0 1.1em"><button class="link" data-act="kalMonat" data-arg="1">${esc(MONATE[(monat.getMonth() + 1) % 12])} ›</button></div>
            <div class="inhalt" style="padding-top:0.6em"><div class="gruppe-titel">${esc(gewaehlt.toLocaleDateString('de-DE', { weekday: 'long', day: 'numeric', month: 'long' }))}</div>
                ${amTag.length ? `<div class="gruppe">${amTag.map((t) => { const d = new Date(t.beginn * 1000); return `<div class="reihe kal-termin" data-act="kalBearbeiten" data-arg="${t.id}"><span class="kal-zeit">${zwei(d.getHours())}:${zwei(d.getMinutes())}</span>
                    <div class="label"><b>${esc(t.titel)}</b>${t.ort ? `<small>${esc(t.ort)}</small>` : ''}</div>${Number(t.erinnerung) ? `<span class="wert">${I.glocke.replace('<svg', '<svg style="width:0.9em;height:0.9em"')}</span>` : ''}</div>`; }).join('')}</div>`
                : '<div class="leer" style="padding:1.5em"><b style="font-size:1em">Keine Termine</b></div>'}
                <div class="gruppe-fuss" style="margin-top:-0.8em">Termine nutzen die echte Uhrzeit, nicht die Spielzeit.</div></div>`,
    };
};

ANSICHTEN.kalForm = (p) => {
    const t = p.id ? KAL.termine.find((x) => String(x.id) === String(p.id)) : null;
    const d = t ? new Date(t.beginn * 1000) : (() => { const x = p.tag ? new Date(p.tag) : new Date(); x.setHours(new Date().getHours() + 1, 0, 0, 0); return x; })();
    const er = t ? Number(t.erinnerung) : 15;
    return {
        html: `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck">Abbrechen</button><span class="titel">${t ? 'Termin bearbeiten' : 'Neuer Termin'}</span><button class="link" data-act="kalSpeichern" style="font-weight:600">${t ? 'Fertig' : 'Hinzufügen'}</button></div></div>
            <div class="inhalt" style="padding-top:1em">
                <div class="gruppe"><div class="reihe"><input id="kal-titel" class="feld-voll" maxlength="80" placeholder="Titel" value="${esc(t ? t.titel : '')}"></div>
                    <div class="reihe"><input id="kal-ort" class="feld-voll" maxlength="80" placeholder="Ort" value="${esc(t ? t.ort || '' : '')}"></div></div>
                <div class="gruppe"><div class="reihe"><div class="label">Datum</div><input type="date" id="kal-datum" class="feld-rechts" value="${isoDatum(d)}"></div>
                    <div class="reihe"><div class="label">Uhrzeit</div><input type="time" id="kal-zeit" class="feld-rechts" value="${zwei(d.getHours())}:${zwei(d.getMinutes())}"></div></div>
                <div class="gruppe"><div class="reihe"><div class="label">Erinnerung</div><select id="kal-erinnerung" class="feld-rechts">${ERINNERUNGEN.map(([v, l]) => `<option value="${v}" ${v === er ? 'selected' : ''}>${l}</option>`).join('')}</select></div></div>
                ${t ? `<div class="gruppe"><div class="reihe rot" data-act="kalLoeschen" data-arg="${t.id}">Termin löschen</div></div>` : ''}
            </div>`,
        nachher(el) { if (!t) setTimeout(() => el.querySelector('#kal-titel').focus(), 80); },
    };
};

APP_OEFFNEN.kalender = async () => {
    const [l] = await server('termine');
    KAL.termine = liste(l);
    oeffne('kalender', {}, 'auf');
};

Object.assign(aktionen, {
    kalTag(ms) { const p = aktuell().p; p.tag = Number(ms); p.versatz = 0; neuZeichnen(); },
    kalMonat(r) {
        const p = aktuell().p; const g = p.tag ? new Date(p.tag) : new Date();
        const ziel = new Date(g.getFullYear(), g.getMonth() + (p.versatz || 0) + Number(r), 1);
        p.tag = ziel.getTime(); p.versatz = 0; neuZeichnen();
    },
    kalHeute() { const p = aktuell().p; p.tag = null; p.versatz = 0; neuZeichnen(); },
    kalNeu() { oeffne('kalForm', { tag: aktuell().p.tag }); },
    kalBearbeiten(id) { oeffne('kalForm', { id: Number(id) }); },
    async kalSpeichern() {
        const p = aktuell().p;
        const [j, mo, ta] = ($('#kal-datum').value || '').split('-').map(Number);
        const [h, mi] = ($('#kal-zeit').value || '12:00').split(':').map(Number);
        if (!j) return hinweis('Kalender', 'Bitte ein Datum wählen.');
        const beginn = Math.floor(new Date(j, mo - 1, ta, h, mi).getTime() / 1000);
        const d = { id: p.id, titel: $('#kal-titel').value.trim(), ort: $('#kal-ort').value.trim() || undefined, beginn, erinnerung: Number($('#kal-erinnerung').value) };
        const [ok, id] = await server('termin', d);
        if (!ok) return hinweis('Kalender', id || 'Speichern nicht möglich.');
        KAL.termine = KAL.termine.filter((x) => String(x.id) !== String(id));
        KAL.termine.push({ id, titel: d.titel, ort: d.ort, beginn, erinnerung: d.erinnerung });
        zurueck();
        const k = aktuell(); if (k.name === 'kalender') { k.p.tag = beginn * 1000; k.p.versatz = 0; neuZeichnen(); }
    },
    async kalLoeschen(id) {
        const r = await alertBox({ titel: 'Termin löschen?', knoepfe: [{ label: 'Abbrechen' }, { label: 'Löschen', rot: true }] }); if (r.i !== 1) return;
        await server('termin', { id: Number(id), loeschen: true });
        KAL.termine = KAL.termine.filter((x) => String(x.id) !== String(id));
        zurueck();
    },
});

// Mitteilungen der Apps vom Server (z. B. Kalender-Erinnerung)
handler.appMitteilung = (d) => {
    const m = d.mitteilung || {};
    if (!APPS[m.app]) return;
    S.mitteilungen.push({ app: m.app, titel: m.titel, text: m.text, zeit: 'jetzt' });
    if (!(S.offen && aktuelleAnsicht === 'sperre')) mitteilung({ app: m.app, titel: m.titel, text: esc(m.text), stumm: m.stumm, dauer: 8000, ziel: m.app === 'kalender' ? APP_OEFFNEN.kalender : null });
    else neuZeichnen();
    if (!m.stumm) nachrichtenTon();
};
