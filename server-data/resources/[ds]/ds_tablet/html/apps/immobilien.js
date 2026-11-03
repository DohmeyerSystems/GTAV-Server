// Immobilien-App im Tablet: Portal (freie Objekte, Filter, Exposé, Navi zur Besichtigung) und „Meine Immobilien“
// (Fernzugriff auf Schloss und Licht, Internet, Rückstand bezahlen, Hypothek). Daten: ds_immobilien (Export PortalApi, Brücke „immo“).
'use strict';

const IM = { tab: 'angebote', d: null, meine: null, art: 'alle', typ: '', max: 0, sort: 'preis', fehler: null };
const immo = async (name, daten = {}) => post('immo', { name, daten });

APPS.immobilien = {
    name: 'Immobilien', klasse: 't-immobilien',
    icon: SVG('<path d="M12 3 2 11h3v9h5v-6h4v6h5v-9h3z"/>'),
    badge: () => liste(IM.meine).filter((e) => e.info && e.info.versorgung && e.info.versorgung.gesperrt).length,
    async start() { IM.tab = 'angebote'; await immoLaden(); },
    ansicht: immoAnsicht,
};

async function immoLaden() {
    const [d, m] = await Promise.all([immo('portal'), immo('meine')]);
    IM.d = d && d.liste ? d : null;
    IM.meine = Array.isArray(m) ? m : liste(m);
    IM.fehler = IM.d ? null : 'Keine Verbindung zum Immobilienportal.';
}

const km = (m) => (m >= 1000 ? `${(m / 1000).toLocaleString('de-DE', { maximumFractionDigits: 1 })} km` : `${m} m`);
const IM_TABS = [
    ['angebote', 'Angebote', '#ff7a45', '<path d="M12 3 2 11h3v9h5v-6h4v6h5v-9h3z"/>'],
    ['meine', 'Meine Immobilien', '#34c759', '<path d="M7 14a4 4 0 1 1 3.9-5H22v3h-2v3h-3v-3h-6.1A4 4 0 0 1 7 14zm0-2a2 2 0 1 0 0-4 2 2 0 0 0 0 4z"/>'],
];

function immoAnsicht(p) {
    if (!IM.d) return { html: `<div class="inhalt"><div class="leer"><b>Immobilien</b>${esc(IM.fehler || 'Lädt …')}</div></div>` };
    const nav = IM_TABS.map(([k, l, farbe, pfad]) => `<button class="nav ${IM.tab === k ? 'an' : ''}" data-act="immoTab" data-arg="${k}"><span class="ico-k" style="background:${farbe}">${SVG(pfad)}</span>${esc(l)}<span class="zahl">${k === 'angebote' ? liste(IM.d.liste).length : liste(IM.meine).length}</span></button>`).join('');
    const inhalt = p.id ? immoExpose(p.id) : IM.tab === 'meine' ? immoMeine() : immoAngebote();
    return { html: `<div class="seitenleiste"><h1>Immobilien</h1>${nav}
            <div class="gruppe-fuss" style="margin:1em 0.4em">Du hast ${IM.d.anzahl} von ${IM.d.max} möglichen Immobilien. Besichtigen: zur Haustür fahren und [E].</div></div>
        <div class="inhalt">${inhalt}</div>`,
        nachher(f) {
            f.querySelectorAll('[data-im-filter]').forEach((el) => el.addEventListener('change', () => {
                const k = el.dataset.imFilter; IM[k] = k === 'max' ? Number(el.value) || 0 : el.value; neuZeichnen();
            }));
        } };
}

function immoAngebote() {
    let l = liste(IM.d.liste).filter((o) => (IM.art === 'alle' || (IM.art === 'kauf' ? o.preis > 0 : o.miete > 0)) && (!IM.typ || o.typ === IM.typ)
        && (!IM.max || (IM.art === 'miete' ? o.miete : (o.preis || o.miete)) <= IM.max));
    l = l.sort((a, b) => IM.sort === 'naehe' ? a.entfernung - b.entfernung : IM.sort === 'neu' ? b.id - a.id
        : (IM.art === 'miete' ? a.miete - b.miete : (a.preis || a.miete * 50) - (b.preis || b.miete * 50)));
    const typen = [...new Map(liste(IM.d.liste).map((o) => [o.typ, o.typLabel])).entries()];
    const sel = (k, opts) => `<select class="feld" style="width:auto;flex:0 0 auto;text-align:right;color:var(--blau);cursor:pointer" data-im-filter="${k}">${opts.map(([v, t]) => `<option value="${esc(v)}" ${String(IM[k]) === String(v) ? 'selected' : ''}>${esc(t)}</option>`).join('')}</select>`;
    return `<div class="kopf"><h1>Angebote</h1><div class="rechts"><button class="link" data-act="immoNeu">Aktualisieren</button></div></div>
        <div class="gruppe"><div class="reihe"><div class="label">Art</div>${sel('art', [['alle', 'Kauf und Miete'], ['kauf', 'Kaufen'], ['miete', 'Mieten']])}</div>
            <div class="reihe"><div class="label">Objekt</div>${sel('typ', [['', 'Alle'], ...typen])}</div>
            <div class="reihe"><div class="label">Höchstens</div>${sel('max', [[0, 'beliebig'], ...(IM.art === 'miete' ? [[250, '$250/Woche'], [500, '$500/Woche'], [1000, '$1.000/Woche'], [2500, '$2.500/Woche']]
                : [[100000, '$100.000'], [250000, '$250.000'], [500000, '$500.000'], [1000000, '$1 Mio.'], [2500000, '$2,5 Mio.']])])}</div>
            <div class="reihe"><div class="label">Sortieren</div>${sel('sort', [['preis', 'Preis aufsteigend'], ['naehe', 'Entfernung'], ['neu', 'Neueste zuerst']])}</div></div>
        <div class="gruppe-titel">${l.length} ${l.length === 1 ? 'Objekt' : 'Objekte'}</div>
        ${l.length ? `<div class="gruppe">${l.map((o) => `<div class="reihe" data-act="immoExpose" data-arg="${o.id}" style="cursor:pointer">
            <div class="label"><b>${esc(o.name)}</b>${o.privat ? ' <span class="chip">Privatverkauf</span>' : ''}<small>${esc(o.typLabel)}${o.innen ? ` · ${esc(o.innen)}` : ''}${o.adresse ? ` · ${esc(o.adresse)}` : ''} · ${km(o.entfernung)}</small></div>
            <span class="wert betrag">${o.preis > 0 ? geld(o.preis) : ''}${o.preis > 0 && o.miete > 0 ? '<br>' : ''}${o.miete > 0 ? `${geld(o.miete)}/Wo.` : ''}</span></div>`).join('')}</div>`
            : '<div class="leer"><b>Nichts gefunden</b>Andere Filter probieren oder später wiederkommen.</div>'}`;
}

function immoExpose(id) {
    const o = liste(IM.d.liste).find((x) => x.id === Number(id));
    if (!o) return '<div class="leer"><b>Nicht mehr verfügbar</b>Das Objekt ist inzwischen vergeben.</div>';
    const h = IM.d.hypothek;
    const r = (l, w) => `<div class="reihe"><div class="label">${esc(l)}</div><span class="wert">${w}</span></div>`;
    const woche = o.nebenkosten + o.grundsteuer;
    return `<div class="kopf"><h1>${esc(o.name)}</h1><div class="rechts"><button class="link" data-act="immoZurueck">Zurück</button></div></div>
        <div style="color:var(--text2)">${esc(o.typLabel)}${o.adresse ? ` · ${esc(o.adresse)}` : ''} · ${km(o.entfernung)} entfernt</div>
        <div class="kacheln">${o.preis > 0 ? `<div class="kachel"><small>Kaufpreis</small><b>${geld(o.preis)}</b></div>` : ''}${o.miete > 0 ? `<div class="kachel"><small>Miete pro Woche</small><b>${geld(o.miete)}</b></div>` : ''}</div>
        ${o.inserat ? `<div class="gruppe-titel">Inserat</div><div class="gruppe"><div class="reihe"><div class="label"><div class="dt-text">${esc(o.inserat.text)}</div><small>${esc(o.inserat.makler || '')}${o.inserat.telefon ? ` · Tel. ${esc(o.inserat.telefon)}` : ''}</small></div></div></div>` : ''}
        ${o.privat ? `<div class="gruppe"><div class="reihe"><div class="label">Privatverkauf über Makler ${esc(o.privat.makler || '')}<small>Kauf nur über den Makler (Courtage 3 %)${o.privat.vermietet ? ' · vermietet, der Mietvertrag läuft weiter' : ''}</small></div></div></div>` : ''}
        <div class="gruppe-titel">Objekt</div><div class="gruppe">${r('Innenraum', esc(o.innen || 'keiner (nur Stellplatz)'))}${o.innen ? r('Einrichtung', o.moebliert ? 'möbliert (Deko dazukaufen)' : 'leer – komplett selbst einrichten') : ''}
            ${r('Garage', o.garage ? `${o.garage} ${o.garage === 1 ? 'Stellplatz' : 'Stellplätze'}` : 'keine')}${r('Grundstück', o.flaeche ? `${o.flaeche.toLocaleString('de-DE')} m²` : 'keins')}</div>
        <div class="gruppe-titel">Kosten</div><div class="gruppe">
            ${o.preis > 0 ? r('Grunderwerbsteuer (einmalig)', geld(o.steuer)) + r('Grundsteuer', `${geld(o.grundsteuer)}/Woche`) : ''}
            ${o.miete > 0 ? r('Kaution', geld(o.kaution)) : ''}
            ${r('Grundgebühren', `${geld(o.nebenkosten)}/Woche`)}${r('Strom und Wasser', 'nach Verbrauch')}
            ${o.preis > 0 ? r('Laufend als Eigentümer', `ca. ${geld(woche)}/Woche + Verbrauch`) : ''}</div>
        ${o.preis > 0 && !o.privat ? `<div class="gruppe-titel">Finanzierung</div><div class="gruppe">${r('Eigenkapital', `mind. ${geld(Math.ceil(o.preis * h.eigenkapital))} (${Math.round(h.eigenkapital * 100)} %)`)}
            ${r('Laufzeit', `${h.laufzeit[0]}–${h.laufzeit[1]} Wochen`)}${r('Zins', `${(h.zins * 100).toLocaleString('de-DE')} % pro Woche`)}</div>
            <div class="gruppe-fuss">Kauf mit Finanzierung direkt an der Haustür. Voraussetzung: Job, kein früherer Zahlungsausfall.</div>` : ''}
        <div style="margin-top:1.2em;display:flex;gap:0.6em"><button class="knopf" data-act="immoNavi" data-arg="${o.id}">Navi zur Besichtigung</button></div>
        <div class="gruppe-fuss">An der Haustür: Exposé, Besichtigen, Kaufen oder Mieten. Ein Makler kann dir auch ein Angebot machen.</div>`;
}

function immoMeine() {
    const l = liste(IM.meine);
    if (!l.length) return '<div class="kopf"><h1>Meine Immobilien</h1></div><div class="leer"><b>Noch keine Immobilie</b>Unter „Angebote“ findest du freie Objekte.</div>';
    return `<div class="kopf"><h1>Meine Immobilien</h1><div class="rechts"><button class="link" data-act="immoNeu">Aktualisieren</button></div></div>
        ${l.map((e) => {
            const i = e.info || {}; const v = i.versorgung || {}; const vm = i.vermietung; const h = i.hypothek;
            const offen = (v.offen || 0) + (vm && vm.ichMieter ? vm.offen : 0);
            const darf = e.rolle !== 'Vermieter';
            const z = v.zaehler;
            return `<div class="gruppe-titel">${esc(e.name)} · ${esc(e.rolle)}</div><div class="gruppe">
                ${v.gesperrt ? '<div class="reihe"><div class="label"><span class="chip rot">Strom und Wasser gesperrt</span> offene Rechnungen</div></div>' : ''}
                ${darf ? `<div class="reihe"><div class="label">Tür<small>${v.internet ? 'Smartes Schloss' : 'Fernzugriff nur mit Internet'}</small></div><span class="chip ${e.abgeschlossen ? '' : 'gruen'}">${e.abgeschlossen ? 'abgeschlossen' : 'offen'}</span>
                    <button class="knopf grau" data-act="immoSchloss" data-arg="${e.id}" ${v.internet ? '' : 'disabled'}>${e.abgeschlossen ? 'Aufschließen' : 'Abschließen'}</button></div>` : ''}
                ${darf && e.innen ? `<div class="reihe"><div class="label">Licht</div><button class="knopf grau" data-act="immoLicht" data-arg="${e.id}|1" ${v.internet && !v.gesperrt ? '' : 'disabled'}>An</button><button class="knopf grau" data-act="immoLicht" data-arg="${e.id}|0" ${v.internet ? '' : 'disabled'}>Aus</button></div>` : ''}
                ${z ? `<div class="reihe"><div class="label">Verbrauch seit ${String(z.tage).replace('.', ',')} Tagen<small>${String(z.strom).replace('.', ',')} kWh Strom · ${z.wasser.toLocaleString('de-DE')} l Wasser${z.internet ? ' · Internet' : ''}</small></div><span class="wert betrag">ca. ${geld(z.betrag)}</span></div>` : ''}
                ${i.versorgung && darf && e.rolle !== 'Schlüssel' ? `<div class="reihe"><div class="label">Internet<small>${esc(v.internetLabel || '')} · ${geld(v.internetPreis)}/Woche</small></div><button class="knopf grau" data-act="immoInternet" data-arg="${e.id}|${v.internet ? 0 : 1}">${v.internet ? 'Kündigen' : 'Bestellen'}</button></div>` : ''}
                ${vm ? `<div class="reihe"><div class="label">${vm.ichMieter ? 'Mietvertrag' : `Vermietet an ${esc(vm.name)}`}<small>${geld(vm.miete)}/Woche${vm.rueckstand ? ` · ${vm.rueckstand} Woche(n) Rückstand` : ''}${vm.ende ? ' · gekündigt' : ''}</small></div></div>` : ''}
                ${h ? `<div class="reihe"><div class="label">Hypothek #${h.id}<small>Rate ${geld(h.rate)}/Woche${h.mahnstufe ? ` · Mahnstufe ${h.mahnstufe}` : ''}</small></div><span class="wert betrag">${geld(h.rest)}</span><button class="knopf grau" data-act="immoTilgen" data-arg="${e.id}|${h.rest}">Tilgen</button></div>` : ''}
                ${offen > 0 ? `<div class="reihe"><div class="label">Rückstand</div><span class="wert betrag">${geld(offen)}</span><button class="knopf" data-act="immoNachzahlen" data-arg="${e.id}">Bezahlen</button></div>` : ''}
                <div class="reihe"><div class="label" style="color:var(--text2)">${esc(e.adresse || '')}</div><button class="link" data-act="immoNavi" data-arg="${e.id}">Navi</button><button class="link" data-act="immoMenue" data-arg="${e.id}">Mehr …</button></div>
            </div>`;
        }).join('')}
        <div class="gruppe-fuss">„Mehr …“ öffnet die volle Verwaltung (Vermieten, Kündigen, Kosten). Unterwegs auch mit /zuhause.</div>`;
}

async function immoAktion(name, daten) {
    const r = await immo(name, daten);
    if (r && r.msg) banner('immobilien', 'Immobilien', r.msg);
    IM.meine = liste(await immo('meine'));
    neuZeichnen();
}

Object.assign(aktionen, {
    immoTab: (k) => { IM.tab = k; S.stapel = [{ name: 'immobilien', p: {} }]; neuZeichnen(); },
    immoNeu: async () => { await immoLaden(); neuZeichnen(); },
    immoExpose: (id) => { S.stapel.push({ name: 'immobilien', p: { id: Number(id) } }); neuZeichnen(); },
    immoZurueck: () => { if (S.stapel.length > 1) S.stapel.pop(); neuZeichnen(); },
    immoNavi: async (id) => { await immo('wegpunkt', { id: Number(id) }); banner('immobilien', 'Navi', 'Wegpunkt zur Haustür gesetzt.'); },
    immoSchloss: (id) => immoAktion('schloss', { id: Number(id) }),
    immoLicht: (arg) => { const [id, an] = String(arg).split('|'); return immoAktion('licht', { id: Number(id), an: an === '1' }); },
    immoInternet: (arg) => { const [id, an] = String(arg).split('|'); return immoAktion('internet', { id: Number(id), an: an === '1' }); },
    immoNachzahlen: (id) => immoAktion('nachzahlen', { id: Number(id) }),
    immoTilgen: async (arg) => {
        const [id, rest] = String(arg).split('|');
        if (await dialog({ titel: 'Hypothek tilgen', text: `Restschuld ${esc(geld(rest))} jetzt vom Bankkonto zahlen?`, knoepfe: [{ label: 'Abbrechen' }, { label: 'Tilgen' }] }) !== 1) return;
        return immoAktion('hypothekTilgen', { id: Number(id) });
    },
    immoMenue: (id) => immo('menue', { id: Number(id) }),
});
