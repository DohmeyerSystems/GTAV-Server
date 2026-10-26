// Banking: Konten und Umsätze (Renewed-Banking), Überweisen – auch an eine Handynummer. Jeder Abruf kostet ca. 0,2 MB.
'use strict';

APPS.banking = { name: 'Banking', klasse: 'g-banking', icon: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 2 2.5 7v2h19V7zM4.5 10.5v7h2.5v-7zm5 0v7h2.5v-7h-2.5zm5 0v7H17v-7zm5 0v7H22v-7zM2.5 19v2.5h19V19z" transform="translate(0 0) scale(.96) translate(.5 .3)"/></svg>' };

const BANK = { konten: [], gewaehlt: null };
const dollar = (v) => `$ ${Math.floor(Number(v) || 0).toLocaleString('de-DE')}`;
const bankKonto = () => BANK.konten.find((k) => k.id === BANK.gewaehlt) || BANK.konten[0];

function bankSetzen(k) {
    BANK.konten = liste(k);
    if (!BANK.konten.find((x) => x.id === BANK.gewaehlt)) BANK.gewaehlt = BANK.konten[0] && BANK.konten[0].id;
}

ANSICHTEN.banking = (p) => {
    if (p.fehler) return { html: `<div class="kopf"><h1>Banking</h1></div><div class="leer"><b>Keine Verbindung</b>${esc(p.fehler)}</div>` };
    const k = bankKonto();
    if (!k) return { html: '<div class="kopf"><h1>Banking</h1></div><div class="leer"><b>Kein Konto</b></div>' };
    const umsaetze = liste(k.transactions).slice(0, 40);
    return {
        klasse: 'bank-app',
        html: `<div class="kopf"><div class="zeile"><span></span><button class="link" data-act="bankNeuLaden">Aktualisieren</button></div><h1>Banking</h1></div>
            <div class="inhalt">
                <div class="bank-karten">${BANK.konten.map((x, i) => `<div class="bank-karte ${x.id === k.id ? 'an' : ''} ${i ? 'firma' : ''}" data-act="bankKonto" data-arg="${esc(x.id)}">
                    <small>${i === 0 ? 'Girokonto' : esc(x.type || 'Firmenkonto')}</small><b>${esc(x.name || x.id)}</b><span>${dollar(x.amount)}</span>${x.frozen ? '<em>Gesperrt</em>' : ''}</div>`).join('')}</div>
                ${k.cash !== undefined ? `<div class="gruppe-fuss" style="margin:-0.6em 0 1.2em">Bargeld in der Tasche: ${dollar(k.cash)}</div>` : ''}
                <div class="gruppe"><div class="reihe blau" data-act="bankUeberweisen">Überweisen</div></div>
                <div class="gruppe-titel">Umsätze</div>
                ${umsaetze.length ? `<div class="gruppe">${umsaetze.map((t) => {
                    const rein = t.trans_type === 'deposit'; const d = t.time ? new Date(t.time * 1000) : null;
                    return `<div class="reihe umsatz"><div class="label"><b>${esc(rein ? t.issuer || t.title : t.receiver || t.title)}</b><small>${esc([t.message, d && d.toLocaleString('de-DE', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' })].filter(Boolean).join(' · '))}</small></div>
                        <span class="betrag ${rein ? 'plus' : ''}">${rein ? '+ ' : '− '}${dollar(t.amount)}</span></div>`;
                }).join('')}</div>` : '<div class="leer" style="padding:1.5em">Keine Umsätze.</div>'}
            </div>`,
    };
};

ANSICHTEN.bankUeberweisung = (p) => {
    const k = bankKonto();
    const kontakte = S.inhalte.kontakte;
    return {
        html: `<div class="kopf"><div class="zeile"><button class="link" data-act="zurueck">Abbrechen</button><span class="titel">Überweisung</span><button class="link" data-act="bankSenden" style="font-weight:600">Senden</button></div></div>
            <div class="inhalt" style="padding-top:1em">
                <div class="gruppe-titel">Von</div>
                <div class="gruppe"><div class="reihe"><select id="bk-von" class="feld-voll">${BANK.konten.map((x) => `<option value="${esc(x.id)}" ${x.id === k.id ? 'selected' : ''}>${esc(x.name || x.id)} · ${dollar(x.amount)}</option>`).join('')}</select></div></div>
                <div class="gruppe-titel">An</div>
                <div class="gruppe"><div class="reihe"><input id="bk-an" class="feld-voll" list="bk-kontakte" maxlength="30" placeholder="Handynummer, Bürger-ID oder Firmenkonto" value="${esc(p.an || '')}"></div>
                    <datalist id="bk-kontakte">${kontakte.map((c) => `<option value="${esc(c.nummer)}">${esc(c.name)}</option>`).join('')}</datalist>
                    <div class="reihe" style="cursor:default"><div class="label" id="bk-name" style="color:var(--text2)">${esc(p.name || 'Empfänger wird geprüft, sobald du eine Handynummer eingibst.')}</div></div></div>
                <div class="gruppe"><div class="reihe"><div class="label">Betrag ($)</div><input id="bk-betrag" type="number" min="1" step="1" class="feld-rechts" placeholder="0"></div>
                    <div class="reihe"><input id="bk-zweck" class="feld-voll" maxlength="120" placeholder="Verwendungszweck"></div></div>
                <div class="gruppe-fuss">Überweisungen an eine Handynummer gehen an den Inhaber der SIM-Karte. Der Empfänger muss in der Stadt sein.</div>
            </div>`,
        nachher(el) {
            const an = el.querySelector('#bk-an');
            an.addEventListener('change', () => bankEmpfaengerPruefen(an.value));
        },
    };
};

// Handynummer → Bürger-ID und Name des Empfängers
async function bankEmpfaengerPruefen(wert) {
    const p = aktuell().p; const nr = String(wert || '').replace(/[^\d+]/g, '');
    p.cid = null; p.name = null;
    const feld = $('#bk-name');
    if (!/^0\d{6,}$/.test(nr)) { if (feld) feld.textContent = wert ? 'Überweisung an Bürger-ID oder Firmenkonto.' : ''; return; }
    if (feld) feld.textContent = 'Prüfe …';
    const [ok, cid, name] = await server('bankEmpfaenger', nr);
    if (!$('#bk-name')) return;
    if (!ok) { $('#bk-name').textContent = cid || 'Empfänger unbekannt.'; $('#bk-name').style.color = 'var(--rot)'; return; }
    p.cid = cid; p.name = name;
    $('#bk-name').textContent = `Empfänger: ${name}`; $('#bk-name').style.color = 'var(--gruen)';
}

async function bankLaden() {
    const r = await post('bank', { art: 'laden' });
    if (!r || !r.ok) return (r && r.fehler) || 'Keine Verbindung zur Bank.';
    bankSetzen(r.konten);
    return null;
}

APP_OEFFNEN.banking = async () => {
    const fehler = await bankLaden();
    oeffne('banking', fehler ? { fehler } : {}, 'auf');
};

Object.assign(aktionen, {
    bankKonto(id) { BANK.gewaehlt = id; neuZeichnen(); },
    async bankNeuLaden() { const f = await bankLaden(); if (f) return hinweis('Banking', f); neuZeichnen(); },
    bankUeberweisen() { oeffne('bankUeberweisung', {}); },
    async bankSenden() {
        const p = aktuell().p;
        const roh = $('#bk-an').value.trim(); const betrag = Math.floor(Number($('#bk-betrag').value) || 0);
        const zweck = $('#bk-zweck').value.trim(); const von = $('#bk-von').value;
        if (!roh) return hinweis('Überweisung', 'Bitte einen Empfänger angeben.');
        if (betrag < 1) return hinweis('Überweisung', 'Bitte einen Betrag eingeben.');
        const nr = roh.replace(/[^\d+]/g, '');
        if (/^0\d{6,}$/.test(nr) && !p.cid) await bankEmpfaengerPruefen(roh);
        const an = /^0\d{6,}$/.test(nr) ? p.cid : roh;
        if (!an) return hinweis('Überweisung', 'Zu dieser Handynummer gibt es keinen erreichbaren Empfänger.');
        const r = await alertBox({ titel: `${dollar(betrag)} überweisen?`, text: `An ${p.name || roh}${zweck ? ` · „${zweck}“` : ''}`, knoepfe: [{ label: 'Abbrechen' }, { label: 'Überweisen' }] });
        if (r.i !== 1) return;
        const res = await post('bank', { art: 'ueberweisen', von, an, betrag, zweck });
        if (!res || !res.ok) return hinweis('Überweisung fehlgeschlagen', (res && res.fehler) || 'Bitte später erneut versuchen.');
        bankSetzen(res.konten);
        zurueck();
        mitteilung({ app: 'banking', titel: 'Überweisung ausgeführt', text: esc(`${dollar(betrag)} an ${p.name || roh}`), dauer: 4000 });
    },
});
