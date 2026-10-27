// Firmen: Branchenbuch (Bewertungen, geöffnet, Navi), Jobbörse mit Bewerbung, eigene Bewerbungen und „Mein Betrieb“ fürs Personal
// (Kundenaufträge annehmen, Bons, Bewerbungen beantworten). Logik und Rechte in ds_firmen. Ca. 0,3 MB je Aktualisierung.
'use strict';

APPS.firmen = { name: 'Firmen', klasse: 'g-firmen', icon: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M3 21V8l6-4v4l6-4v5h6v12zm3-3h2v-3H6zm0-5h2v-2H6zm5 5h2v-3h-2zm0-5h2v-2h-2zm5 5h2v-3h-2zm0-5h2v-2h-2z"/></svg>' };

const FI = { d: null, tab: 'verzeichnis', suche: '', profil: null, betrieb: null, npc: null, bew: null, bons: null };
const FSTATUS = { offen: ['Eingegangen', 'grau'], gespraech: ['Gespräch', 'blau'], angenommen: ['Zusage', 'gruen'], abgelehnt: ['Absage', 'rot'], zurueckgezogen: ['Zurückgezogen', 'grau'] };
const BONSTATUS = { offen: 'Neu', zubereitung: 'In Arbeit', fertig: 'Fertig', serviert: 'Serviert' };
const sterneText = (b) => (b && b.anzahl ? `<span class="ico-inline" style="color:var(--gelb, #ffd60a)">${I.stern}</span> ${String(b.schnitt).replace('.', ',')} (${b.anzahl})` : 'noch keine Bewertung');
const proStunde = (lohn10) => `${geld(lohn10 * 6)}/Std.`;

function fiKopf(titel, rechts = '<button class="link" data-act="firmenNeu">Aktualisieren</button>') {
    return `<div class="kopf"><div class="zeile"><span></span>${rechts}</div><h1>${esc(titel)}</h1></div>`;
}

function fiVerzeichnis() {
    const q = FI.suche.trim().toLowerCase();
    const l = liste(FI.d.verzeichnis).filter((f) => !q || f.name.toLowerCase().includes(q) || (f.branche || '').toLowerCase().includes(q));
    return `<div class="suche"><span class="ico-inline">${I.lupe}</span><input id="fi-suche" placeholder="Name oder Branche" value="${esc(FI.suche)}" autocomplete="off"></div>
        ${l.length ? `<div class="gruppe">${l.map((f) => `<div class="reihe" data-act="firmaZeigen" data-arg="${f.id}">
            <div class="label"><b>${esc(f.name)}</b><small>${esc(f.branche)} · ${sterneText(f.bewertung)}</small></div>
            ${f.stellen ? `<span class="chip blau">${f.stellen} ${f.stellen === 1 ? 'Job' : 'Jobs'}</span>` : ''}<span class="chip ${f.offen ? 'gruen' : 'grau'}">${f.offen ? 'Geöffnet' : 'Geschlossen'}</span></div>`).join('')}</div>`
        : `<div class="leer"><b>Nichts gefunden</b>${q ? 'Anderen Suchbegriff versuchen.' : 'Noch keine Firmen in der Stadt.'}</div>`}`;
}

function fiJobs() {
    const l = liste(FI.d.stellen);
    return l.length ? `<div class="gruppe">${l.map((s) => `<div class="reihe" data-act="firmaStelle" data-arg="${s.id}"><div class="label"><b>${esc(s.titel)}</b>
            <small>${esc(s.firmaName)} · ${esc(s.branche)}${s.rolle ? ` · ${proStunde(s.rolle.lohn)}` : ''}</small></div><span class="pfeil"></span></div>`).join('')}</div>
            <div class="gruppe-fuss">Mit der Bewerbung gehen dein Name und deine Handynummer an die Firma. Die Antwort kommt per Mail.</div>`
        : '<div class="leer"><b>Keine offenen Stellen</b>Gerade sucht keine Firma Personal.</div>';
}

function fiBewerbungen() {
    const l = liste(FI.d.bewerbungen);
    return l.length ? `<div class="gruppe">${l.map((b) => {
        const st = FSTATUS[b.status] || [b.status, 'grau'];
        const laeuft = b.status === 'offen' || b.status === 'gespraech';
        return `<div class="reihe" ${laeuft ? `data-act="firmaZurueckziehen" data-arg="${b.id}"` : 'style="cursor:default"'}><div class="label"><b>${esc(b.titel)}</b>
            <small>${esc(b.firmaName)} · ${esc(zeitRelativ(b.zeit))}${b.antwort ? ` · ${esc(b.antwort)}` : ''}</small></div><span class="chip ${st[1]}">${esc(st[0])}</span></div>`;
    }).join('')}</div><div class="gruppe-fuss">Laufende Bewerbung antippen, um sie zurückzuziehen. Höchstens drei laufen gleichzeitig.</div>`
        : '<div class="leer"><b>Keine Bewerbungen</b>Offene Stellen findest du unter „Jobs“.</div>';
}

function fiBetriebe() {
    const l = liste(FI.d.betriebe);
    return `<div class="gruppe">${l.map((f) => `<div class="reihe" data-act="firmaBetrieb" data-arg="${f.id}"><div class="label"><b>${esc(f.name)}</b><small>${f.inhaber ? 'Inhaber/in' : 'Mitarbeiter/in'}</small></div>
        <span class="chip ${f.dienst ? 'gruen' : 'grau'}">${f.dienst ? 'Im Dienst' : 'Außer Dienst'}</span><span class="pfeil"></span></div>`).join('')}</div>`;
}

ANSICHTEN.firmen = (p) => {
    if (p.fehler) return { html: `${fiKopf('Firmen', '<span></span>')}<div class="leer"><b>Keine Verbindung</b>${esc(p.fehler)}</div>` };
    const tabs = [['verzeichnis', 'Branchenbuch'], ['jobs', 'Jobs'], ['bewerbungen', 'Bewerbungen']];
    if (liste(FI.d.betriebe).length) tabs.push(['betrieb', 'Mein Betrieb']);
    if (!tabs.find(([k]) => k === FI.tab)) FI.tab = 'verzeichnis';
    const inhalt = { verzeichnis: fiVerzeichnis, jobs: fiJobs, bewerbungen: fiBewerbungen, betrieb: fiBetriebe }[FI.tab]();
    return {
        html: `${fiKopf('Firmen')}<div class="inhalt">
            <div class="chips">${tabs.map(([k, l]) => `<button class="${FI.tab === k ? 'an' : ''}" data-act="firmenTab" data-arg="${k}">${l}</button>`).join('')}</div>${inhalt}</div>`,
        nachher(el) {
            const s = el.querySelector('#fi-suche');
            if (s) s.addEventListener('input', () => { FI.suche = s.value; const pos = s.selectionStart; neuZeichnen(); const n = $('#fi-suche'); n.focus(); n.setSelectionRange(pos, pos); });
        },
    };
};

ANSICHTEN.firmaProfil = () => {
    const f = FI.profil;
    if (!f) return { html: '<div class="leer">Firma nicht gefunden.</div>' };
    const st = liste(f.stellenListe), bw = liste(f.bewertungen);
    return {
        html: `${kopfZurueck('Firmen')}<div class="inhalt">
            <h1 style="font-size:1.6em;margin:0 0 0.15em">${esc(f.name)}</h1>
            <div class="gruppe-fuss" style="margin:0 0 0.8em;padding:0">${esc(f.branche)}${f.flaeche ? ` · ${esc(f.flaeche)}` : ''}</div>
            <div class="gruppe">
                <div class="reihe" style="cursor:default"><div class="label">Status</div><span class="chip ${f.offen ? 'gruen' : 'grau'}">${f.offen ? 'Geöffnet' : 'Geschlossen'}</span></div>
                ${f.zeiten ? `<div class="reihe" style="cursor:default"><div class="label">Öffnungszeiten</div><span class="wert">${esc(f.zeiten)}</span></div>` : ''}
                <div class="reihe" style="cursor:default"><div class="label">Kundenbewertung</div><span class="wert">${sterneText(f.bewertung)}</span></div>
                <div class="reihe" style="cursor:default"><div class="label">Ruf</div><span class="wert">${f.ruf} von 100</span></div>
                ${f.ort ? `<div class="reihe blau" data-act="wegpunkt" data-arg="${f.ort.x}|${f.ort.y}|${esc(f.name)}">Navi hierher</div>` : ''}
            </div>
            ${f.beschreibung ? `<div class="mail-text" style="margin:0 0 1.2em">${esc(f.beschreibung)}</div>` : ''}
            ${st.length ? `<div class="gruppe-titel">Offene Stellen</div><div class="gruppe">${st.map((s) => `<div class="reihe" data-act="firmaStelle" data-arg="${s.id}">
                <div class="label"><b>${esc(s.titel)}</b><small>${s.rolle ? `${esc(s.rolle.name)} · ${proStunde(s.rolle.lohn)}` : `seit ${esc(zeitRelativ(s.erstellt))}`}</small></div><span class="pfeil"></span></div>`).join('')}</div>` : ''}
            <div class="gruppe-titel">Neueste Bewertungen</div>
            ${bw.length ? `<div class="gruppe">${bw.map((b) => `<div class="reihe" style="cursor:default;align-items:flex-start"><div class="label"><b>${esc(b.name)} · ${b.sterne}/5</b>
                <small>${b.text ? `„${esc(b.text)}“ · ` : ''}${esc(zeitRelativ(b.zeit))}</small></div></div>`).join('')}</div>`
                : '<div class="gruppe-fuss" style="margin:0 0 1.2em">Noch keine Bewertungen. Bewerten kannst du nach einem Einkauf oder Besuch mit /bewerten.</div>'}
        </div>`,
    };
};

ANSICHTEN.firmaBewerben = (p) => {
    const s = p.stelle || {};
    return {
        html: `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck">Abbrechen</button><span class="titel">Bewerbung</span><button class="link" data-act="firmaSenden" data-arg="${s.id}" style="font-weight:600">Senden</button></div></div>
            <div class="inhalt" style="padding-top:0.6em">
                <div class="gruppe"><div class="reihe" style="cursor:default"><div class="label"><b>${esc(s.titel || '')}</b><small>${esc(s.firmaName || '')}${s.rolle ? ` · ${esc(s.rolle.name)} · ${proStunde(s.rolle.lohn)}` : ''}</small></div></div></div>
                <div class="mail-text" style="margin:0 0 0.8em">${esc(s.text || '')}</div>
                <textarea id="fi-text" class="notiz-text" maxlength="1500" placeholder="Ein paar Sätze über dich: Erfahrung, wann du arbeiten kannst, warum diese Stelle (mind. 40 Zeichen)"></textarea>
            </div>`,
        nachher(el) { setTimeout(() => el.querySelector('#fi-text').focus(), 80); },
    };
};

// ---------------------------------------------------------------- Mein Betrieb
ANSICHTEN.firmaBetrieb = () => {
    const b = FI.betrieb || {};
    return {
        html: `${kopfZurueck('Firmen', '<button class="link" data-act="firmaBetriebNeu">Aktualisieren</button>')}<div class="inhalt">
            <h1 style="font-size:1.6em;margin:0 0 0.15em">${esc(b.name || '')}</h1>
            <div class="gruppe-fuss" style="margin:0 0 0.8em;padding:0">${esc(b.branche || '')} · Ruf ${b.ruf ?? 0} von 100</div>
            <div class="gruppe">
                <div class="reihe" style="cursor:default"><div class="label">Dienst</div><span class="chip ${b.dienst ? 'gruen' : 'grau'}">${b.dienst ? 'Im Dienst' : 'Außer Dienst'}</span></div>
                <div class="reihe" style="cursor:default"><div class="label">Geschäft</div><span class="chip ${b.offen ? 'gruen' : 'grau'}">${b.offen ? 'Geöffnet' : 'Geschlossen'}</span></div>
                ${b.konto != null ? `<div class="reihe" style="cursor:default"><div class="label">Firmenkonto</div><span class="wert">${geld(b.konto)}</span></div>` : ''}
            </div>
            <div class="gruppe">
                ${b.npc ? `<div class="reihe" data-act="firmaNpc"><div class="label">Kundenaufträge</div>${b.angebote ? `<span class="chip blau">${b.angebote} neu</span>` : ''}<span class="pfeil"></span></div>` : ''}
                ${b.gastro ? '<div class="reihe" data-act="firmaBons"><div class="label">Bons (Service und Küche)</div><span class="pfeil"></span></div>' : ''}
                ${b.personal ? `<div class="reihe" data-act="firmaBew"><div class="label">Bewerbungen</div>${b.bewerbungen ? `<span class="chip blau">${b.bewerbungen} offen</span>` : ''}<span class="pfeil"></span></div>` : ''}
            </div>
            <div class="gruppe-fuss">Dienst beginnst du vor Ort. Geld, Personal und Lager verwaltest du am Büro-PC oder Tablet.</div>
        </div>`,
    };
};

ANSICHTEN.firmaNpc = () => {
    const d = FI.npc || {};
    const an = liste(d.angebote), lauf = liste(d.laufend);
    return {
        html: `${kopfZurueck(FI.betrieb ? FI.betrieb.name : 'Zurück', '<button class="link" data-act="firmaNpcNeu">Aktualisieren</button>')}<div class="inhalt">
            <h1 style="font-size:1.6em;margin:0 0 0.6em">Kundenaufträge</h1>
            <div class="gruppe-titel">Neue Anfragen</div>
            ${an.length ? `<div class="gruppe">${an.map((a) => `<div class="reihe" ${d.darf && d.dienst ? `data-act="firmaNpcAnnehmen" data-arg="${a.id}"` : 'style="cursor:default"'}><div class="label"><b>${esc(a.titel)}</b>
                <small>${esc(a.art)} · ${a.frist} Min. Frist · noch ${Math.max(0, a.restMin)} Min. gültig</small></div><span class="wert">${geld(a.preis)}</span></div>`).join('')}</div>
                <div class="gruppe-fuss">${d.darf ? (d.dienst ? 'Antippen zum Annehmen – der Auftrag ist dann deiner.' : 'Annehmen geht nur im Dienst.') : 'Annehmen darf nur, wer das Recht dazu hat.'}</div>`
                : '<div class="gruppe-fuss" style="margin:0 0 1.2em">Gerade keine Anfragen. Neue kommen, solange jemand im Dienst ist.</div>'}
            <div class="gruppe-titel">Laufend</div>
            ${lauf.length ? `<div class="gruppe">${lauf.map((a) => `<div class="reihe" ${a.ort ? `data-act="wegpunkt" data-arg="${a.ort.x}|${a.ort.y}|${esc(a.titel)}"` : 'style="cursor:default"'}><div class="label"><b>${esc(a.titel)}</b>
                <small>${esc(a.fahrerName || '–')}${a.meiner ? ' (du)' : ''} · noch ${Math.max(0, a.restMin)} Min.</small></div>${a.ort ? '<span class="link" style="font-size:0.85em">Navi</span>' : ''}</div>`).join('')}</div>`
                : '<div class="gruppe-fuss" style="margin:0 0 1.2em">Keine laufenden Aufträge.</div>'}
            ${d.heute ? `<div class="gruppe-fuss">Heute ${d.heute.anzahl} von ${d.heute.max} Aufträgen, ${geld(d.heute.summe)} von ${geld(d.heute.maxSumme)}.</div>` : ''}
        </div>`,
    };
};

ANSICHTEN.firmaBons = () => {
    const l = liste((FI.bons || {}).bons).filter((b) => b.status === 'offen' || b.status === 'zubereitung' || b.status === 'fertig');
    return {
        html: `${kopfZurueck(FI.betrieb ? FI.betrieb.name : 'Zurück', '<button class="link" data-act="firmaBons">Aktualisieren</button>')}<div class="inhalt">
            <h1 style="font-size:1.6em;margin:0 0 0.6em">Bons</h1>
            ${l.length ? `<div class="gruppe">${l.map((b) => `<div class="reihe" style="cursor:default;align-items:flex-start"><div class="label"><b>Tisch ${b.tisch} · ${esc(b.flaeche)}</b>
                <small>${liste(b.positionen).map((x) => `${x.menge}× ${esc(x.label || x.item)}`).join(', ')}${b.gast_name ? ` · ${esc(b.gast_name)}` : ''}</small></div>
                <span class="chip ${b.status === 'fertig' ? 'gruen' : b.status === 'zubereitung' ? 'blau' : 'grau'}">${esc(BONSTATUS[b.status] || b.status)}</span></div>`).join('')}</div>
                <div class="gruppe-fuss">Aufnehmen, kochen und servieren am Tablet vor Ort.</div>`
                : '<div class="leer"><b>Keine offenen Bons</b>Alles serviert.</div>'}
        </div>`,
    };
};

ANSICHTEN.firmaBew = () => {
    const l = liste((FI.bew || {}).bewerbungen);
    return {
        html: `${kopfZurueck(FI.betrieb ? FI.betrieb.name : 'Zurück')}<div class="inhalt">
            <h1 style="font-size:1.6em;margin:0 0 0.6em">Bewerbungen</h1>
            ${l.length ? `<div class="gruppe">${l.map((b) => {
                const st = FSTATUS[b.status] || [b.status, 'grau'];
                const laeuft = b.status === 'offen' || b.status === 'gespraech';
                return `<div class="reihe" ${laeuft ? `data-act="firmaBewEntscheiden" data-arg="${b.id}"` : 'style="cursor:default"'} style="align-items:flex-start"><div class="label"><b>${esc(b.name)} · ${esc(b.titel)}</b>
                    <small style="white-space:pre-wrap">${esc(b.text)}</small>${b.nummer ? `<small>${esc(nummerHuebsch(b.nummer))}</small>` : ''}</div><span class="chip ${st[1]}">${esc(st[0])}</span></div>`;
            }).join('')}</div><div class="gruppe-fuss">Antippen: einladen, Zusage oder Absage – die Antwort geht per Mail. Eingestellt wird persönlich im Büro.</div>`
                : '<div class="leer"><b>Keine Bewerbungen</b>Stellen schreibt ihr am Büro-PC oder Tablet aus (Reiter „Stellen“).</div>'}
        </div>`,
    };
};

ANSICHTEN.firmaBewDetail = (p) => {
    const b = liste((FI.bew || {}).bewerbungen).find((x) => x.id === p.id);
    if (!b) return { html: '<div class="leer">Bewerbung nicht gefunden.</div>' };
    const st = FSTATUS[b.status] || [b.status, 'grau'];
    return {
        html: `${kopfZurueck('Bewerbungen')}<div class="inhalt">
            <h2 class="mail-titel" style="margin-top:0.2em">${esc(b.name)}</h2>
            <div class="gruppe-fuss" style="margin:0 0 0.8em;padding:0">${esc(b.titel)} · ${esc(zeitRelativ(b.zeit))} · <span class="chip ${st[1]}">${esc(st[0])}</span></div>
            <div class="mail-text" style="margin-bottom:1em">${esc(b.text)}</div>
            ${b.nummer ? `<div style="display:flex;gap:0.6em"><button class="knopf grau" data-act="anrufen" data-arg="${esc(b.nummer)}">Anrufen</button><button class="knopf grau" data-act="chat" data-arg="${esc(b.nummer)}">Nachricht</button></div>` : ''}
            ${b.status === 'offen' ? `<button class="knopf" data-act="firmaBewAntwort" data-arg="${b.id}|gespraech">Zum Gespräch einladen</button>` : ''}
            <button class="knopf gruen" data-act="firmaBewAntwort" data-arg="${b.id}|angenommen">Zusage</button>
            <button class="knopf rot" data-act="firmaBewAntwort" data-arg="${b.id}|abgelehnt">Absage</button>
            <div class="gruppe-fuss" style="margin-top:0.8em">Die Antwort geht per Mail an ${esc(b.name)}. Eingestellt wird persönlich im Büro (Personal → Einstellen).</div>
        </div>`,
    };
};

// ---------------------------------------------------------------- Laden und Aktionen
async function firmenLaden() {
    const [ok, d] = await server('firmen');
    if (!ok) return d || 'Keine Verbindung.';
    FI.d = d || {};
    return null;
}

async function firmaApi(aktion, daten = {}) {
    const [ok, r] = await server('firmaApi', aktion, FI.betrieb && FI.betrieb.id, daten);
    if (!ok) return { ok: false, meldung: r || 'Keine Verbindung.' };
    return r || { ok: false, meldung: 'Keine Verbindung.' };
}

APP_OEFFNEN.firmen = async () => {
    const fehler = await firmenLaden();
    oeffne('firmen', fehler ? { fehler } : {}, 'auf');
};

Object.assign(aktionen, {
    async firmenNeu() { const f = await firmenLaden(); if (f) return hinweis('Firmen', f); neuZeichnen(); },
    firmenTab(k) { FI.tab = k; neuZeichnen(); },
    async firmaZeigen(id) {
        const [ok, p] = await server('firmaProfil', Number(id));
        if (!ok) return hinweis('Firmen', p || 'Keine Verbindung.');
        FI.profil = p;
        oeffne('firmaProfil', {});
    },
    firmaStelle(id) {
        const s = liste(FI.d && FI.d.stellen).find((x) => x.id === Number(id));
        if (!s) return hinweis('Stelle', 'Diese Stelle ist nicht mehr ausgeschrieben.');
        oeffne('firmaBewerben', { stelle: s });
    },
    async firmaSenden(id) {
        const text = $('#fi-text').value.trim();
        if (text.length < 40) return hinweis('Zu kurz', 'Schreib bitte mindestens 40 Zeichen über dich.');
        const [ok, msg] = await server('firmaBewerben', Number(id), text);
        if (!ok) return hinweis('Nicht gesendet', msg || 'Bitte später erneut versuchen.');
        await firmenLaden();
        FI.tab = 'bewerbungen';
        // zurück zur Startseite der App (Profil und Formular schließen), dort „Bewerbungen“
        S.stapel.splice(S.stapel.findIndex((x) => x.name === 'firmen') + 1);
        rendern('zurueck');
        mitteilung({ app: 'firmen', titel: 'Bewerbung gesendet', text: esc(msg || 'Die Antwort kommt per Mail.'), dauer: 5000 });
    },
    async firmaZurueckziehen(id) {
        const a = await alertBox({ titel: 'Bewerbung zurückziehen?', knoepfe: [{ label: 'Abbrechen' }, { label: 'Zurückziehen', rot: true }] });
        if (a.i !== 1) return;
        const [ok, msg] = await server('firmaZurueckziehen', Number(id));
        if (!ok) return hinweis('Bewerbung', msg || 'Nicht möglich.');
        await firmenLaden(); neuZeichnen();
    },
    async firmaBetrieb(id) {
        FI.betrieb = { id: Number(id) };
        const r = await firmaApi('handy.betrieb');
        if (!r.ok) return hinweis('Mein Betrieb', r.meldung || 'Nicht möglich.');
        FI.betrieb = r.daten;
        oeffne('firmaBetrieb', {});
    },
    async firmaBetriebNeu() { const r = await firmaApi('handy.betrieb'); if (r.ok) { FI.betrieb = r.daten; neuZeichnen(); } },
    async firmaNpc() {
        const r = await firmaApi('npc.liste');
        if (!r.ok) return hinweis('Kundenaufträge', r.meldung || 'Nicht möglich.');
        FI.npc = r.daten;
        oeffne('firmaNpc', {});
    },
    async firmaNpcNeu() { const r = await firmaApi('npc.liste'); if (r.ok) { FI.npc = r.daten; neuZeichnen(); } },
    async firmaNpcAnnehmen(id) {
        const a = liste(FI.npc && FI.npc.angebote).find((x) => x.id === Number(id)) || {};
        const w = await alertBox({ titel: 'Auftrag annehmen?', text: `${a.titel || ''} für ${geld(a.preis)} – du hast ${a.frist || '?'} Minuten Zeit.`, knoepfe: [{ label: 'Abbrechen' }, { label: 'Annehmen' }] });
        if (w.i !== 1) return;
        const r = await firmaApi('npc.annehmen', { id: Number(id) });
        if (!r.ok) return hinweis('Kundenauftrag', r.meldung || 'Nicht möglich.');
        mitteilung({ app: 'firmen', titel: 'Auftrag angenommen', text: esc(r.meldung || 'Ziel ist auf der Karte markiert.'), dauer: 5000 });
        await aktionen.firmaNpcNeu();
    },
    async firmaBons() {
        const r = await firmaApi('gastro.daten');
        if (!r.ok) return hinweis('Bons', r.meldung || 'Nicht möglich.');
        FI.bons = r.daten;
        if (aktuell().name === 'firmaBons') neuZeichnen(); else oeffne('firmaBons', {});
    },
    async firmaBew() {
        const r = await firmaApi('stellen.liste');
        if (!r.ok) return hinweis('Bewerbungen', r.meldung || 'Nicht möglich.');
        FI.bew = r.daten;
        if (aktuell().name === 'firmaBew') neuZeichnen(); else oeffne('firmaBew', {});
    },
    firmaBewEntscheiden(id) { oeffne('firmaBewDetail', { id: Number(id) }); },
    async firmaBewAntwort(arg) {
        const [id, status] = String(arg).split('|');
        const titel = { gespraech: 'Zum Gespräch einladen', angenommen: 'Zusage schicken', abgelehnt: 'Absage schicken' }[status];
        const text = await alertBox({ titel, text: status === 'abgelehnt' ? 'Kurze Begründung (optional)' : 'Wann und wo ihr euch trefft (optional)', eingabe: { max: 300, platzhalter: 'Nachricht' },
            knoepfe: [{ label: 'Abbrechen' }, { label: 'Senden', rot: status === 'abgelehnt' }] });
        if (text.i !== 1) return;
        const r = await firmaApi('bewerbung.entscheiden', { id: Number(id), status, antwort: text.wert || '' });
        if (!r.ok) return hinweis('Bewerbung', r.meldung || 'Nicht möglich.');
        zurueck();
        await aktionen.firmaBew();
    },
});
