// Firmen-Oberfläche: Büro-PC (alles) und Tablet (Teilfunktionen). Alle Daten und Entscheidungen kommen vom Server
// (NUI-Callback „api“ → ds_firmen:server:api). Die Oberfläche blendet nur aus; geprüft wird serverseitig.
'use strict';

const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_firmen';
const $ = (s) => document.querySelector(s);
const esc = (v) => String(v ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const liste = (v) => (Array.isArray(v) ? v : v && typeof v === 'object' ? Object.values(v) : []);
const geld = (v) => `$ ${Math.floor(Number(v) || 0).toLocaleString('de-DE')}`;
const datum = (t) => (t ? new Date(Number(t) * 1000).toLocaleDateString('de-DE', { day: '2-digit', month: '2-digit', year: 'numeric' }) : '–');
const datumZeit = (t) => (t ? new Date(Number(t) * 1000).toLocaleString('de-DE', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' }) : '–');

// Eingebettet im Tablet (ds_tablet, App „Firma“): Aufrufe gehen über das Tablet, ohne Gerätrahmen
const EINGEBETTET = new URLSearchParams(location.search).has('eingebettet');
if (EINGEBETTET) document.documentElement.classList.add('eingebettet');
let nuiNr = 0;
const nuiWarten = {};
window.addEventListener('message', (e) => {
    const m = e.data || {};
    if (m.quelle === 'ds_tablet' && nuiWarten[m.id]) { nuiWarten[m.id](m.antwort); delete nuiWarten[m.id]; }
});

async function nui(name, data = {}) {
    if (EINGEBETTET) {
        return new Promise((ok) => {
            const id = ++nuiNr;
            nuiWarten[id] = ok;
            parent.postMessage({ quelle: 'ds_firmen', id, name, data }, '*');
            setTimeout(() => { if (nuiWarten[id]) { delete nuiWarten[id]; ok(null); } }, 30000);
        });
    }
    try {
        const r = await fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(data) });
        return await r.json();
    } catch { return null; }
}
async function api(aktion, daten = {}, firma = S.f && S.f.id) {
    const r = await nui('api', { aktion, firma, daten });
    return r || { ok: false, meldung: 'Keine Verbindung.' };
}

// Symbole (Linien, currentColor) – Navigation und Firmen-Embleme
const I = {
    uebersicht: '<path d="M4 11.5 12 5l8 6.5V20h-5v-5H9v5H4z"/>',
    kasse: '<rect x="3" y="9" width="18" height="11" rx="2"/><path d="M7 9V5h10v4M7 14h4M15 14h2"/>',
    personal: '<circle cx="9" cy="8" r="3.2"/><path d="M3 19c.8-3.2 3.2-5 6-5s5.2 1.8 6 5"/><path d="M16 5.2a3 3 0 0 1 0 5.6M18 14c1.6.7 2.6 2.4 3 5"/>',
    rollen: '<path d="M12 3 4 6v5c0 5 3.4 8.6 8 10 4.6-1.4 8-5 8-10V6z"/><path d="m9 12 2 2 4-4"/>',
    profil: '<rect x="3" y="4" width="18" height="16" rx="2.5"/><circle cx="9" cy="10" r="2"/><path d="M14 9h4M14 13h4M6 16h12"/>',
    firma: '<path d="M4 20V8l8-4 8 4v12"/><path d="M9 20v-5h6v5M8 10h.01M12 10h.01M16 10h.01"/>',
    gewerbeamt: '<path d="M3 10h18L12 4zM5 10v8M9 10v8M15 10v8M19 10v8M3 20h18"/>',
    // Firmen-Embleme (Config.Profil.icons)
    gebaeude: '<path d="M4 20V6l8-3 8 3v14M9 20v-4h6v4M8 9h.01M12 9h.01M16 9h.01M8 13h.01M12 13h.01M16 13h.01"/>',
    laden: '<path d="M4 9 5.5 4h13L20 9M4 9v11h16V9M4 9h16M9 20v-6h6v6"/>',
    essen: '<path d="M6 3v8a2 2 0 0 0 4 0V3M8 11v10M16 3c-2 2-2 6 0 8v10"/>',
    kaffee: '<path d="M4 9h12v6a5 5 0 0 1-5 5H9a5 5 0 0 1-5-5zM16 11h1.5a2.5 2.5 0 0 1 0 5H16M8 3v3M12 3v3"/>',
    werkzeug: '<path d="M14.5 6.5a4 4 0 0 0 5 5L12 19a2.1 2.1 0 0 1-3-3l7.5-7.5zM5 5l4 4M3 7l4-4"/>',
    lkw: '<path d="M3 6h11v10H3zM14 9h4l3 3v4h-7"/><circle cx="7" cy="17" r="2"/><circle cx="17" cy="17" r="2"/>',
    schild: '<path d="M12 3 4 6v5c0 5 3.4 8.6 8 10 4.6-1.4 8-5 8-10V6z"/>',
    kamera: '<path d="M4 8h3l2-3h6l2 3h3v11H4z"/><circle cx="12" cy="13" r="3.5"/>',
    stern: '<path d="m12 3 2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1-4.4-4.3 6.1-.9z"/>',
    blatt: '<path d="M5 19c0-8 5-14 15-14 0 10-6 15-14 15M5 19l7-7"/>',
};
const ico = (n) => `<svg class="i" viewBox="0 0 24 24" aria-hidden="true">${I[n] || I.gebaeude}</svg>`;

const S = { firmen: [], f: null, tab: 'uebersicht', gewerbeamt: false, amGewerbeamt: false, katalog: [], hinweis: null, wizard: null };

// ---------------------------------------------------------------- Rahmen
const recht = (k) => !!(S.f && S.f.rechte && S.f.rechte[k]);
const buero = () => !!(S.f && S.f.modus === 'buero');

// Bereiche nach Recht und Modus; ['#', 'Name'] = Gruppenüberschrift in der Navigation
function tabs() {
    const t = [];
    const gruppe = (name, eintraege) => { const l = eintraege.filter(Boolean); if (l.length) t.push(['#', name], ...l); };
    if (S.f) {
        t.push(['uebersicht', 'Übersicht']);
        const modul = (m) => liste(S.f.module).includes(m);
        gruppe('Tagesgeschäft', [
            modul('gastro') && recht('gastro.bedienen') && ['service', 'Service'],
            modul('gastro') && recht('gastro.kueche') && ['kueche', 'Küche'],
            modul('logistik') && (recht('logistik.disponieren') || recht('logistik.fahren')) && ['logistik', 'Logistik'],
            S.f.npc && ['npc', 'Kundenaufträge'],
            recht('kasse.kassieren') && ['kasse', 'Kasse'],
            ['auftraege', 'Aufträge'],
            recht('kunden.ansehen') && ['kunden', 'Kunden'],
        ]);
        gruppe('Waren', [
            recht('lager.ansehen') && ['lager', 'Lager'],
            buero() && (recht('einkauf.bestellen') || recht('bestellungen.bearbeiten')) && ['einkauf', 'Einkauf'],
            buero() && (recht('vertraege.verwalten') || recht('einkauf.bestellen') || recht('bestellungen.bearbeiten')) && ['vertraege', 'Verträge'],
            S.f.rezepte && (recht('lager.ansehen') || recht('einkauf.bestellen')) && ['kette', 'Lieferkette'],
        ]);
        gruppe('Geld', [
            buero() && (recht('angebote.erstellen') || recht('angebote.freigeben')) && ['angebote', 'Angebote'],
            ((buero() && recht('rechnungen.ansehen')) || recht('rechnungen.erstellen')) && ['rechnungen', 'Rechnungen'],
            buero() && (recht('finanzen.ansehen') || recht('finanzen.einzahlen')) && ['finanzen', 'Finanzen'],
            buero() && (recht('finanzen.kredit') || recht('finanzen.ansehen')) && ['kredite', 'Kredite'],
        ]);
        gruppe('Organisation', [
            buero() && recht('personal.ansehen') && ['personal', 'Personal'],
            recht('personal.einstellen') && ['stellen', 'Stellen'],
            buero() && (recht('personal.ansehen') || recht('personal.rollenbearbeiten')) && ['rollen', 'Rollen'],
            buero() && recht('standorte.verwalten') && ['standorte', 'Standorte'],
            buero() && modul('werkstatt') && ['betriebe', 'Betriebe'],
            ['anteile', 'Anteile'],
            ['bewertungen', 'Bewertungen'],
            buero() && (recht('fuhrpark.nutzen') || recht('fuhrpark.verwalten')) && ['fuhrpark', 'Fuhrpark'],
            buero() && recht('firma.profil') && ['profil', 'Profil'],
            ['firma', 'Firma'],
        ]);
    }
    if (S.amGewerbeamt) t.push(['gewerbeamt', 'Gewerbeamt']);
    return t;
}

function rahmen() {
    const f = S.f;
    document.documentElement.style.setProperty('--firma', (f && f.profil && f.profil.farbe) || '#ff7a45');
    $('#emblem').innerHTML = `<svg viewBox="0 0 24 24">${I[(f && f.profil && f.profil.icon) || 'gebaeude'] || I.gebaeude}</svg>`;
    const w = $('#wechsler');
    w.innerHTML = S.firmen.length ? S.firmen.map((x) => `<option value="${x.id}" ${f && x.id === f.id ? 'selected' : ''}>${esc(x.name)}${x.dienst ? ' ●' : ''}</option>`).join('')
        : '<option>Keine Firma</option>';
    w.disabled = S.firmen.length < 2;
    $('#branche').textContent = f ? `${f.branche} · ${f.sitz}` : 'Gewerbeamt';
    $('#me-rolle').textContent = f ? (f.ichInhaber ? 'Inhaber/in' : f.rolle || '–') : '–';
    $('#me-modus').textContent = f ? (buero() ? 'Büro-PC · volle Verwaltung' : 'Tablet · volle Verwaltung am Büro-PC') : (S.amGewerbeamt ? 'Gewerbeamt' : '');
    $('#device').className = `device ${f && !buero() ? 'tablet' : 'buero'}`;
    const t = tabs();
    const echte = t.filter(([k]) => k !== '#');
    if (!echte.find(([k]) => k === S.tab)) S.tab = echte.length ? echte[0][0] : 'uebersicht';
    $('#nav').innerHTML = t.map(([k, l]) => (k === '#' ? `<div class="nav-gruppe">${esc(l)}</div>`
        : `<button class="nav ${k === S.tab ? 'active' : ''}" data-tab="${k}">${ico(k)}${l}</button>`)).join('');
    $('#titel').textContent = (t.find(([k]) => k === S.tab) || [, 'Firma'])[1];
    const aktiv = $('#nav .active');
    if (aktiv) aktiv.scrollIntoView({ block: 'nearest' });
    const d = $('#dienst');
    d.hidden = !f;
    if (f) { d.textContent = f.dienst ? 'Dienst beenden' : 'Dienst beginnen'; d.className = f.dienst ? 'primary' : 'ghost'; }
    $('#hinweis').classList.toggle('hidden', !S.hinweis);
    $('#hinweis').textContent = S.hinweis || '';
}

async function zeichnen() {
    rahmen();
    const v = $('#view');
    const fn = { uebersicht: vUebersicht, kasse: vKasse, personal: vPersonal, rollen: vRollen, profil: vProfil, firma: vFirma, gewerbeamt: vGewerbeamt,
        auftraege: vAuftraege, kunden: vKunden, angebote: vAngebote, rechnungen: vRechnungen, finanzen: vFinanzen,
        lager: vLager, einkauf: vEinkauf, standorte: vStandorte, betriebe: vBetriebe, fuhrpark: vFuhrpark, service: vService, kueche: vKueche, logistik: vLogistik,
        npc: vNpc, kredite: vKredite, anteile: vAnteile, kette: vKette, vertraege: vVertraege, bewertungen: vBewertungen, stellen: vStellen }[S.tab];
    if (!S.f && S.tab !== 'gewerbeamt') {
        v.innerHTML = '<div class="lade">Du gehörst zu keiner Firma. Gründen kannst du im Gewerbeamt (Rathaus).</div>';
        return;
    }
    v.innerHTML = '<div class="lade">Lädt …</div>';
    v.innerHTML = await fn();
    v.scrollTop = 0;
    nachZeichnen();
}

async function laden(firmaId, bc = false) {
    const r = await api('start', { firma: firmaId, bc }, null);
    if (!r.ok) { toast(r.meldung, 'fehler'); return; }
    const d = r.daten;
    S.firmen = liste(d.firmen); S.f = d.firma || null; S.amGewerbeamt = !!d.gewerbeamt; S.katalog = liste(d.katalog);
    S.hinweis = d.hinweis || null;
    if (S.f) nui('modus', { modus: S.f.modus });
    await zeichnen();
}

async function uebersichtNeu() {
    if (!S.f) return;
    const r = await api('uebersicht');
    if (r.ok) S.f = r.daten;
}

// ---------------------------------------------------------------- Übersicht
async function vUebersicht() {
    await uebersichtNeu();
    const f = S.f;
    const tage = f.faellig ? Math.ceil((f.faellig - Date.now() / 1000) / 86400) : null;
    const lager = f.lager;
    const vorgaenge = liste(f.vorgaenge);
    const schnell = [];
    if (lager && recht('lager.ansehen')) schnell.push('<button class="ghost" data-tab="lager">Lager und Preise</button>');
    if (buero() && recht('einkauf.bestellen')) schnell.push('<button class="ghost" data-tab="einkauf">Ware bestellen</button>');
    return `<div class="grid g4">
            ${f.konto != null ? `<div class="card stat"><span class="k">Firmenkonto</span><span class="v mono">${geld(f.konto)}</span><span class="s">${buero() ? 'Buchungen und Zahlungen unter „Finanzen“' : 'Zahlungen am Büro-PC'}</span></div>` : ''}
            <div class="card stat"><span class="k">Ruf</span><span class="v">${sterneHtml(f.sterne || 0)}</span><span class="s">${f.ruf} von 100${f.bewertung && f.bewertung.anzahl ? ` · Kunden ${String(f.bewertung.schnitt).replace('.', ',')} (${f.bewertung.anzahl})` : ''}${f.ag ? ' · Anteilsgesellschaft' : ''}</span></div>
            <div class="card stat"><span class="k">Personal</span><span class="v">${f.personal.gesamt}<small> / ${f.personal.max + 1}</small></span><span class="s">${f.personal.online} online · ${f.personal.dienst} im Dienst</span></div>
            ${f.pacht > 0 ? `<div class="card stat ${f.rueckstand > 0 ? 'bad' : tage !== null && tage <= 1 ? 'warn' : ''}"><span class="k">Wochenpacht</span><span class="v mono">${geld(f.pacht)}</span>
                <span class="s">${f.rueckstand > 0 ? `${f.rueckstand} von ${f.insolvenzAb} Wochen offen!` : `nächste am ${datum(f.faellig)}`}</span></div>` : ''}
            ${lager ? `<div class="card stat ${lager.unterMindest ? 'warn' : ''}"><span class="k">Lager${lager.flaechen > 1 ? ` · ${lager.flaechen} Flächen` : ''}</span><span class="v">${lager.lager.stueck.toLocaleString('de-DE')}<small> Stück</small></span><span class="s">${lager.unterMindest ? `${lager.unterMindest} Artikel unter Mindestbestand` : `${lager.lager.sorten} Sorten${lager.regal ? ` · Regal ${lager.regal.stueck} Stück` : ''}`}</span></div>` : ''}
        </div>
        <div class="grid g2">
            <div class="card">
                <div class="card-kopf"><h2>Betrieb</h2>${f.kannOeffnen ? `<span class="chip ${f.offen ? 'gut' : ''}">${f.offen ? 'Geöffnet' : 'Geschlossen'}</span>` : ''}</div>
                <div class="hint">${esc(f.profil && f.profil.beschreibung) || 'Noch keine Beschreibung.'}</div>
                ${f.profil && f.profil.zeiten ? `<div class="hint">Öffnungszeiten: ${esc(f.profil.zeiten)}</div>` : ''}
                <div class="zeile">
                    ${f.kannOeffnen && recht('firma.oeffnen') ? `<button class="${f.offen ? 'ghost' : 'primary'}" id="oeffnen">${f.offen ? 'Schließen' : 'Öffnen'}</button>` : ''}
                    ${schnell.join('')}
                </div>
                ${!buero() ? '<div class="hint">Personal, Rollen und Profil verwaltest du am Büro-PC (Standort, eigene Immobilie oder Business-Center im Gewerbeamt).</div>' : ''}
            </div>
            <div class="card">
                <h2>Firma</h2>
                <div class="summe">
                    <span class="hint">Branche</span><span>${esc(f.branche)}</span>
                    <span class="hint">Sitz</span><span>${esc(f.sitz)}</span>
                    <span class="hint">Inhaber/in</span><span>${esc(f.inhaber)}</span>
                    <span class="hint">Deine Rolle</span><span>${esc(f.ichInhaber ? 'Inhaber/in' : f.rolle)}</span>
                </div>
            </div>
        </div>
        ${vorgaenge.length ? `<h2>Letzte Vorgänge</h2>${audittabelle(vorgaenge)}` : ''}`;
}

const AKTIONEN = {
    'firma.gruendung': 'Firma gegründet', 'firma.profil': 'Profil geändert', 'firma.oeffnen': 'Geöffnet/geschlossen', 'firma.verkauf': 'Firma verkauft',
    'personal.einstellen': 'Eingestellt', 'personal.entlassen': 'Entlassen', 'personal.kuendigen': 'Gekündigt', 'personal.rolle': 'Rolle geändert',
    'rolle.anlegen': 'Rolle angelegt', 'rolle.bearbeiten': 'Rolle bearbeitet', 'rolle.loeschen': 'Rolle gelöscht', 'preise.setzen': 'Preis gesetzt',
    'kasse.kassieren': 'Kassiert', 'einkauf.bestellen': 'Ware bestellt', 'firma.aufloesen': 'Aufgelöst',
    'finanzen.einzahlen': 'Eingezahlt', 'finanzen.auszahlen': 'Ausgezahlt', 'finanzen.ueberweisen': 'Überwiesen',
    'kunden.anlegen': 'Kontakt angelegt', 'kunden.bearbeiten': 'Kontakt bearbeitet', 'kunden.archivieren': 'Kontakt entfernt',
    'angebote.speichern': 'Angebot gespeichert', 'angebote.senden': 'Angebot gesendet', 'angebote.angenommen': 'Angebot angenommen',
    'angebote.abgelehnt': 'Angebot abgelehnt', 'angebote.loeschen': 'Angebot gelöscht',
    'auftraege.anlegen': 'Auftrag angelegt', 'auftraege.bearbeiten': 'Auftrag bearbeitet', 'auftraege.zuweisen': 'Auftrag zugewiesen', 'auftraege.status': 'Auftragsstatus',
    'rechnungen.erstellen': 'Rechnung gestellt', 'rechnungen.stornieren': 'Rechnung storniert', 'rechnungen.bezahlen': 'Rechnung bezahlt', 'rechnungen.eingang': 'Zahlung eingegangen',
    'lager.artikel': 'Artikel geändert', 'lager.inventur': 'Inventur', 'standorte.kaufen': 'Fläche gekauft', 'standorte.entfernen': 'Fläche abgegeben',
    'npc.annehmen': 'Kundenauftrag angenommen', 'npc.erledigt': 'Kundenauftrag erledigt', 'npc.abbrechen': 'Kundenauftrag abgebrochen', ruf: 'Ruf geändert',
    'anteile.umwandeln': 'Anteilsgesellschaft', 'anteile.verkauf': 'Anteile verkauft', 'anteile.ausschuettung': 'Ausschüttung', 'firma.eigentuemerwechsel': 'Eigentümerwechsel',
    'vertrag.anbieten': 'Vertrag angeboten', 'vertrag.annehmen': 'Vertrag angenommen', 'vertrag.gekuendigt': 'Vertrag gekündigt', 'vertrag.abgelehnt': 'Vertrag abgelehnt',
    'vertrag.zurueckgezogen': 'Vertrag zurückgezogen', 'vertrag.ausfall': 'Lieferung ausgefallen',
    'betrieb.kaufen': 'Betrieb übernommen', 'betrieb.rueckgabe': 'Betrieb zurückgegeben', 'betrieb.dienst': 'Dienst im Betrieb',
    'einkauf.firma': 'Bei Firma bestellt', 'einkauf.stornieren': 'Bestellung storniert', 'einkauf.wareneingang': 'Ware geliefert',
    'bestellungen.annehmen': 'Bestellung angenommen', 'bestellungen.ablehnen': 'Bestellung abgelehnt', 'bestellungen.liefern': 'Bestellung geliefert',
    'fuhrpark.kauf': 'Fahrzeug gekauft', 'fuhrpark.einbringen': 'Fahrzeug eingebracht', 'fuhrpark.zuweisen': 'Fahrzeug zugewiesen',
    'fuhrpark.schluessel': 'Schlüssel genommen', 'fuhrpark.herausnehmen': 'Fahrzeug abgegeben',
    'gastro.bon': 'Bon aufgenommen', 'gastro.storno': 'Bon storniert', 'gastro.abrechnen': 'Tisch abgerechnet',
    'logistik.versenden': 'Per Spedition versendet', 'logistik.zurueckziehen': 'Fracht zurückgezogen', 'logistik.annehmen': 'Fracht angenommen',
    'logistik.ablehnen': 'Fracht abgelehnt', 'logistik.abholen': 'Fracht abgeholt', 'logistik.zustellen': 'Fracht zugestellt', 'logistik.aufgebrochen': 'Frachtkiste aufgebrochen',
};
function auditText(a) {
    let d = {};
    try { d = JSON.parse(a.details || '{}') || {}; } catch { d = {}; }
    const teile = [d.id != null ? `#${d.id}` : null, d.name, d.zu, d.kunde, d.item, d.betrag != null ? geld(d.betrag) : null, d.preis != null ? geld(d.preis) : null].filter(Boolean);
    return `${AKTIONEN[a.aktion] || a.aktion}${teile.length ? ` – ${teile.join(' · ')}` : ''}`;
}
function audittabelle(l) {
    return `<table class="tabelle"><thead><tr><th>Wann</th><th>Wer</th><th>Vorgang</th></tr></thead><tbody>${l.map((a) =>
        `<tr><td class="mono hint">${datumZeit(a.zeit)}</td><td>${esc(a.akteur_name)}</td><td>${esc(auditText(a))}</td></tr>`).join('')}</tbody></table>`;
}

// ---------------------------------------------------------------- Kasse
async function vKasse() {
    const nahe = liste(await nui('nahe', { radius: 4 }));
    return `<div class="card">
            <h2>Kunden abkassieren</h2>
            <div class="hint">Der Kunde steht vor dir und bestätigt die Zahlung (erst Bargeld, dann Karte). 10 % Umsatzsteuer gehen an die Staatskasse.</div>
            ${!S.f.dienst ? '<div class="hint" style="color:var(--warning)">Kassieren geht nur im Dienst – oben „Dienst beginnen“.</div>' : ''}
            <div class="grid g3">
                <label class="feld"><span>Kunde</span><select id="k-kunde">${nahe.length ? nahe.map((p) => `<option value="${p.id}">Person ${p.id} (${String(p.abstand).replace('.', ',')} m)</option>`).join('') : '<option value="">Niemand in der Nähe</option>'}</select></label>
                <label class="feld"><span>Betrag ($)</span><input type="number" id="k-betrag" min="1" max="100000" placeholder="z. B. 45"></label>
                <label class="feld"><span>Wofür</span><input type="text" id="k-zweck" maxlength="80" placeholder="z. B. 2x Burger, 1x eCola"></label>
            </div>
            <div class="zeile"><button class="primary" id="k-los" ${nahe.length && S.f.dienst ? '' : 'disabled'}>Kassieren</button><button class="ghost" data-tab="kasse">Neu suchen</button></div>
        </div>`;
}

// ---------------------------------------------------------------- Personal
async function vPersonal() {
    const r = await api('personal.liste');
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    const d = r.daten;
    const rollen = liste(d.rollen);
    const m = liste(d.mitglieder);
    const nahe = recht('personal.einstellen') ? liste(await nui('nahe', { radius: 5 })) : [];
    return `${recht('personal.einstellen') ? `<div class="card"><div class="card-kopf"><h2>Einstellen</h2><span class="hint">${m.length} von ${d.max} Mitarbeitern</span></div>
            <div class="zeile"><select id="p-ziel" style="max-width:280px">${nahe.length ? nahe.map((p) => `<option value="${p.id}">Person ${p.id} (${String(p.abstand).replace('.', ',')} m)</option>`).join('') : '<option value="">Niemand neben dir</option>'}</select>
            <button class="primary" id="p-einstellen" ${nahe.length ? '' : 'disabled'}>Einstellen</button><span class="hint">Die Person muss zustimmen und startet in der niedrigsten Rolle.</span></div></div>` : ''}
        <h2>Mitarbeiter <span class="count">${m.length + 1}</span></h2>
        <table class="tabelle"><thead><tr><th>Name</th><th>Rolle</th><th>Lohn</th><th>Status</th><th>Seit</th><th></th></tr></thead><tbody>
            <tr><td><span class="punkt"></span>${esc(d.inhaber)}</td><td><span class="chip akzent">Inhaber/in</span></td><td class="hint">–</td><td class="hint">–</td><td class="hint">–</td><td></td></tr>
            ${m.map((x) => `<tr><td><span class="punkt ${x.dienst ? 'dienst' : x.online ? 'an' : ''}"></span>${esc(x.name)}</td>
                <td>${recht('personal.rollen') ? `<select data-rolle="${esc(x.cid)}" style="max-width:200px">${rollen.map((ro) => `<option value="${ro.id}" ${ro.id === x.rolle ? 'selected' : ''}>${esc(ro.name)}</option>`).join('')}</select>` : esc(x.rolleName)}</td>
                <td class="mono">${geld(x.lohn)}</td>
                <td>${x.dienst ? '<span class="chip akzent">im Dienst</span>' : x.online ? '<span class="chip gut">online</span>' : '<span class="chip">offline</span>'}</td>
                <td class="hint">${datum(x.seit)}</td>
                <td><div class="aktionen">${recht('personal.entlassen') ? `<button class="danger klein" data-entlassen="${esc(x.cid)}" data-name="${esc(x.name)}">Entlassen</button>` : ''}</div></td></tr>`).join('')}
        </tbody></table>
        <div class="hint">Lohn wird je ${10} Minuten im Dienst vom Firmenkonto gezahlt. Rollen ändern und entlassen geht nur bei Personen unterhalb deiner eigenen Rolle.</div>`;
}

// ---------------------------------------------------------------- Rollen
let rollenDaten = null;
async function vRollen() {
    const r = await api('rollen.liste');
    if (!r.ok) return `<div class="lade">${esc(r.meldung)}</div>`;
    rollenDaten = r.daten;
    const l = liste(rollenDaten.rollen).slice().reverse();
    const darf = recht('personal.rollenbearbeiten');
    return `<div class="zeile"><span class="hint" style="flex:1">Höherer Rang = höher gestellt. Du kannst nur Rollen unterhalb deiner eigenen bearbeiten und nur Rechte vergeben, die du selbst hast.</span>
            ${darf ? '<button class="primary" data-rolle-neu="1">Neue Rolle</button>' : ''}</div>
        ${rollenDaten.ichInhaber ? `<div class="card"><div class="card-kopf"><h2>Geschäftsführergehalt (Inhaber)</h2><span class="chip">${geld(rollenDaten.inhaberLohn)} je ${rollenDaten.lohnIntervall} Min.</span></div>
            <div class="hint">Dein eigenes Gehalt vom Firmenkonto – nur im Dienst, höchstens ${geld(rollenDaten.inhaberLohnMax)} je ${rollenDaten.lohnIntervall} Min. Gilt auch, solange ein Gründungskredit läuft (Auszahlungen sind dann gesperrt).
                Mit einer Firma gibt es kein Arbeitslosengeld vom Staat.</div>
            <div class="zeile"><label class="feld" style="flex:1"><span>Betrag ($ je ${rollenDaten.lohnIntervall} Min.)</span><input type="number" id="inhaber-lohn" min="0" max="${rollenDaten.inhaberLohnMax}" value="${rollenDaten.inhaberLohn}"></label>
                <button class="primary" id="inhaber-lohn-speichern">Speichern</button></div></div>` : ''}
        <div class="grid g2">${l.map((ro) => `<div class="card">
            <div class="card-kopf"><h2>${esc(ro.name)} <span class="chip">Rang ${ro.rang}</span></h2><span class="chip">${ro.personen} Person${ro.personen === 1 ? '' : 'en'}</span></div>
            <div class="hint">${geld(ro.lohn)} je ${rollenDaten.lohnIntervall} Min. im Dienst · Tageslimit ${geld(ro.limit)} · ${ro.alles ? 'alle Rechte' : `${liste(ro.rechte).length} Rechte`}${rangImBetrieb(ro)}</div>
            <div class="hint">${ro.alles ? 'Darf alles (wie der Inhaber).' : esc(liste(ro.rechte).map(rechtLabel).join(', ') || 'keine Rechte')}</div>
            ${ro.bearbeitbar ? `<div class="zeile"><button class="ghost klein" data-rolle-bearbeiten="${ro.id}">Bearbeiten</button><button class="danger klein" data-rolle-loeschen="${ro.id}" data-name="${esc(ro.name)}">Löschen</button></div>` : ''}
        </div>`).join('')}</div>`;
}
function rangImBetrieb(ro) {
    const br = rollenDaten.betriebsRaenge;
    if (!br) return '';
    const g = liste(br.liste).find((x) => x.wert === ro.jobGrad);
    return ` · ${esc(br.label)}: ${g ? esc(g.label) : 'automatisch'}`;
}
function rechtLabel(k) {
    for (const g of S.katalog) for (const r of liste(g.rechte)) if (r.key === k) return r.label;
    return k;
}
function rolleFormular(ro) {
    const eigen = rollenDaten.eigeneRechte || {};
    const hat = new Set(liste(ro && ro.rechte));
    const gruppen = S.katalog.map((g) => `<div class="rechte-gruppe"><b>${esc(g.gruppe)}</b>${liste(g.rechte).map((r) => {
        const aus = !eigen[r.key];
        return `<label class="check ${aus ? 'aus' : ''}"><input type="checkbox" data-recht="${r.key}" ${hat.has(r.key) ? 'checked' : ''} ${aus ? 'disabled' : ''}>${esc(r.label)}</label>`;
    }).join('')}</div>`).join('');
    const maxRang = Math.min(99, rollenDaten.eigenerRang - 1);
    const br = rollenDaten.betriebsRaenge;
    blatt(`<h3>${ro ? 'Rolle bearbeiten' : 'Neue Rolle'}</h3>
        <div class="grid g3">
            <label class="feld"><span>Name</span><input type="text" id="r-name" maxlength="40" value="${esc(ro ? ro.name : '')}"></label>
            <label class="feld"><span>Rang (1–${maxRang})</span><input type="number" id="r-rang" min="1" max="${maxRang}" value="${ro ? ro.rang : 1}"></label>
            <label class="feld"><span>Lohn je ${rollenDaten.lohnIntervall} Min. ($)</span><input type="number" id="r-lohn" min="0" max="1000" value="${ro ? ro.lohn : 0}"></label>
        </div>
        <label class="feld"><span>Tageslimit für Auszahlung, Überweisung und Eingangsrechnungen ($, höchstens ${geld(rollenDaten.eigenesLimit)})</span>
            <input type="number" id="r-limit" min="0" max="${rollenDaten.eigenesLimit}" value="${ro ? ro.limit : Math.min(5000, rollenDaten.eigenesLimit)}"></label>
        ${rollenDaten.ichInhaber ? `<label class="check"><input type="checkbox" id="r-alles" ${ro && ro.alles ? 'checked' : ''}>Alle Rechte (Geschäftsführung)</label>` : ''}
        ${br ? `<label class="feld"><span>Rang in der übernommenen ${esc(br.label)} (Qbox-Rang beim Dienst an der Stempeluhr)</span><select id="r-grad">
            <option value="">automatisch aus den Rechten</option>${liste(br.liste).map((g) => `<option value="${g.wert}" ${ro && ro.jobGrad === g.wert ? 'selected' : ''}>${esc(g.label)}</option>`).join('')}</select></label>` : ''}
        <div class="grid g2" style="max-height:44vh;overflow:auto">${gruppen}</div>
        <div class="knoepfe"><button class="ghost" data-a="0">Abbrechen</button><button class="primary" id="r-speichern" data-id="${ro ? ro.id : ''}">Speichern</button></div>`, 'breit');
}

// ---------------------------------------------------------------- Profil
let profilWahl = null;
async function vProfil() {
    const p = S.f.profil || {};
    profilWahl = { farbe: p.farbe, icon: p.icon };
    return `<div class="card">
            <label class="feld"><span>Beschreibung (öffentlich, max. 500 Zeichen)</span><textarea id="pr-text" maxlength="500">${esc(p.beschreibung)}</textarea></label>
            <label class="feld"><span>Öffnungszeiten</span><input type="text" id="pr-zeiten" maxlength="80" value="${esc(p.zeiten)}" placeholder="z. B. täglich 18–24 Uhr"></label>
            ${profilWahlHtml()}
            <div class="zeile"><button class="primary" id="pr-speichern">Profil speichern</button></div>
        </div>`;
}
function profilWahlHtml() {
    const farben = ['#ff7a45', '#3ddc97', '#6aa8ff', '#ffc145', '#ff6b78', '#b48cff', '#2fd3c6', '#eef1f6'];
    const icons = ['gebaeude', 'laden', 'essen', 'kaffee', 'werkzeug', 'lkw', 'schild', 'kamera', 'stern', 'blatt'];
    return `<div class="feld"><span>Farbe</span><div class="farben">${farben.map((c) => `<button class="farbe ${profilWahl.farbe === c ? 'an' : ''}" style="background:${c}" data-farbe="${c}" aria-label="Farbe ${c}"></button>`).join('')}</div></div>
        <div class="feld"><span>Symbol</span><div class="icons">${icons.map((n) => `<button class="icon-wahl ${profilWahl.icon === n ? 'an' : ''}" data-icon="${n}" aria-label="${n}">${ico(n)}</button>`).join('')}</div></div>`;
}

// ---------------------------------------------------------------- Firma (Einstellungen, Verkauf)
async function vFirma() {
    const f = S.f;
    const teile = [];
    if (!f.ichInhaber) {
        teile.push(`<div class="card"><h2>Kündigen</h2><div class="hint">Du verlässt „${esc(f.name)}“. Zurück kommst du nur, wenn dich jemand wieder einstellt.</div>
            <div class="zeile"><button class="danger" id="f-kuendigen">Kündigen</button></div></div>`);
    } else if (buero()) {
        const nahe = liste(await nui('nahe', { radius: 5 }));
        teile.push(`<div class="grid g2">
            <div class="card"><h2>An eine Person verkaufen</h2><div class="hint">Mit Konto, Lager und Personal. Der Käufer steht neben dir, stimmt zu und zahlt von seinem Bankkonto.</div>
                <div class="grid g2"><label class="feld"><span>Käufer</span><select id="v-ziel">${nahe.length ? nahe.map((p) => `<option value="${p.id}">Person ${p.id} (${String(p.abstand).replace('.', ',')} m)</option>`).join('') : '<option value="">Niemand neben dir</option>'}</select></label>
                <label class="feld"><span>Preis ($)</span><input type="number" id="v-preis" min="1"></label></div>
                <div class="zeile"><button class="primary" id="v-person" ${nahe.length ? '' : 'disabled'}>Verkaufen</button></div></div>
            <div class="card"><h2>Aufgeben</h2><div class="hint">${f.rueckkauf > 0 ? `Die Stadt kauft die Gewerbefläche für ${geld(f.rueckkauf)} zurück.` : 'Die Firma wird aufgelöst.'} Das Restguthaben des Firmenkontos geht auf dein Bankkonto, Lager und Regal werden geräumt, das Personal wird entlassen.</div>
                <div class="zeile"><button class="danger" id="v-stadt">Firma aufgeben …</button></div></div>
        </div>`);
        if (f.vorgaenge) {
            const r = await api('audit.liste');
            if (r.ok) teile.push(`<h2>Protokoll</h2>${liste(r.daten).length ? audittabelle(liste(r.daten)) : '<div class="hint">Noch keine Einträge.</div>'}`);
        }
    } else {
        teile.push('<div class="card"><div class="hint">Verkaufen und Aufgeben gehen nur am Büro-PC.</div></div>');
    }
    return teile.join('');
}

// ---------------------------------------------------------------- Gewerbeamt: Business-Center + Gründungsassistent
const SCHRITTE = ['Branche', 'Name', 'Auftritt', 'Sitz', 'Kapital', 'Prüfen'];
async function vGewerbeamt() {
    if (S.wizard) return wizardHtml();
    const bc = S.firmen.map((x) => `<button class="card klickbar" data-bc="${x.id}"><div class="card-kopf"><h2>${esc(x.name)}</h2>${x.dienst ? '<span class="chip akzent">im Dienst</span>' : ''}</div><span class="hint">${esc(x.branche)}</span></button>`).join('');
    return `<div class="grid g2">
            <div class="card"><h2>Firma gründen</h2>
                <div class="hint">Branche wählen, Namen prüfen lassen, Sitz festlegen (Gewerbefläche, eigene Immobilie oder ohne – dann arbeitest du hier im Business-Center), Kosten bestätigen.</div>
                <div class="zeile"><button class="primary" id="g-start">Gründung starten</button></div></div>
            <div class="card"><h2>Business-Center</h2>
                <div class="hint">Büro-PC für deine Firmen mit vollem Zugriff. Tagespass vom Firmenkonto, wenn die Firma hier noch keinen gültigen Pass hat.</div>
                ${S.firmen.length ? '' : '<div class="hint">Du gehörst noch zu keiner Firma.</div>'}</div>
        </div>
        ${S.firmen.length ? `<h2>Deine Firmen</h2><div class="grid g3">${bc}</div>` : ''}`;
}

// Branchen mit übernehmbaren Betrieben (Kfz-Werkstatt): gekauft wird nach der Gründung am Büro-PC → Betriebe
function betriebeHinweis(b) {
    const l = liste(b.betriebe);
    const frei = l.filter((x) => x.frei).length;
    return `<div class="card"><h2>Werkstatt nach der Gründung übernehmen</h2>
        <div class="hint">Werkstätten sind keine Gewerbefläche: Nach der Gründung übernimmst du eine am <b>Büro-PC → Betriebe</b>
        (ohne eigene Fläche: hier im Business-Center). Den Kaufpreis zahlt das Firmenkonto – plane das Startkapital entsprechend.
        Höchstens 2 Werkstätten je Firma. ${frei ? `Zurzeit ${frei} frei.` : 'Zurzeit ist keine frei.'}</div>
        <div class="summe">${l.map((x) => `<span>${esc(x.label)} <span class="hint">· ${x.frei ? 'frei' : x.betreiber ? `geführt von ${esc(x.betreiber)}` : 'noch nicht eingerichtet'}</span></span>
            <span class="mono">${geld(x.preis)} · ${geld(x.pacht)}/Woche</span>`).join('')}</div></div>`;
}

function wizardHtml() {
    const w = S.wizard;
    const d = w.daten;
    const b = liste(d.branchen).find((x) => x.key === w.branche);
    const kopf = `<div class="schritte">${SCHRITTE.map((t, i) => `<span class="schritt ${i === w.schritt ? 'an' : i < w.schritt ? 'fertig' : ''}"><b>${i + 1}</b>${t}</span>`).join('')}</div>`;
    let inhalt = '';
    if (w.schritt === 0) {
        const gruppen = {};
        for (const x of liste(d.branchen)) (gruppen[x.gruppe] = gruppen[x.gruppe] || []).push(x);
        inhalt = `<div class="hint">Eigene Firmen: ${d.limits.eigene}/${d.limits.maxEigene} · Mitgliedschaften: ${d.limits.mitgliedschaften}/${d.limits.maxMitgliedschaften}</div>
            ${Object.entries(gruppen).map(([g, l]) => `<h2>${esc(g)}</h2><div class="grid g3">${l.map((x) => `<button class="card klickbar ${w.branche === x.key ? 'gewaehlt' : ''}" data-branche="${x.key}">
                <b>${esc(x.label)}</b><span class="hint">${esc(x.beschreibung || '')}</span>
                <span class="hint">Gründung ${geld(x.kosten)}${x.startkapital ? ` · Startkapital ab ${geld(x.startkapital)}` : ''} · ${x.sitz.standort && !x.sitz.keiner ? 'braucht Gewerbefläche' : 'auch ohne Gewerbefläche'}</span></button>`).join('')}</div>`).join('')}`;
        if (b && liste(b.betriebe).length) inhalt = betriebeHinweis(b) + inhalt; // oben, sonst unter allen Branchen versteckt
    } else if (w.schritt === 1) {
        inhalt = `<label class="feld"><span>Firmenname (${d.regeln.min}–${d.regeln.max} Zeichen)</span><input type="text" id="w-name" maxlength="${d.regeln.max}" value="${esc(w.name || '')}" placeholder="z. B. Müllers Imbiss"><span class="status ${w.nameOk ? 'ok' : 'fehler'}" id="w-name-status">${esc(w.nameMeldung || '')}</span></label>
            <label class="feld"><span>Beschreibung (öffentlich, optional)</span><textarea id="w-text" maxlength="500">${esc(w.beschreibung || '')}</textarea></label>`;
    } else if (w.schritt === 2) {
        profilWahl = profilWahl || { farbe: '#ff7a45', icon: 'gebaeude' };
        inhalt = `${profilWahlHtml()}<label class="feld"><span>Öffnungszeiten (optional)</span><input type="text" id="w-zeiten" maxlength="80" value="${esc(w.zeiten || '')}"></label>`;
    } else if (w.schritt === 3) {
        const opt = [];
        if (b.sitz.standort) opt.push(`<h2>Gewerbefläche</h2>${liste(b.standorte).length ? `<div class="grid g2">${liste(b.standorte).map((s) => `<button class="card klickbar ${w.sitz === 'standort' && w.standort === s.id ? 'gewaehlt' : ''}" data-standort="${s.id}">
                <b>${esc(s.name)}</b><span class="hint">Kaufpreis ${geld(s.preis)} · Pacht ${geld(s.pacht)}/Woche</span>${s.coords ? `<span class="hint" data-wegpunkt="${s.coords.x}|${s.coords.y}" style="text-decoration:underline">Auf der Karte markieren</span>` : ''}</button>`).join('')}</div>`
            : '<div class="hint">Zurzeit ist keine passende Gewerbefläche frei.</div>'}`);
        if (b.sitz.immobilie) opt.push(`<h2>Eigene Immobilie</h2>${liste(d.immobilien).length ? `<div class="grid g2">${liste(d.immobilien).map((o) => `<button class="card klickbar ${w.sitz === 'immobilie' && w.immobilie === o.id ? 'gewaehlt' : ''}" data-immobilie="${o.id}"><b>${esc(o.name)}</b><span class="hint">${esc(o.adresse || '')}</span><span class="hint">Büro-PC: drinnen mit /firma</span></button>`).join('')}</div>`
            : '<div class="hint">Du besitzt oder mietest keine passende Immobilie.</div>'}`);
        if (liste(b.betriebe).length) opt.unshift(betriebeHinweis(b));
        if (b.sitz.keiner) opt.push(`<h2>Ohne Gewerbefläche</h2><button class="card klickbar ${w.sitz === 'keiner' ? 'gewaehlt' : ''}" data-keiner="1"><b>Business-Center</b><span class="hint">Verwaltung hier im Gewerbeamt (Tagespass vom Firmenkonto), unterwegs per Tablet. Kein Lager, keine Pacht.</span></button>`);
        inhalt = opt.join('');
    } else if (w.schritt === 4) {
        inhalt = `<label class="feld"><span>Eigenes Startkapital aufs Firmenkonto ($)${b.startkapital ? ` – mindestens ${geld(b.startkapital)}` : ''}</span><input type="number" id="w-kapital" min="${b.startkapital || 0}" value="${w.startkapital ?? b.startkapital ?? 0}"></label>
            <div class="hint">Mit dem Startkapital zahlt die Firma Löhne, Pacht und Einkauf. Ohne Guthaben bleiben Löhne aus; nach ${4} offenen Pachtwochen ist die Firma insolvent.</div>
            ${foerderungHtml(b)}`;
    } else {
        const s = w.sitz === 'standort' ? liste(b.standorte).find((x) => x.id === w.standort) : null;
        const o = w.sitz === 'immobilie' ? liste(d.immobilien).find((x) => x.id === w.immobilie) : null;
        const k = kreditRechnung();
        const gesamt = b.kosten + (s && !k ? s.preis : 0) + (Number(w.startkapital) || 0);
        inhalt = `<div class="grid g2"><div class="card"><h2>${esc(w.name)}</h2><div class="hint">${esc(b.label)} · ${s ? esc(s.name) : o ? esc(o.name) : 'Business-Center'}</div>
                <div class="hint">${esc(w.beschreibung || '')}</div></div>
            <div class="card"><h2>Kosten</h2><div class="summe">
                <span>Gründung (Gewerbeanmeldung)</span><span class="mono">${geld(b.kosten)}</span>
                ${s && !k ? `<span>Gewerbefläche ${esc(s.name)}</span><span class="mono">${geld(s.preis)}</span>` : ''}
                <span>Startkapital (aufs Firmenkonto)</span><span class="mono">${geld(w.startkapital)}</span>
                <span class="gesamt">Du zahlst</span><span class="gesamt mono">${geld(gesamt)}</span></div>
                ${k ? `<div class="summe"><span>Gründungskredit (Staatsbank)</span><span class="mono">${geld(k.betrag)}</span>
                    ${s ? `<span>davon Gewerbefläche ${esc(s.name)}</span><span class="mono">−${geld(s.preis)}</span>` : ''}
                    <span>Rückzahlung</span><span class="mono">${k.wochen} × ${geld(k.rate)}</span></div>` : ''}
                ${w.zuschuss ? `<div class="hint">Gründungszuschuss ${geld(d.foerderung.zuschuss.betrag)} vom Arbeitsamt kommt dazu (nicht rückzahlbar).</div>` : ''}
                ${k ? `<div class="hint">Firmenkonto zum Start: ${geld((Number(w.startkapital) || 0) + k.betrag - (s ? s.preis : 0) + (w.zuschuss ? d.foerderung.zuschuss.betrag : 0))}. Bis zur Tilgung keine Auszahlungen an dich, keine Überweisungen an dich oder deine Firmen, keine Ausschüttung. Fällt der Kredit aus, bekommst du auch privat keinen mehr.</div>` : ''}
                ${liste(b.betriebe).length ? '<div class="hint">Die Werkstatt selbst übernimmst du danach am Büro-PC → Betriebe (Kaufpreis vom Firmenkonto).</div>' : ''}
                <div class="hint">Du hast ${geld(d.geld.bank)} auf der Bank und ${geld(d.geld.bar)} bar. Bezahlt wird komplett von der Bank, sonst komplett bar.${s ? ` Danach ${geld(s.pacht)} Pacht pro Woche vom Firmenkonto.` : ''}</div></div></div>`;
    }
    const weiterOk = wizardWeiterOk();
    return `${kopf}<div class="card" style="flex:1">${inhalt}
        <div class="fuss"><button class="ghost" id="w-zurueck">${w.schritt === 0 ? 'Abbrechen' : 'Zurück'}</button>
            ${w.schritt < SCHRITTE.length - 1 ? `<button class="primary" id="w-weiter" ${weiterOk ? '' : 'disabled'}>Weiter</button>` : '<button class="primary" id="w-gruenden">Kostenpflichtig gründen</button>'}</div></div>`;
}

// Gründungskredit / Gründungszuschuss (Schritt Kapital)
function kreditRechnung() {
    const w = S.wizard;
    const k = w.daten.foerderung && w.daten.foerderung.kredit;
    const betrag = Number(w.kreditBetrag) || 0;
    if (!k || betrag <= 0) return null;
    const wochen = Number(w.kreditWochen) || k.laufzeit[1];
    const zins = Math.floor(betrag * k.zinsProWoche * wochen + 0.5);
    return { betrag, wochen, zins, rate: Math.ceil((betrag + zins) / wochen), mindestEigen: Math.ceil(betrag * k.eigenanteil / (1 - k.eigenanteil)) };
}

function foerderungHtml(b) {
    const w = S.wizard;
    const fo = w.daten.foerderung;
    if (!fo) return '';
    const k = fo.kredit, z = fo.zuschuss;
    const r = kreditRechnung();
    const s = w.sitz === 'standort' ? liste(b.standorte).find((x) => x.id === w.standort) : null;
    const eigen = Number(w.startkapital) || 0;
    let status = '';
    if (r) {
        if (eigen < r.mindestEigen) status = `<span class="status fehler">Eigenanteil ${Math.round(k.eigenanteil * 100)} %: mindestens ${geld(r.mindestEigen)} eigenes Startkapital.</span>`;
        else if (s && eigen + r.betrag < s.preis) status = `<span class="status fehler">Kredit + Startkapital reichen nicht für die Fläche (${geld(s.preis)}).</span>`;
        else status = `<span class="status ok">${r.wochen} Wochenraten zu ${geld(r.rate)} (Zins ${geld(r.zins)}), erste Rate nach ${(1 + k.tilgungsfrei) * 7} Tagen.${s ? ` Die Fläche (${geld(s.preis)}) wird vom Kredit bezahlt.` : ''}</span>`;
    }
    const wochenOpt = [];
    for (let i = k.laufzeit[0]; i <= k.laufzeit[1]; i += 1) wochenOpt.push(`<option value="${i}" ${Number(w.kreditWochen || k.laufzeit[1]) === i ? 'selected' : ''}>${i} Wochen</option>`);
    return `<div class="grid g2">
        <div class="card"><h2>Gründungskredit (Staatsbank)</h2>
            ${k.gesperrt ? '<div class="hint">Nach einem Zahlungsausfall vergibt die Staatsbank keinen Kredit mehr.</div>' : `
            <div class="hint">Bis ${geld(k.max)} aufs Firmenkonto – auch ohne Job. Eigenanteil ${Math.round(k.eigenanteil * 100)} % (eigenes Startkapital am Gesamtkapital),
                Zins ${(k.zinsProWoche * 100).toLocaleString('de-DE')} % je Woche, ${k.tilgungsfrei} Wochen tilgungsfrei. Eine Gewerbefläche wird davon bezahlt.</div>
            <label class="feld"><span>Kreditbetrag ($, 0 = kein Kredit)</span><input type="number" id="w-kredit" min="0" max="${k.max}" step="1000" value="${w.kreditBetrag || 0}"></label>
            <label class="feld"><span>Laufzeit</span><select id="w-kredit-wochen">${wochenOpt.join('')}</select></label>
            ${status}`}</div>
        <div class="card"><h2>Gründungszuschuss (Arbeitsamt)</h2>
            <div class="hint">Einmalig ${geld(z.betrag)} aufs Firmenkonto, nicht rückzahlbar – für Arbeitslose.</div>
            <label class="check ${z.moeglich ? '' : 'aus'}"><input type="checkbox" id="w-zuschuss" ${w.zuschuss ? 'checked' : ''} ${z.moeglich ? '' : 'disabled'}>Zuschuss beantragen</label>
            ${z.moeglich ? '' : `<div class="hint">${esc(z.grund || '')}</div>`}</div></div>`;
}

function wizardWeiterOk() {
    const w = S.wizard;
    if (w.schritt === 4) {
        const r = kreditRechnung();
        if (!r) return true;
        const b = liste(w.daten.branchen).find((x) => x.key === w.branche);
        const s = w.sitz === 'standort' ? liste(b.standorte).find((x) => x.id === w.standort) : null;
        const eigen = Number(w.startkapital) || 0;
        return eigen >= r.mindestEigen && (!s || eigen + r.betrag >= s.preis);
    }
    if (w.schritt === 0) return !!w.branche;
    if (w.schritt === 1) return !!w.nameOk;
    if (w.schritt === 3) return w.sitz === 'keiner' || (w.sitz === 'standort' && w.standort) || (w.sitz === 'immobilie' && w.immobilie);
    return true;
}

let nameTimer = null;
function namePruefen() {
    clearTimeout(nameTimer);
    const w = S.wizard;
    w.name = $('#w-name').value; w.nameOk = false;
    $('#w-name-status').textContent = ''; $('#w-weiter').disabled = true;
    nameTimer = setTimeout(async () => {
        const r = await api('gruendung.name', { name: w.name }, null);
        if (!S.wizard || S.wizard.name !== w.name) return;
        w.nameOk = r.ok; w.nameMeldung = r.ok ? 'Name ist frei.' : r.meldung;
        const st = $('#w-name-status');
        if (st) { st.textContent = w.nameMeldung; st.className = `status ${r.ok ? 'ok' : 'fehler'}`; }
        const btn = $('#w-weiter'); if (btn) btn.disabled = !r.ok;
    }, 400);
}

// ---------------------------------------------------------------- Dialoge und Meldungen
function toast(text, art = '') {
    if (!text) return;
    const t = document.createElement('div');
    t.className = `toast ${art}`; t.textContent = text;
    $('#toasts').appendChild(t);
    setTimeout(() => t.remove(), 4500);
}
function blatt(html, breit) {
    $('#sheet-card').innerHTML = html;
    $('#sheet-card').style.width = breit ? 'min(860px, 94%)' : '';
    $('#sheet').classList.remove('hidden');
}
function blattZu() { $('#sheet').classList.add('hidden'); }
function frage(titel, text, knopf, gefahr) {
    return new Promise((ok) => {
        blatt(`<h3>${esc(titel)}</h3>${text ? `<p class="hint">${esc(text)}</p>` : ''}
            <div class="knoepfe"><button class="ghost" data-a="0">Abbrechen</button><button class="${gefahr ? 'danger' : 'primary'}" data-a="1">${esc(knopf)}</button></div>`);
        S.frage = (w) => { blattZu(); S.frage = null; ok(w); };
    });
}
async function ausfuehren(aktion, daten, neuZeichnen = true) {
    const r = await api(aktion, daten);
    toast(r.meldung || (r.ok ? 'Erledigt.' : 'Nicht möglich.'), r.ok ? 'ok' : 'fehler');
    if (r.ok && neuZeichnen) await zeichnen();
    return r;
}

function nachZeichnen() {
    const n = $('#w-name');
    if (n) n.addEventListener('input', namePruefen);
}

// ---------------------------------------------------------------- Ereignisse
document.addEventListener('click', async (e) => {
    const t = e.target.closest('button, [data-wegpunkt]');
    if (!t || t.disabled) return;
    const d = t.dataset;
    if (d.a !== undefined) { if (S.frage) S.frage(d.a === '1'); else blattZu(); return; }
    if (d.wegpunkt) { e.stopPropagation(); const [x, y] = d.wegpunkt.split('|'); nui('wegpunkt', { x, y }); toast('Wegpunkt gesetzt.', 'ok'); return; }
    if (d.tab) { S.tab = d.tab; S.wizard = null; return zeichnen(); }
    if (t.id === 'close') return nui('schliessen');
    if (t.id === 'dienst') { const r = await api('dienst'); toast(r.meldung, r.ok ? 'ok' : 'fehler'); return zeichnen(); }
    if (d.menue) return nui('menue', { menue: d.menue, firma: S.f.id });
    if (t.id === 'oeffnen') return ausfuehren('oeffnen', { offen: !S.f.offen });
    // Kasse
    if (t.id === 'k-los') {
        const ziel = Number($('#k-kunde').value), betrag = Number($('#k-betrag').value), zweck = $('#k-zweck').value.trim();
        if (!ziel || !(betrag >= 1)) return toast('Kunde und Betrag angeben.', 'fehler');
        if (!(await frage('Kassieren?', `${geld(betrag)} von Person ${ziel}${zweck ? ` für „${zweck}“` : ''}. Der Kunde muss zustimmen.`, 'Kassieren'))) return;
        return ausfuehren('kassieren', { ziel, betrag, zweck }, false);
    }
    // Personal
    if (t.id === 'p-einstellen') {
        const ziel = Number($('#p-ziel').value);
        if (!ziel) return;
        toast('Anfrage gesendet – die Person muss zustimmen.');
        return ausfuehren('personal.einstellen', { ziel });
    }
    if (d.entlassen) {
        if (!(await frage(`${d.name} entlassen?`, 'Die Person verliert sofort den Zugang zu Firma, Lager und Firmenkonto.', 'Entlassen', true))) return;
        return ausfuehren('personal.entlassen', { cid: d.entlassen });
    }
    // Rollen
    if (d.rolleNeu) return rolleFormular(null);
    if (d.rolleBearbeiten) return rolleFormular(liste(rollenDaten.rollen).find((r) => r.id === Number(d.rolleBearbeiten)));
    if (d.rolleLoeschen) {
        if (!(await frage(`Rolle „${d.name}“ löschen?`, 'Nur möglich, wenn niemand diese Rolle hat.', 'Löschen', true))) return;
        return ausfuehren('rollen.loeschen', { id: Number(d.rolleLoeschen) });
    }
    if (t.id === 'inhaber-lohn-speichern') {
        const r = await api('rollen.inhaberLohn', { betrag: Number($('#inhaber-lohn').value) || 0 });
        toast(r.meldung, r.ok ? 'ok' : 'fehler');
        if (r.ok) await zeichnen();
        return;
    }
    if (t.id === 'r-speichern') {
        const rechte = [...document.querySelectorAll('[data-recht]')].filter((c) => c.checked && !c.disabled).map((c) => c.dataset.recht);
        const alles = $('#r-alles') ? $('#r-alles').checked : false;
        const grad = $('#r-grad') ? $('#r-grad').value : undefined;
        const r = await api('rollen.speichern', { id: d.id ? Number(d.id) : null, name: $('#r-name').value, rang: Number($('#r-rang').value), lohn: Number($('#r-lohn').value), limit: Number($('#r-limit').value), rechte, alles,
            jobGrad: grad === undefined || grad === '' ? grad : Number(grad) });
        toast(r.meldung, r.ok ? 'ok' : 'fehler');
        if (r.ok) { blattZu(); await zeichnen(); }
        return;
    }
    // Profil (auch im Assistenten)
    if (d.farbe) { profilWahl.farbe = d.farbe; document.querySelectorAll('.farbe').forEach((x) => x.classList.toggle('an', x.dataset.farbe === d.farbe)); return; }
    if (d.icon) { profilWahl.icon = d.icon; document.querySelectorAll('.icon-wahl').forEach((x) => x.classList.toggle('an', x.dataset.icon === d.icon)); return; }
    if (t.id === 'pr-speichern') {
        const r = await ausfuehren('profil.speichern', { beschreibung: $('#pr-text').value, zeiten: $('#pr-zeiten').value, farbe: profilWahl.farbe, icon: profilWahl.icon }, false);
        if (r.ok) await laden(S.f.id);
        return;
    }
    // Firma
    if (t.id === 'f-kuendigen') {
        if (!(await frage('Kündigen?', `Du verlässt „${S.f.name}“.`, 'Kündigen', true))) return;
        const r = await api('kuendigen');
        toast(r.meldung, r.ok ? 'ok' : 'fehler');
        if (r.ok) await laden();
        return;
    }
    if (t.id === 'v-person') {
        const ziel = Number($('#v-ziel').value), preis = Number($('#v-preis').value);
        if (!ziel || !(preis >= 1)) return toast('Käufer und Preis angeben.', 'fehler');
        if (!(await frage('Firma verkaufen?', `„${S.f.name}“ für ${geld(preis)} an Person ${ziel}. Der Käufer muss zustimmen.`, 'Verkaufen', true))) return;
        const r = await api('verkauf.person', { ziel, preis });
        toast(r.meldung, r.ok ? 'ok' : 'fehler');
        if (r.ok) await laden();
        return;
    }
    if (t.id === 'v-stadt') {
        if (!(await frage(`„${S.f.name}“ aufgeben?`, 'Das lässt sich nicht rückgängig machen. Lager und Regal werden geräumt, das Personal wird entlassen.', 'Endgültig aufgeben', true))) return;
        const r = await api('verkauf.stadt');
        toast(r.meldung, r.ok ? 'ok' : 'fehler');
        if (r.ok) await laden();
        return;
    }
    // Gewerbeamt
    if (d.bc) { S.tab = 'uebersicht'; return laden(Number(d.bc), true); }
    if (t.id === 'g-start') {
        const r = await api('gruendung.daten', {}, null);
        if (!r.ok) return toast(r.meldung, 'fehler');
        S.wizard = { schritt: 0, daten: r.daten, sitz: null };
        profilWahl = { farbe: '#ff7a45', icon: 'gebaeude' };
        return zeichnen();
    }
    if (S.wizard) {
        const w = S.wizard;
        if (d.branche) { if (w.branche !== d.branche) { w.sitz = null; w.standort = null; w.immobilie = null; w.startkapital = undefined; } w.branche = d.branche; return zeichnen(); }
        if (d.standort) { w.sitz = 'standort'; w.standort = Number(d.standort); return zeichnen(); }
        if (d.immobilie) { w.sitz = 'immobilie'; w.immobilie = Number(d.immobilie); return zeichnen(); }
        if (d.keiner) { w.sitz = 'keiner'; return zeichnen(); }
        if (t.id === 'w-zurueck') { wizardMerken(); if (w.schritt === 0) S.wizard = null; else w.schritt -= 1; return zeichnen(); }
        if (t.id === 'w-weiter') { wizardMerken(); w.schritt += 1; return zeichnen(); }
        if (t.id === 'w-gruenden') {
            t.disabled = true;
            const r = await api('gruendung.gruenden', {
                branche: w.branche, name: w.name, sitz: w.sitz, standort: w.standort, immobilie: w.immobilie, startkapital: Number(w.startkapital) || 0,
                kredit: kreditRechnung() ? { betrag: Number(w.kreditBetrag), wochen: Number(w.kreditWochen) || w.daten.foerderung.kredit.laufzeit[1] } : null,
                zuschuss: w.zuschuss === true,
                profil: { beschreibung: w.beschreibung, zeiten: w.zeiten, farbe: profilWahl.farbe, icon: profilWahl.icon },
            }, null);
            if (!r.ok) { t.disabled = false; return toast(r.meldung, 'fehler'); }
            toast(r.daten.meldung, 'ok');
            S.wizard = null; S.tab = 'uebersicht';
            return laden(r.daten.id);
        }
    }
});

function wizardMerken() {
    const w = S.wizard;
    if ($('#w-name')) w.name = $('#w-name').value;
    if ($('#w-text')) w.beschreibung = $('#w-text').value;
    if ($('#w-zeiten')) w.zeiten = $('#w-zeiten').value;
    if ($('#w-kapital')) w.startkapital = Number($('#w-kapital').value) || 0;
    if ($('#w-kredit')) w.kreditBetrag = Number($('#w-kredit').value) || 0;
    if ($('#w-kredit-wochen')) w.kreditWochen = Number($('#w-kredit-wochen').value) || 0;
    if ($('#w-zuschuss')) w.zuschuss = $('#w-zuschuss').checked;
    if (w.schritt === 4 && w.startkapital === undefined) w.startkapital = 0;
}

document.addEventListener('change', async (e) => {
    const t = e.target;
    if (t.id === 'wechsler') { S.wizard = null; return laden(Number(t.value)); }
    // Gründungsassistent, Schritt Kapital: Rechnung und „Weiter“ neu (beim Verlassen des Felds, damit die Eingabe nicht springt)
    if (S.wizard && ['w-kapital', 'w-kredit', 'w-kredit-wochen', 'w-zuschuss'].includes(t.id)) { wizardMerken(); return zeichnen(); }
    if (t.dataset.rolle) {
        const r = await api('personal.rolle', { cid: t.dataset.rolle, rolle: Number(t.value) });
        toast(r.meldung, r.ok ? 'ok' : 'fehler');
        return zeichnen();
    }
});

document.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape' || $('#app').classList.contains('hidden')) return;
    if (!$('#sheet').classList.contains('hidden')) { if (S.frage) S.frage(false); else blattZu(); return; }
    nui('schliessen');
});

window.addEventListener('message', async (e) => {
    const m = e.data || {};
    if (m.aktion === 'oeffnen') {
        S.tab = m.gewerbeamt ? 'gewerbeamt' : 'uebersicht'; S.wizard = null; S.hinweis = null;
        blattZu();
        $('#app').classList.remove('hidden');
        $('#view').innerHTML = '<div class="lade">Lädt …</div>';
        await laden(m.firma);
    } else if (m.aktion === 'neuLaden') {
        if (!$('#app').classList.contains('hidden') && !S.wizard) await laden(S.f && S.f.id);
    } else if (m.aktion === 'schliessen') {
        $('#app').classList.add('hidden');
    }
});

function uhr() { const d = new Date(); $('#clock').textContent = `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`; }
uhr();
setInterval(uhr, 1000);
