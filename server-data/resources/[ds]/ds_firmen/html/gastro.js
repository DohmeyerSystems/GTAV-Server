// Gastronomie (Service, Küche) und Logistik (Frachtaufträge). Nutzt Helfer aus app.js/kontor.js/betrieb.js.
'use strict';

const GA = { daten: null, bestellung: {}, notizen: {}, tisch: 1, fracht: null, alleFrachten: false };

Object.assign(I, {
    service: '<path d="M4 17h16M6 17a6 6 0 0 1 12 0M12 8v3M10 8h4"/><path d="M3 20h18"/>',
    kueche: '<path d="M5 11h14v8a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2zM3 11h18M9 7c0-2 1-2 1-4M14 7c0-2 1-2 1-4"/>',
    logistik: '<path d="M3 7l9-4 9 4v10l-9 4-9-4z"/><path d="M3 7l9 4 9-4M12 11v10"/>',
});

const minuten = (t) => Math.max(0, Math.floor((Date.now() / 1000 - t) / 60));
const BON = { offen: ['neu', 'warn'], zubereitung: ['in Zubereitung', 'akzent'], fertig: ['fertig', 'gut'], serviert: ['serviert', ''], bezahlt: ['bezahlt', 'gut'],
    abgerechnet: ['Rechnung', 'gut'], storniert: ['storniert', 'bad'] };
const posListe = (pos) => liste(pos).map((p) => `<div><b class="mono">${p.menge}×</b> ${esc(p.label)}${p.notiz ? ` <span class="hint">– ${esc(p.notiz)}</span>` : ''}</div>`).join('');

async function gastroLaden() {
    const r = await api('gastro.daten');
    if (r.ok) GA.daten = r.daten;
    return r;
}

function ortHinweis(d) {
    if (!d.dienst) return '<div class="card stat warn"><span class="hint">Du bist nicht im Dienst – oben „Dienst beginnen“.</span></div>';
    if (!d.ort) return '<div class="card stat warn"><span class="hint">Du bist gerade nicht in eurem Lokal.</span></div>';
    return '';
}

// ---------------------------------------------------------------- Service (Kellner)
async function vService() {
    const r = await gastroLaden();
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    const d = GA.daten;
    const bons = liste(d.bons);
    const fertig = bons.filter((b) => b.status === 'fertig');
    const kueche = bons.filter((b) => b.status === 'offen' || b.status === 'zubereitung');
    const karte = liste(d.karte);
    const nahe = liste(await nui('nahe', { radius: 5 }));
    const gewaehlt = karte.filter((k) => GA.bestellung[k.item] > 0);
    const summe = gewaehlt.reduce((s, k) => s + k.preis * GA.bestellung[k.item], 0);
    const kats = liste(d.kategorien);
    return `${ortHinweis(d)}${d.ort ? `<div class="hint">Lokal: <b>${esc(d.ort.name)}</b></div>` : ''}
        ${fertig.length ? `<div class="card"><h2>Fertig zum Servieren <span class="count">${fertig.length}</span></h2>
            <div class="grid g3">${fertig.map((b) => `<div class="card"><div class="card-kopf"><h2>Tisch ${b.tisch}</h2>${chip(`#${b.id}`, 'gut')}</div>${posListe(b.positionen)}
                <div class="zeile"><button class="primary klein" data-ga-status="serviert" data-id="${b.id}">Servieren${b.gast_name ? ` an ${esc(b.gast_name)}` : ''}</button></div></div>`).join('')}</div></div>` : ''}
        <div class="grid g2">
            <div class="card"><h2>Neue Bestellung</h2>
                ${karte.length ? kats.map((k) => {
                    const l = karte.filter((x) => x.kategorie === k.key);
                    return l.length ? `<div class="rechte-gruppe"><b>${esc(k.label)}</b>${l.map((x) => `<div class="zeile" style="justify-content:space-between">
                        <span>${esc(x.label)} <span class="hint mono">${geld(x.preis)}</span></span>
                        <span class="zeile"><button class="ghost klein" data-ga-minus="${esc(x.item)}" aria-label="weniger">−</button><b class="mono" style="min-width:22px;text-align:center">${GA.bestellung[x.item] || 0}</b><button class="ghost klein" data-ga-plus="${esc(x.item)}" aria-label="mehr">+</button></span></div>`).join('')}</div>` : '';
                }).join('') : '<div class="hint">Die Speisekarte ist leer. Gerichte kommen auf die Karte unter Lager → Artikel bearbeiten → „Auf der Speisekarte“ (mit Ladenpreis).</div>'}
            </div>
            <div class="card"><h2>Bon</h2>
                <div class="grid g2"><label class="feld"><span>Tisch</span><input type="number" id="ga-tisch" min="1" max="${d.maxTisch}" value="${GA.tisch}"></label>
                <label class="feld"><span>Gast (optional)</span><select id="ga-gast"><option value="">– ohne –</option>${nahe.map((p) => `<option value="${p.id}">Person ${p.id} (${String(p.abstand).replace('.', ',')} m)</option>`).join('')}</select></label></div>
                ${gewaehlt.length ? gewaehlt.map((x) => `<div class="zeile"><span style="flex:1"><b class="mono">${GA.bestellung[x.item]}×</b> ${esc(x.label)}</span>
                    <input type="text" maxlength="60" placeholder="Hinweis (z. B. ohne Zwiebeln)" data-ga-notiz="${esc(x.item)}" value="${esc(GA.notizen[x.item] || '')}" style="max-width:220px"></div>`).join('')
                    : '<div class="hint">Noch nichts gewählt.</div>'}
                <div class="summe"><span class="gesamt">Summe</span><span class="gesamt mono">${geld(summe)}</span></div>
                <div class="zeile"><button class="primary" id="ga-senden" ${gewaehlt.length && d.ort && d.dienst ? '' : 'disabled'}>An die Küche</button><button class="ghost" id="ga-leeren">Leeren</button></div></div>
        </div>
        ${kueche.length ? `<h2>In der Küche <span class="count">${kueche.length}</span></h2><table class="tabelle"><tbody>${kueche.map((b) => `<tr><td class="mono hint">#${b.id}</td><td>Tisch ${b.tisch}</td>
            <td>${posListe(b.positionen)}</td><td>${chip(BON[b.status][0], BON[b.status][1])}<div class="hint">seit ${minuten(b.erstellt)} Min.</div></td>
            <td><div class="aktionen"><button class="danger klein" data-ga-status="storniert" data-id="${b.id}">Stornieren</button></div></td></tr>`).join('')}</tbody></table>` : ''}
        <h2>Offene Tische</h2>
        ${liste(d.tische).length ? `<table class="tabelle"><thead><tr><th>Tisch</th><th>Lokal</th><th class="r">Bons</th><th class="r">Summe</th><th></th></tr></thead><tbody>${liste(d.tische).map((t) => `<tr>
            <td><b>Tisch ${t.tisch}</b></td><td class="hint">${esc(t.flaeche)}</td><td class="r mono">${t.bons}</td><td class="r mono">${geld(t.summe)}</td>
            <td><div class="aktionen"><button class="primary klein" data-ga-abrechnen="${t.tisch}" data-summe="${t.summe}">Abrechnen</button></div></td></tr>`).join('')}</tbody></table>`
        : '<div class="hint">Kein Tisch mit offener Rechnung.</div>'}`;
}

async function abrechnenBlatt(tisch, summe) {
    const nahe = liste(await nui('nahe', { radius: 5 }));
    const maxT = Math.floor(summe * (GA.daten.maxTrinkgeld || 0.5));
    blatt(`<h3>Tisch ${tisch} abrechnen – ${geld(summe)}</h3>
        <label class="feld"><span>Gast</span><select id="gab-gast">${nahe.length ? nahe.map((p) => `<option value="${p.id}">Person ${p.id} (${String(p.abstand).replace('.', ',')} m)</option>`).join('') : '<option value="">Niemand am Tisch</option>'}</select></label>
        <div class="zeile"><label class="check"><input type="radio" name="gab-art" value="kasse" checked>Sofort bezahlen (bar oder Karte)</label><label class="check"><input type="radio" name="gab-art" value="rechnung">Rechnung (zahlt später)</label></div>
        <label class="feld"><span>Trinkgeld, das der Gast gibt ($, höchstens ${geld(maxT)}) – geht an dich</span><input type="number" id="gab-tg" min="0" max="${maxT}" value="0"></label>
        <div class="hint">Der Gast bestätigt die Zahlung selbst. Bei „Rechnung“ gibt es kein Trinkgeld.</div>
        <div class="knoepfe"><button class="ghost" data-a="0">Abbrechen</button><button class="primary" id="gab-los" data-tisch="${tisch}" ${nahe.length ? '' : 'disabled'}>Abrechnen</button></div>`);
}

// ---------------------------------------------------------------- Küche
async function vKueche() {
    const r = await gastroLaden();
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    const d = GA.daten;
    const bons = liste(d.bons);
    const spalte = (titel, l, knopf, art) => `<div class="card"><h2>${titel} <span class="count">${l.length}</span></h2>
        ${l.length ? l.map((b) => `<div class="card" style="background:var(--surface-1)"><div class="card-kopf"><h2>Tisch ${b.tisch}</h2>
            <span class="${minuten(b.erstellt) >= 15 ? 'chip bad' : 'chip'}">${minuten(b.erstellt)} Min.</span></div>
            <div class="hint">#${b.id} · ${esc(b.flaeche)} · ${esc(b.kellner_name || '–')}${b.koch_name ? ` · Koch: ${esc(b.koch_name)}` : ''}</div>${posListe(b.positionen)}
            ${knopf ? `<div class="zeile"><button class="${art} klein" data-ga-status="${knopf[0]}" data-id="${b.id}">${knopf[1]}</button></div>` : ''}</div>`).join('') : '<div class="leer">Nichts.</div>'}</div>`;
    return `${ortHinweis(d)}
        <div class="grid g3">
            ${spalte('Neu', bons.filter((b) => b.status === 'offen'), ['zubereitung', 'Zubereiten'], 'ghost')}
            ${spalte('In Zubereitung', bons.filter((b) => b.status === 'zubereitung'), ['fertig', 'Fertig melden'], 'primary')}
            ${spalte('An der Ausgabe', bons.filter((b) => b.status === 'fertig'), null)}
        </div>
        <div class="hint">„Fertig melden“ nimmt die Gerichte aus deinem Inventar (frisch gekocht am Arbeitsplatz), fehlende aus Lager oder Regal dieses Lokals – sonst kommt eine Meldung, was noch fehlt.</div>`;
}

// ---------------------------------------------------------------- Logistik (Spedition)
const FRACHT = { angefragt: ['angefragt', 'warn'], angenommen: ['angenommen', 'akzent'], abgeholt: ['unterwegs', 'akzent'], zugestellt: ['zugestellt', 'gut'],
    abgelehnt: ['abgelehnt', 'bad'], storniert: ['zurückgezogen', 'bad'], aufgebrochen: ['aufgebrochen', 'bad'] };
async function vLogistik() {
    const r = await api('fracht.liste', { alle: GA.alleFrachten });
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    const d = GA.fracht = r.daten;
    const l = liste(d.frachten), personen = liste(d.personen);
    const dispo = recht('logistik.disponieren'), fahren = recht('logistik.fahren');
    return `<div class="zeile"><span class="hint" style="flex:1">Frachtaufträge anderer Firmen. Abholen und Zustellen geht am Lager-Punkt der jeweiligen Firma (im Dienst).</span>
            <label class="check"><input type="checkbox" id="lo-alle" ${GA.alleFrachten ? 'checked' : ''}>Erledigte zeigen</label></div>
        ${!d.dienst && fahren ? '<div class="card stat warn"><span class="hint">Abholen und Zustellen nur im Dienst.</span></div>' : ''}
        ${l.length ? `<div class="grid g2">${l.map((x) => {
            const st = FRACHT[x.status] || [x.status, ''];
            return `<div class="card"><div class="card-kopf"><h2><span class="hint mono">#${x.id}</span> ${esc(x.lieferantName)} → ${esc(x.kaeuferName)}</h2>${chip(st[0], st[1])}</div>
                <div class="summe"><span class="hint">Abholung</span><span>${esc(x.von)}</span><span class="hint">Ziel</span><span>${esc(x.nach)}</span>
                    <span class="hint">Frachtpreis</span><span class="mono">${geld(x.preis)}</span>
                    <span class="hint">Fahrer</span><span>${dispo && personen.length && x.status === 'angenommen'
                        ? `<select data-lo-zuweisen="${x.id}" style="max-width:200px"><option value="">– frei –</option>${personen.map((p) => `<option value="${esc(p.cid)}" ${p.cid === x.fahrer ? 'selected' : ''}>${esc(p.name)}</option>`).join('')}</select>`
                        : esc(x.fahrer_name || '–')}</span></div>
                <div class="hint">${liste(x.positionen).map((p) => `${p.menge}× ${esc(p.label)}`).join(', ')}</div>
                <div class="zeile">
                    ${x.status === 'angefragt' && dispo ? `<button class="primary klein" data-lo="annehmen" data-id="${x.id}">Annehmen</button><button class="danger klein" data-lo="ablehnen" data-id="${x.id}">Ablehnen</button>` : ''}
                    ${x.status === 'angenommen' && x.vonPunkt ? `<button class="ghost klein" data-wegpunkt="${x.vonPunkt.x}|${x.vonPunkt.y}">Abholung auf der Karte</button>` : ''}
                    ${x.status === 'angenommen' && fahren ? `<button class="primary klein" data-lo="abholen" data-id="${x.id}">Abholen</button>` : ''}
                    ${x.status === 'angenommen' && dispo ? `<button class="danger klein" data-lo="ablehnen" data-id="${x.id}">Zurückgeben</button>` : ''}
                    ${x.status === 'abgeholt' && x.nachPunkt ? `<button class="ghost klein" data-wegpunkt="${x.nachPunkt.x}|${x.nachPunkt.y}">Ziel auf der Karte</button>` : ''}
                    ${x.status === 'abgeholt' && fahren ? `<button class="primary klein" data-lo="zustellen" data-id="${x.id}" ${x.dabei ? '' : 'disabled title="Die Kiste hat jemand anderes"'}>Zustellen</button>` : ''}
                    ${x.rechnung ? `<span class="hint">Rechnung #${x.rechnung}</span>` : ''}
                </div></div>`;
        }).join('')}</div>` : '<div class="card"><div class="leer">Keine Frachtaufträge.</div></div>'}
        <div class="hint">Die Ware reist als versiegelte Frachtkiste in deinem Inventar – bewacht sie. Wird eine Kiste aufgebrochen, ist die Lieferung verloren.</div>`;
}

// Lieferant: Bestellung per Spedition versenden (aus Einkauf → Eingehende Bestellungen)
async function versandBlatt(b) {
    const r = await api('logistik.speditionen');
    const sp = r.ok ? liste(r.daten) : [];
    const fl = liste(B.einkauf.flaechen);
    blatt(`<h3>Bestellung #${b.id} per Spedition</h3>
        <div class="hint">${liste(b.positionen).map((p) => `${p.menge}× ${esc(p.label)}`).join(', ')} an „${esc(b.kaeuferName)}“ (${esc(b.ziel)}). Die Spedition holt die Ware als Frachtkiste in eurem Lager ab; die Warenrechnung geht bei Zustellung raus.</div>
        <label class="feld"><span>Spedition</span><select id="vs-sp">${sp.length ? sp.map((x) => `<option value="${x.id}">${esc(x.name)} · ${esc(x.branche)}</option>`).join('') : '<option value="">Keine Spedition in der Stadt</option>'}</select></label>
        <div class="grid g2"><label class="feld"><span>Frachtpreis ($, zahlt ihr)</span><input type="number" id="vs-preis" min="25" value="150"></label>
            <label class="feld"><span>Abholung aus</span>${flaechenAuswahl('vs-quelle', fl, fl[0] && fl[0].id)}</label></div>
        <div class="knoepfe"><button class="ghost" data-a="0">Abbrechen</button><button class="primary" id="vs-los" data-id="${b.id}" ${sp.length ? '' : 'disabled'}>Auftrag senden</button></div>`);
}

// ---------------------------------------------------------------- Ereignisse
document.addEventListener('click', async (e) => {
    const t = e.target.closest('button');
    if (!t || t.disabled) return;
    const d = t.dataset;
    if (d.gaPlus) { GA.bestellung[d.gaPlus] = Math.min(50, (GA.bestellung[d.gaPlus] || 0) + 1); return zeichnen(); }
    if (d.gaMinus) { GA.bestellung[d.gaMinus] = Math.max(0, (GA.bestellung[d.gaMinus] || 0) - 1); return zeichnen(); }
    if (t.id === 'ga-leeren') { GA.bestellung = {}; GA.notizen = {}; return zeichnen(); }
    if (t.id === 'ga-senden') {
        GA.tisch = Number($('#ga-tisch').value) || 1;
        const positionen = Object.entries(GA.bestellung).filter(([, n]) => n > 0).map(([item, menge]) => ({ item, menge, notiz: GA.notizen[item] || null }));
        const gast = $('#ga-gast').value;
        const r = await api('gastro.aufnehmen', { tisch: GA.tisch, gast: gast ? Number(gast) : null, positionen });
        toast(r.meldung, r.ok ? 'ok' : 'fehler');
        if (r.ok) { GA.bestellung = {}; GA.notizen = {}; await zeichnen(); }
        return;
    }
    if (d.gaStatus) {
        if (d.gaStatus === 'storniert' && !(await frage(`Bon #${d.id} stornieren?`, 'Fertige Gerichte gehen zurück ins Lager.', 'Stornieren', true))) return;
        return ausfuehren('gastro.status', { id: Number(d.id), status: d.gaStatus });
    }
    if (d.gaAbrechnen) return abrechnenBlatt(Number(d.gaAbrechnen), Number(d.summe));
    if (t.id === 'gab-los') {
        const art = document.querySelector('input[name="gab-art"]:checked').value;
        const gast = Number($('#gab-gast').value);
        blattZu();
        toast('Der Gast muss die Zahlung bestätigen …');
        return ausfuehren('gastro.abrechnen', { tisch: Number(d.tisch), gast, art, trinkgeld: art === 'kasse' ? Number($('#gab-tg').value) || 0 : 0 });
    }
    // Logistik
    if (d.lo) {
        if (d.lo === 'ablehnen' && !(await frage(`Frachtauftrag #${d.id} ablehnen?`, 'Der Lieferant kann die Bestellung dann selbst liefern oder eine andere Spedition beauftragen.', 'Ablehnen', true))) return;
        return ausfuehren(`fracht.${d.lo}`, { id: Number(d.id) });
    }
    if (d.ekVersand) return versandBlatt(liste(B.einkauf.bestellungen.eingehend).find((x) => x.id === Number(d.ekVersand)));
    if (t.id === 'vs-los') {
        const r = await api('bestellungen.versenden', { id: Number(d.id), spedition: Number($('#vs-sp').value), preis: Number($('#vs-preis').value), standort: Number($('#vs-quelle').value) });
        toast(r.meldung, r.ok ? 'ok' : 'fehler');
        if (r.ok) { blattZu(); await zeichnen(); }
        return;
    }
    if (d.ekZurueck) { if (!(await frage('Frachtauftrag zurückziehen?', 'Geht nur, solange die Ware noch nicht abgeholt ist.', 'Zurückziehen', true))) return; return ausfuehren('fracht.zurueckziehen', { bestellung: Number(d.ekZurueck) }); }
});

document.addEventListener('input', (e) => {
    const t = e.target;
    if (t.dataset.gaNotiz) GA.notizen[t.dataset.gaNotiz] = t.value;
    if (t.id === 'ga-tisch') GA.tisch = Number(t.value) || 1;
});

document.addEventListener('change', async (e) => {
    const t = e.target;
    if (t.id === 'lo-alle') { GA.alleFrachten = t.checked; return zeichnen(); }
    if (t.dataset.loZuweisen) {
        const r = await api('fracht.zuweisen', { id: Number(t.dataset.loZuweisen), cid: t.value || null });
        toast(r.meldung, r.ok ? 'ok' : 'fehler');
        return zeichnen();
    }
});

// Küchenmonitor/Service live: Server meldet neue oder geänderte Bons
window.addEventListener('message', (e) => {
    const m = e.data || {};
    if (m.aktion !== 'gastro' || !S.f || S.f.id !== m.firma) return;
    if (!['service', 'kueche'].includes(S.tab) || !$('#sheet').classList.contains('hidden')) return;
    if (document.activeElement && ['INPUT', 'SELECT', 'TEXTAREA'].includes(document.activeElement.tagName)) return;
    zeichnen();
});
