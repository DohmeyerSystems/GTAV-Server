// Fleeca Banking-App: PIN beim Öffnen (PIN einer eigenen Karte), Übersicht, Zahlungen, Überweisen nur per Kontonummer,
// offene Zahlungen, Karten sperren, Kredite und Bonität ansehen. Daten und Prüfungen: ds_bank. Jeder Abruf kostet ca. 0,2 MB.
'use strict';

APPS.banking = { name: 'Fleeca', klasse: 'g-banking', icon: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 2 2.5 7v2h19V7zM4.5 10.5v7h2.5v-7zm5 0v7h2.5v-7h-2.5zm5 0v7H17v-7zm5 0v7H22v-7zM2.5 19v2.5h19V19z" transform="translate(0 0) scale(.96) translate(.5 .3)"/></svg>' };

const BANK = { d: null, pin: '', filter: 'Alle', ueb: { nr: '', empf: null, betrag: '', zweck: '' } };
const dollar = (v, vz = false) => { const n = Number(v) || 0; return `${n < 0 ? '−' : vz && n > 0 ? '+' : ''}$${Math.abs(n).toLocaleString('de-DE')}`; };
const bankDatum = (t) => new Date(t * 1000).toLocaleDateString('de-DE', { day: '2-digit', month: '2-digit', year: 'numeric' });
const bankNr = (v) => String(v || '').replace(/\D/g, '').slice(0, 12).replace(/(\d{4})(?=\d)/g, '$1 ');
const bankSrv = async (name, ...args) => { const r = await post('bank', { name, args }); if (r && r.fehler) { hinweis('Fleeca', r.fehler); return []; } return (r && r.r) || []; };

async function bankLaden() {
    const [d, grund] = await bankSrv('daten');
    BANK.d = d || null;
    return d ? null : grund;
}

function bankZeile(b) {
    return `<div class="fb-zeile"><span class="fb-ico ${b.betrag > 0 ? 'plus' : ''}">${b.betrag > 0 ? '↓' : '↑'}</span><div class="label"><b>${esc(b.titel)}</b><small>${esc(b.kat)} · ${bankDatum(b.t)}</small></div>
        <span class="betrag ${b.betrag > 0 ? 'plus' : ''}">${dollar(b.betrag, true)}</span></div>`;
}
function bankKopf(titel, zurueckLabel) {
    return `<div class="kopf"><div class="zeile">${zurueckLabel ? `<button class="link" data-act="zurueck">${esc(zurueckLabel)}</button>` : '<span></span>'}<button class="link" data-act="bankNeuLaden">Aktualisieren</button></div><h1 class="fb-titel">${esc(titel)}</h1></div>`;
}

ANSICHTEN.banking = (p) => {
    const d = BANK.d;
    if (!d) {
        return {
            klasse: 'fb-app code fb-pin',
            html: `<div class="fb-marke"><div class="fb-logo">FLEECA</div><b>FLEECA</b><small>ONLINE-BANKING</small></div>
                <h2>PIN eingeben</h2><div class="info">${esc(p.fehler || 'PIN deiner Bankkarte')}</div>
                <div class="punkte ${p.wackeln ? 'wackeln' : ''}">${[0, 1, 2, 3].map((i) => `<i class="${i < BANK.pin.length ? 'voll' : ''}"></i>`).join('')}</div>
                ${tastenfeld('bankZiffer')}<div class="fuss"><span></span><button data-act="${BANK.pin.length ? 'bankLoeschen' : 'home'}">${BANK.pin.length ? 'Löschen' : 'Abbrechen'}</button></div>`,
        };
    }
    const k = d.konto; const st = d.statistik; const a = d.auszahlung;
    return {
        klasse: 'fb-app',
        html: `${bankKopf('Übersicht')}<div class="inhalt">
            ${k.gefroren ? `<div class="fb-banner"><b>Eingefroren</b> Alle Ein- und Ausgänge gesperrt (${k.gefroren.von === 'mdt' ? 'über das MDT' : 'durch die Organisation'}).</div>` : ''}
            <div class="fb-guthaben"><small>${k.typ === 'firma' ? esc(k.name) : 'Privatkonto'} · ${esc(k.nr)}</small><span>${dollar(k.saldo)}</span>
                <div class="fb-fluss">${dollar(st.ein, true)} rein · ${dollar(-st.aus)} raus · 30 Tage</div>
                <div class="fb-knoepfe">${d.rechte.ueberweisen ? '<button data-act="bankOeffne" data-arg="bankUeberweisung">Überweisen</button>' : ''}<button data-act="bankOeffne" data-arg="bankZahlungen">Zahlungen</button></div></div>
            ${a && a.lohn > 0 && a.imDienst && !k.gefroren ? `<div class="fb-kachel"><small>Nächste Auszahlung</small><b>${Math.floor(a.naechste / 60)} min ${a.naechste % 60} s</b><em>Heute verdient ${dollar(a.heute)}</em></div>` : ''}
            <div class="fb-raster">
                ${d.offene ? `<div class="fb-kachel" data-act="bankOeffne" data-arg="bankOffen"><small>Offene Zahlungen</small><b>${dollar(d.offene.summe)}</b><em class="${d.offene.ueberfaellig ? 'rot' : ''}">${d.offene.ueberfaellig ? `${d.offene.ueberfaellig} überfällig` : 'Nichts überfällig'}</em></div>` : ''}
                ${d.kredite ? `<div class="fb-kachel" data-act="bankOeffne" data-arg="bankFinanzen"><small>Finanzierungen</small><b>${dollar(d.kredite.rest)}</b><em>${d.kredite.anzahl} laufend</em></div>` : ''}
                ${d.bonitaet ? `<div class="fb-kachel" data-act="bankOeffne" data-arg="bankBonitaet"><small>Bonität</small><b>${d.bonitaet.punkte}</b><em>${esc(d.bonitaet.stufe)}</em></div>` : ''}
                <div class="fb-kachel" data-act="bankOeffne" data-arg="bankKarten"><small>Konten & Karten</small><b>${(d.konten || []).length}</b><em>verwalten</em></div></div>
            <div class="gruppe-titel">Letzte Buchungen</div><div class="gruppe">${d.buchungen.slice(0, 8).map(bankZeile).join('') || '<div class="leer" style="padding:1.2em">Keine Buchungen.</div>'}</div>
        </div>`,
    };
};

ANSICHTEN.bankZahlungen = () => {
    const l = BANK.d.buchungen; const zahl = {}; l.forEach((b) => { zahl[b.kat] = (zahl[b.kat] || 0) + 1; });
    const kats = ['Alle', ...Object.keys(zahl)];
    const sicht = l.filter((b) => BANK.filter === 'Alle' || b.kat === BANK.filter);
    return { klasse: 'fb-app', html: `${bankKopf('Zahlungen', 'Übersicht')}<div class="inhalt">
        <div class="fb-filter">${kats.map((k) => `<button class="${BANK.filter === k ? 'an' : ''}" data-act="bankFilter" data-arg="${esc(k)}">${esc(k)} <i>${k === 'Alle' ? l.length : zahl[k]}</i></button>`).join('')}</div>
        <div class="gruppe">${sicht.map(bankZeile).join('') || '<div class="leer" style="padding:1.2em">Keine Buchungen.</div>'}</div></div>` };
};

ANSICHTEN.bankUeberweisung = () => {
    const d = BANK.d; const u = BANK.ueb;
    return {
        klasse: 'fb-app',
        html: `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck">Abbrechen</button><span class="titel">Überweisung</span><button class="link" data-act="bankSenden" style="font-weight:600">Senden</button></div></div>
            <div class="inhalt" style="padding-top:1em">
                <div class="gruppe-titel">Von</div><div class="gruppe"><div class="reihe"><div class="label"><b>${d.konto.typ === 'firma' ? esc(d.konto.name) : 'Privatkonto'}</b><small>${esc(d.konto.nr)}</small></div><span class="betrag">${dollar(d.konto.saldo)}</span></div></div>
                <div class="gruppe-titel">An Kontonummer</div>
                <div class="gruppe"><div class="reihe"><input id="bk-an" class="feld-voll fb-mono" inputmode="numeric" maxlength="14" placeholder="0000 0000 0000" value="${esc(u.nr)}"></div>
                    <div class="reihe" style="cursor:default"><div class="label" id="bk-name" style="color:${u.empf ? 'var(--gruen)' : 'var(--text2)'}">${u.empf ? `Empfänger: ${esc(u.empf.name)}${u.empf.gefroren ? ' (eingefroren)' : ''}` : 'Empfänger erscheint, sobald die Kontonummer stimmt.'}</div></div></div>
                ${(d.zuletzt || []).length ? `<div class="fb-filter">${d.zuletzt.map((z) => `<button data-act="bankZuletzt" data-arg="${esc(z.nr)}">${esc(z.name || z.nr)}</button>`).join('')}</div>` : ''}
                <div class="gruppe"><div class="reihe"><div class="label">Betrag ($)</div><input id="bk-betrag" type="number" min="1" step="1" class="feld-rechts" placeholder="0" value="${esc(u.betrag)}"></div>
                    <div class="reihe"><input id="bk-zweck" class="feld-voll" maxlength="120" placeholder="Verwendungszweck" value="${esc(u.zweck)}"></div></div>
                <div class="gruppe-fuss">Überweisungen gehen nur an eine Fleeca-Kontonummer (12 Ziffern). Der Empfänger muss nicht in der Stadt sein.</div>
            </div>`,
        nachher(el) {
            const an = el.querySelector('#bk-an');
            an.addEventListener('input', async () => {
                const v = bankNr(an.value); an.value = v; u.nr = v; u.empf = null;
                const roh = v.replace(/\D/g, '');
                const n = el.querySelector('#bk-name');
                if (roh.length < 12) { n.textContent = 'Empfänger erscheint, sobald die Kontonummer stimmt.'; n.style.color = 'var(--text2)'; return; }
                const [e] = await bankSrv('empfaenger', roh);
                u.empf = e || null;
                n.textContent = e ? `Empfänger: ${e.name}${e.gefroren ? ' (eingefroren)' : ''}` : 'Diese Kontonummer gibt es nicht.';
                n.style.color = e ? 'var(--gruen)' : 'var(--rot)';
            });
            el.querySelector('#bk-betrag').addEventListener('input', (e) => { u.betrag = e.target.value; });
            el.querySelector('#bk-zweck').addEventListener('input', (e) => { u.zweck = e.target.value; });
        },
    };
};

ANSICHTEN.bankOffen = () => {
    const o = BANK.d.offene;
    return { klasse: 'fb-app', html: `${bankKopf('Offene Zahlungen', 'Übersicht')}<div class="inhalt"><div class="gruppe">${o.liste.map((r) => `<div class="fb-zeile"><span class="fb-ico">§</span>
        <div class="label"><b>${esc(r.von)} – ${esc(r.grund)}</b><small>#${r.id} · ${bankDatum(r.t)}${r.alt >= 7 ? ' · überfällig' : ''}</small></div><button class="fb-knopf" data-act="bankZahlen" data-arg="${r.id}">${dollar(r.betrag)}</button></div>`).join('')
        || '<div class="leer" style="padding:1.2em">Keine offenen Rechnungen.</div>'}</div><div class="gruppe-fuss">Tippen zum Bezahlen vom Privatkonto.</div></div>` };
};

ANSICHTEN.bankKarten = () => {
    const d = BANK.d;
    return { klasse: 'fb-app', html: `${bankKopf('Konten & Karten', 'Übersicht')}<div class="inhalt">${(d.konten || []).map((k) => `<div class="gruppe-titel">${k.typ === 'firma' ? esc(k.name) : 'Privatkonto'}${k.aktiv ? ' · geöffnet' : ''}${k.gefroren ? ' · eingefroren' : ''}</div>
        <div class="gruppe"><div class="reihe"><div class="label"><b class="fb-mono">${esc(k.nr)}</b><small>${dollar(k.saldo)}</small></div>${!k.aktiv ? `<button class="fb-knopf" data-act="bankWechseln" data-arg="${esc(k.nr)}">Öffnen</button>` : ''}</div>
        ${k.karten.map((c) => `<div class="reihe"><div class="label"><b>Karte ···· ${esc(c.nummer.slice(-4))}</b><small>${esc(c.inhaber)} · ${c.status === 'gesperrt' ? 'gesperrt' : `gültig bis ${esc(c.gueltig)}`}</small></div>
            ${c.status === 'aktiv' ? `<button class="fb-knopf rot" data-act="bankSperren" data-arg="${c.id}">Sperren</button>` : ''}</div>`).join('')}
        ${k.typ === 'firma' && !(k.gefroren && k.gefroren_von === 'mdt') ? `<div class="reihe ${k.gefroren ? 'blau' : 'rot'}" data-act="bankFrieren" data-arg="${esc(k.nr)}|${k.gefroren ? '' : '1'}">${k.gefroren ? 'Konto freigeben' : 'Konto einfrieren'}</div>` : ''}</div>`).join('')}
        <div class="gruppe-fuss">Neue Karten und PIN-Änderungen gibt es am Bankschalter.</div></div>` };
};

ANSICHTEN.bankFinanzen = () => {
    const kr = BANK.d.kredite;
    return { klasse: 'fb-app', html: `${bankKopf('Finanzen', 'Übersicht')}<div class="inhalt"><div class="fb-kachel"><small>Restschuld</small><b>${dollar(kr.rest)}</b><em>${kr.anzahl} laufend</em></div>
        <div class="gruppe">${kr.liste.map((x) => `<div class="reihe"><div class="label"><b>${esc(x.zweck || 'Privatkredit')}</b><small>#${x.id} · Rate ${dollar(x.rate)}/Woche · ${esc(x.status)}${x.faellig && x.status === 'aktiv' ? ` · fällig ${bankDatum(x.faellig)}` : ''}</small></div><span class="betrag">${dollar(x.rest)}</span></div>`).join('')
        || '<div class="leer" style="padding:1.2em">Keine Kredite.</div>'}</div><div class="gruppe-fuss">Kredite beantragen und tilgen: persönlich am Bankschalter.</div></div>` };
};

ANSICHTEN.bankBonitaet = () => {
    const b = BANK.d.bonitaet;
    return { klasse: 'fb-app', html: `${bankKopf('Bonität', 'Übersicht')}<div class="inhalt"><div class="fb-guthaben" style="text-align:center"><small>von 1000 Punkten</small><span>${b.punkte}</span><div class="fb-fluss">${esc(b.stufe)}</div></div>
        <div class="gruppe">${b.faktoren.map((f) => `<div class="reihe"><div class="label">${esc(f.label)}</div><span class="betrag ${f.wert >= 0 ? 'plus' : 'rot'}">${f.wert >= 0 ? '+' : '−'}${Math.abs(f.wert)}</span></div>`).join('')}</div></div>` };
};

APP_OEFFNEN.banking = async () => {
    BANK.pin = '';
    const fehler = BANK.d ? await bankLaden() : 'x';
    oeffne('banking', {}, 'auf');
    if (fehler && fehler !== 'x') { BANK.d = null; neuZeichnen(); }
};

Object.assign(aktionen, {
    async bankZiffer(z) {
        if (BANK.pin.length >= 4) return;
        BANK.pin += z; neuZeichnen();
        if (BANK.pin.length < 4) return;
        const pin = BANK.pin; BANK.pin = '';
        const [ok, grund] = await bankSrv('appAnmelden', pin);
        if (!ok) { aktuell().p.fehler = grund || 'Falsche PIN.'; aktuell().p.wackeln = true; neuZeichnen(); aktuell().p.wackeln = false; return; }
        const f = await bankLaden();
        if (f) aktuell().p.fehler = f;
        neuZeichnen();
    },
    bankLoeschen() { BANK.pin = BANK.pin.slice(0, -1); neuZeichnen(); },
    async bankNeuLaden() { const f = await bankLaden(); if (f) { hinweis('Fleeca', f); S.stapel = [S.stapel[0], { name: 'banking', p: {} }]; } neuZeichnen(); },
    bankOeffne(name) { oeffne(name, {}); },
    bankFilter(k) { BANK.filter = k; neuZeichnen(); },
    async bankZuletzt(nr) { BANK.ueb.nr = nr; const [e] = await bankSrv('empfaenger', nr.replace(/\D/g, '')); BANK.ueb.empf = e || null; neuZeichnen(); },
    async bankSenden() {
        const u = BANK.ueb; const betrag = Math.floor(Number(u.betrag) || 0);
        if (!u.empf) return hinweis('Überweisung', 'Bitte eine gültige Kontonummer eingeben.');
        if (betrag < 1) return hinweis('Überweisung', 'Bitte einen Betrag eingeben.');
        const r = await alertBox({ titel: `${dollar(betrag)} überweisen?`, text: `An ${u.empf.name} (${u.nr})${u.zweck ? ` · „${u.zweck}“` : ''}`, knoepfe: [{ label: 'Abbrechen' }, { label: 'Überweisen' }] });
        if (r.i !== 1) return;
        const [ok, msg] = await bankSrv('ueberweisen', u.nr.replace(/\D/g, ''), betrag, u.zweck);
        if (!ok) return hinweis('Überweisung fehlgeschlagen', msg || 'Bitte später erneut versuchen.');
        mitteilung({ app: 'banking', titel: 'Überweisung ausgeführt', text: esc(`${dollar(betrag)} an ${u.empf.name}`), dauer: 4000 });
        BANK.ueb = { nr: '', empf: null, betrag: '', zweck: '' };
        await bankLaden(); zurueck();
    },
    async bankZahlen(id) {
        const r = await alertBox({ titel: 'Rechnung bezahlen?', text: 'Der Betrag wird vom Privatkonto abgebucht.', knoepfe: [{ label: 'Abbrechen' }, { label: 'Bezahlen' }] });
        if (r.i !== 1) return;
        const [ok, msg] = await bankSrv('rechnungZahlen', Number(id));
        hinweis('Rechnung', msg || (ok ? 'Bezahlt.' : 'Nicht möglich.'));
        await bankLaden(); neuZeichnen();
    },
    async bankSperren(id) {
        const r = await alertBox({ titel: 'Karte sperren?', text: 'Die Karte funktioniert danach nirgends mehr. Eine neue gibt es am Schalter.', knoepfe: [{ label: 'Abbrechen' }, { label: 'Sperren' }] });
        if (r.i !== 1) return;
        const [ok, msg] = await bankSrv('karteSperren', Number(id));
        hinweis('Karte', msg || (ok ? 'Gesperrt.' : 'Nicht möglich.'));
        await bankLaden(); neuZeichnen();
    },
    async bankWechseln(nr) {
        const [ok, msg] = await bankSrv('kontoWechseln', nr);
        if (!ok) return hinweis('Konto', msg || 'Nicht möglich.');
        await bankLaden(); S.stapel = [S.stapel[0], { name: 'banking', p: {} }]; neuZeichnen();
    },
    async bankFrieren(arg) {
        const [nr, an] = String(arg).split('|');
        if (an) { const r = await alertBox({ titel: 'Konto einfrieren?', text: 'Alle Ein- und Ausgänge werden gesperrt.', knoepfe: [{ label: 'Abbrechen' }, { label: 'Einfrieren' }] }); if (r.i !== 1) return; }
        const [ok, msg] = await bankSrv('orgEinfrieren', nr, an === '1');
        hinweis('Konto', msg || (ok ? 'Erledigt.' : 'Nicht möglich.'));
        await bankLaden(); neuZeichnen();
    },
});
