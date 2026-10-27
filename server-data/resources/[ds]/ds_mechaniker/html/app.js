// Werkstatt-Tablet + Minispiele + Checkliste. Nur textContent, keine HTML-Strings aus Spieldaten.
const resource = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_mechaniker';
const $ = (id) => document.getElementById(id);
const money = (n) => '$ ' + Math.round(Number(n) || 0).toLocaleString('de-DE');

const TABS = {
    uebersicht: 'Übersicht',
    diagnose: 'Fahrzeugdiagnose',
    auftraege: 'Aufträge',
    teile: 'Teile bestellen',
    lager: 'Lagerbestand',
    rechnung: 'Rechnung stellen',
};

let open = false;
let tab = 'uebersicht';
let basis = {};
let katalog = null;
const cart = new Map();
let art = 'lieferung';
let ziel = null;
let rechnungFuer = null; // citizenid aus einem Auftrag vorauswählen

function post(name, data) {
    return fetch(`https://${resource}/${name}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(data || {}),
    }).then((r) => r.json()).catch(() => null);
}

function el(tag, cls, text) {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined && text !== null) e.textContent = text;
    return e;
}

function toast(text, kind) {
    const t = el('div', 'toast ' + (kind || ''), text);
    t.setAttribute('role', kind === 'bad' ? 'alert' : 'status');
    $('toasts').appendChild(t);
    // Fehler bleiben länger stehen und lassen sich wegklicken
    if (kind === 'bad') t.addEventListener('click', () => t.remove());
    setTimeout(() => t.remove(), kind === 'bad' ? 12000 : 4200);
}

// Bestätigung für Geld-Aktionen (Rechnung, Bestellung) im vorhandenen Sheet-Stil
function bestaetigen(titel, text, knopf) {
    return new Promise((resolve) => {
        $('cf-title').textContent = titel;
        $('cf-text').textContent = text;
        $('cf-ok').textContent = knopf;
        const box = $('confirm');
        const fertig = (ok) => {
            box.classList.add('hidden');
            $('cf-ok').onclick = $('cf-abbrechen').onclick = null;
            document.removeEventListener('keydown', taste, true);
            resolve(ok);
        };
        const taste = (e) => {
            if (e.key === 'Escape') { e.stopPropagation(); e.preventDefault(); fertig(false); }
        };
        $('cf-ok').onclick = () => fertig(true);
        $('cf-abbrechen').onclick = () => fertig(false);
        document.addEventListener('keydown', taste, true);
        box.classList.remove('hidden');
        $('cf-abbrechen').focus();
    });
}

// Zweiter Klick bestätigt (Abschließen, Erledigt, Dienst beenden); nach 3 s zurück
function zweiterKlick(btn, frage, aktion) {
    let scharf = false;
    let timer = null;
    const text = btn.textContent;
    btn.addEventListener('click', () => {
        if (!scharf) {
            scharf = true;
            btn.classList.add('armed');
            btn.textContent = frage;
            timer = setTimeout(() => { scharf = false; btn.classList.remove('armed'); btn.textContent = text; }, 3000);
            return;
        }
        clearTimeout(timer);
        scharf = false;
        btn.classList.remove('armed');
        btn.textContent = text;
        aktion();
    });
}

function row(title, sub, right) {
    const r = el('div', 'row');
    const left = el('div');
    left.append(typeof title === 'string' ? el('div', 't', title) : title);
    if (sub) left.append(el('div', 's', sub));
    r.append(left);
    if (right) r.append(right);
    return r;
}

/* ---------------- Rahmen ---------------- */

function renderBasis() {
    $('firm').textContent = basis.werkstatt || 'Werkstatt';
    $('me-name').textContent = basis.name || '–';
    $('me-rang').textContent = basis.rang || '';
    const d = $('me-dienst');
    d.textContent = basis.dienst ? 'Im Dienst · beenden' : 'Nicht im Dienst · Dienst melden';
    d.className = 'chip klickbar ' + (basis.dienst ? 'ok' : 'no');
    const ba = $('badge-auftraege');
    ba.textContent = basis.auftraege || 0;
    ba.classList.toggle('hidden', !basis.auftraege);
    const bt = $('badge-teile');
    bt.textContent = basis.bestellungen || 0;
    bt.classList.toggle('hidden', !basis.bestellungen);
}

function setTab(name) {
    if (!TABS[name]) name = 'uebersicht';
    tab = name;
    $('form').classList.add('hidden');
    document.querySelectorAll('.nav').forEach((b) => b.classList.toggle('active', b.dataset.tab === name));
    document.querySelectorAll('.view').forEach((v) => v.classList.toggle('active', v.dataset.view === name));
    $('tab-title').textContent = TABS[name];
    document.querySelectorAll('[data-for]').forEach((b) => b.classList.toggle('hidden', b.dataset.for !== name));
    ({ uebersicht: loadUebersicht, diagnose: loadDiagnose, auftraege: loadAuftraege, teile: loadTeile, lager: loadLager, rechnung: loadInvoice })[name]();
}

function tick() {
    const d = new Date();
    $('clock').textContent = d.toLocaleTimeString('de-DE', { hour: '2-digit', minute: '2-digit' });
}
setInterval(tick, 10000);
tick();

/* ---------------- Übersicht ---------------- */

// Zum Dienst melden / abmelden (überall)
let dienstScharf = null;
$('me-dienst').addEventListener('click', async () => {
    const chip = $('me-dienst');
    if (basis.dienst && !dienstScharf) {
        chip.textContent = 'Dienst wirklich beenden?';
        chip.classList.add('armed');
        dienstScharf = setTimeout(() => { dienstScharf = null; renderBasis(); }, 3000);
        return;
    }
    clearTimeout(dienstScharf);
    dienstScharf = null;
    const r = await post('dienst');
    if (!r) return;
    toast(r.msg || (r.ok ? 'Erledigt.' : 'Nicht möglich.'), r.ok ? 'good' : '');
    const b = await post('basis');
    if (b && b.name) { basis = b; renderBasis(); }
    if (typeof setTab === 'function') setTab(tab);
});

async function loadUebersicht() {
    const b = await post('basis');
    if (b && b.name) { basis = b; renderBasis(); }
    $('ov-konto').textContent = money(basis.konto);
    $('ov-auftraege').textContent = basis.auftraege || 0;
    $('ov-bestellungen').textContent = basis.bestellungen || 0;
    const k = basis.kollegen || [];
    $('ov-kollegen-anzahl').textContent = k.length;
    const todo = $('ov-todo');
    todo.replaceChildren();
    const sprung = (text, sub, ziel, knopf) => {
        let b = null;
        if (ziel) {
            b = el('button', 'ghost', knopf || 'Öffnen');
            b.addEventListener('click', () => setTab(ziel));
        }
        todo.append(row(text, sub, b));
    };
    if (!basis.dienst) sprung('Nicht im Dienst', 'An der Stempeluhr melden oder unten links auf „Dienst melden“.');
    if (basis.auftraege) sprung(`${basis.auftraege} offene Werkstatt-Aufträge`, 'Übernehmen, bearbeiten, Rechnung stellen.', 'auftraege');
    if (basis.bestellungen) sprung(`${basis.bestellungen} Bestellung unterwegs`, 'Status und Restzeit unter „Teile bestellen“.', 'teile');
    sprung('Fahrzeug prüfen', 'Diagnosegerät anschließen und Verschleiß ablesen.', 'diagnose');
    const list = $('ov-kollegen');
    list.replaceChildren();
    if (!k.length) list.append(el('div', 'empty', 'Niemand im Dienst.'));
    k.forEach((n) => list.append(row(n, 'Mechaniker')));
}

/* ---------------- Diagnose ---------------- */

function color(v) {
    if (v >= 60) return 'var(--good)';
    if (v >= 25) return 'var(--warn)';
    return 'var(--bad)';
}

function statusText(v) {
    if (v >= 90) return 'Sehr gut';
    if (v >= 60) return 'Gut';
    if (v >= 25) return 'Verschlissen – bald tauschen';
    if (v > 0) return 'Kritisch';
    return 'Defekt';
}

function bestellenFuer(item, anzahl) {
    cart.set(item, Math.max(cart.get(item) || 0, anzahl));
    setTab('teile');
    toast('In den Warenkorb gelegt.', 'good');
}

function partCard(p, i, elektro) {
    const card = el('div', 'part');
    const off = elektro && p.key === 'oel';
    const v = Math.round(p.wert);
    if (off) card.classList.add('off');
    else if (v < 25) card.classList.add('bad');
    else if (v < 60) card.classList.add('warn');

    const top = el('div', 'top');
    const gauge = el('div', 'gauge');
    gauge.style.setProperty('--c', off ? 'var(--muted)' : color(v));
    requestAnimationFrame(() => setTimeout(() => gauge.style.setProperty('--p', off ? 0 : v), 50));
    gauge.append(el('b', '', off ? '–' : p.aktion ? '!' : v + '%'));
    top.append(gauge);
    const info = el('div');
    info.append(el('div', 'name', p.label));
    info.append(el('div', 'state', off ? 'Elektrofahrzeug' : p.zustand || statusText(v)));
    top.append(info);
    card.append(top);

    const need = el('div', 'need');
    const btns = el('div', 'btns');
    const btn = el('button', 'fix', 'Arbeit beginnen');
    btn.dataset.wert = off ? 999 : v;
    btns.append(btn);
    if (off) {
        btn.disabled = true;
        btn.textContent = 'Nicht nötig';
    } else if (p.aktion) {
        need.append(document.createTextNode(p.aktion));
        btn.textContent = p.grund || p.knopf || 'Arbeit beginnen';
        btn.disabled = !!p.grund;
        btn.addEventListener('click', () => post('reparieren', { key: p.key }));
    } else if (p.menge) {
        need.append(document.createTextNode('Benötigt: '));
        need.append(el('b', '', `${p.menge}× ${p.itemLabel}`));
        need.append(el('span', p.vorhanden < p.menge ? 'miss' : 'ok', p.vorhanden < p.menge ? ` (nur ${p.vorhanden} dabei)` : ` (${p.vorhanden} dabei)`));
        if (p.lager !== undefined) need.append(document.createTextNode(` · Lager: ${p.lager}`));
        if (p.ziel < 100) need.append(document.createTextNode(` · unterwegs bis ${p.ziel} %`));
        btn.textContent = p.grund || 'Arbeit beginnen';
        btn.disabled = !!p.grund;
        btn.addEventListener('click', () => post('reparieren', { key: p.key }));
        if (p.vorhanden < p.menge) {
            const fehlt = p.menge - p.vorhanden;
            if ((p.lager || 0) >= fehlt) {
                need.append(el('div', 'ok', '→ Teile liegen im Lager – am Lagerregal entnehmen.'));
            } else if (basis.darfBestellen) {
                const o = el('button', 'order', 'Bestellen');
                o.addEventListener('click', () => bestellenFuer(p.item, fehlt - (p.lager || 0)));
                btns.append(o);
            }
        }
    } else {
        btn.textContent = p.grund || 'In Ordnung';
        btn.disabled = true;
    }
    card.append(need, btns);
    return card;
}

let letzteDiagnose = null;
async function loadDiagnose() {
    const d = await post('diagnose');
    letzteDiagnose = d && !d.keins && !d.fehler ? d : null;
    const empty = $('dg-empty');
    const veh = $('dg-veh');
    if (!d || d.keins || d.fehler) {
        empty.classList.remove('hidden');
        veh.classList.add('hidden');
        $('dg-fehler').textContent = (d && d.fehler) || '';
        return;
    }
    empty.classList.add('hidden');
    veh.classList.remove('hidden');
    $('veh-name').textContent = d.fahrzeug.name;
    $('veh-plate').textContent = d.fahrzeug.kennzeichen;
    $('veh-km').textContent = Math.round(d.daten.km).toLocaleString('de-DE') + ' km';
    const fuel = $('chip-fuel');
    const k = d.fahrzeug.kraftstoff;
    fuel.classList.toggle('hidden', !k);
    if (k) {
        fuel.textContent = `${k.sorte} · ${k.tank} ${k.einheit} · ${k.stand} %`;
        fuel.className = 'chip fuel' + (k.warnung ? ' warn' : '');
        fuel.title = k.warnung || '';
    }
    const ort = $('chip-ort');
    ort.textContent = d.daten.werkstatt ? 'In der Werkstatt' : 'Unterwegs (mobile Reparatur)';
    ort.className = 'chip ' + (d.daten.werkstatt ? 'ok' : '');
    const tools = $('chip-tools');
    tools.textContent = d.daten.werkzeug ? 'Werkzeugkasten dabei' : 'Werkzeugkasten fehlt';
    tools.className = 'chip ' + (d.daten.werkzeug ? 'ok' : 'no');
    const hu = $('btn-hu');
    hu.disabled = !basis.darfHU || !d.daten.werkstatt;
    hu.title = !basis.darfHU ? 'Erst ab Rang 2' : (!d.daten.werkstatt ? 'Nur in der Werkstatt' : '');
    $('dg-hu-hint').textContent = hu.disabled ? `HU durchführen: ${hu.title}.` : '';
    const parts = $('parts');
    parts.replaceChildren();
    d.daten.teile.forEach((p, i) => parts.append(partCard(p, i, d.fahrzeug.elektro)));
    const aktiv = [...parts.querySelectorAll('.fix:not(:disabled)')];
    aktiv.sort((a, b) => Number(a.dataset.wert) - Number(b.dataset.wert));
    aktiv.slice(1).forEach((b) => b.classList.add('second'));
    const prot = $('protokoll');
    const pf = d.daten.probefahrt;
    prot.classList.toggle('hidden', !pf);
    prot.replaceChildren();
    if (pf) {
        const kopf = el('div', 'kopf');
        kopf.append(el('div', 'label', `Probefahrt-Protokoll · ${pf.zeit} · ${pf.mechaniker}`));
        const werte = el('div', 'werte');
        [[`${String(pf.km).replace('.', ',')} km`, 'Strecke'], [`${pf.vmax} km/h`, 'Höchstgeschw.'], [`${String(pf.bremsweg).replace('.', ',')} m`, 'Bremsweg (50 km/h)']]
            .forEach(([v, l]) => { const s = el('span', '', l + ' '); s.append(el('b', '', v)); werte.append(s); });
        kopf.append(werte);
        prot.append(kopf);
        (pf.befunde || []).forEach((b) => prot.append(el('div', 'befund ' + b.stufe, b.text)));
    }
}

$('btn-verbinden').addEventListener('click', async () => {
    $('btn-verbinden').disabled = true;
    const r = await post('verbinden');
    $('btn-verbinden').disabled = false;
    if (r && r.ok) loadDiagnose();
    else $('dg-fehler').textContent = (r && r.fehler) || 'Nicht möglich.';
});
$('btn-trennen').addEventListener('click', async () => { await post('trennen'); loadDiagnose(); });
$('btn-hu').addEventListener('click', () => post('hu'));

/* Auftrag aus der Diagnose: auffällige Bauteile (unter 60 % oder mit Hinweis) vorankreuzen, Befunde als Notiz */
const AUFFAELLIG = 60;
$('btn-dg-auftrag').addEventListener('click', async () => {
    const d = letzteDiagnose;
    if (!d) return;
    const arbeiten = [];
    const befunde = [];
    d.daten.teile.forEach((p) => {
        if (d.fahrzeug.elektro && p.key === 'oel') return;
        const v = Math.round(p.wert);
        if (!p.aktion && v >= AUFFAELLIG) return;
        arbeiten.push(p.key);
        befunde.push(p.aktion ? `${p.label}: ${p.zustand || p.aktion}` : `${p.label} ${v} % (${p.zustand || statusText(v)})`);
    });
    const pf = d.daten.probefahrt;
    (pf && pf.befunde || []).filter((b) => b.stufe !== 'gut').forEach((b) => befunde.push(`Probefahrt: ${b.text}`));
    const notiz = befunde.length ? `Diagnose ${Math.round(d.daten.km).toLocaleString('de-DE')} km: ${befunde.join('; ')}` : '';
    setTab('auftraege');
    await openForm({ arbeiten, notiz: notiz.slice(0, 500) });
    if (!arbeiten.length) toast('Diagnose ohne Befund – Arbeiten bitte selbst ankreuzen.', 'good');
});
$('btn-probefahrt').addEventListener('click', () => post('probefahrt'));

/* ---------------- Aufträge ---------------- */

async function loadWerkstattAuftraege() {
    const r = await post('werkstattAuftraege');
    const list = $('wa-list');
    list.replaceChildren();
    const a = (r && r.liste) || [];
    if (!a.length) list.append(el('div', 'empty', 'Keine offenen Werkstatt-Aufträge. Kunde in der Halle oder am Telefon? „+ Auftrag anlegen“.'));
    a.forEach((x) => {
        const acts = el('div', 'acts');
        acts.append(el('span', 'status ' + x.status, x.statusText));
        const knopf = (text, aktion, cls, frage) => {
            const b = el('button', cls || 'ghost', text);
            const ausfuehren = async () => {
                const res = await post('auftragStatus', { id: x.id, aktion });
                toast((res && res.message) || 'Status konnte nicht geändert werden. Bitte erneut versuchen.', res && res.ok ? 'good' : 'bad');
                loadWerkstattAuftraege();
            };
            if (frage) zweiterKlick(b, frage, ausfuehren); else b.addEventListener('click', ausfuehren);
            acts.append(b);
        };
        if (x.status === 'offen') knopf('Übernehmen', 'uebernehmen');
        if (x.status === 'offen' || x.status === 'arbeit') knopf('Fertig melden', 'fertig');
        if (x.status === 'fertig') {
            const rb = el('button', 'ghost', 'Rechnung stellen');
            rb.addEventListener('click', () => { rechnungFuer = x.cid || null; setTab('rechnung'); });
            acts.append(rb);
            knopf('Abschließen', 'abschliessen', 'ghost', 'Wirklich abschließen?');
        }
        const titel = el('div', 't');
        titel.append(el('span', 'mono id', `#${x.id}`), document.createTextNode(` ${x.kunde}`));
        if (x.kennzeichen) titel.append(document.createTextNode(' '), el('span', 'plate', x.kennzeichen));
        const r2 = row(titel,
            [x.werkstatt, x.termin ? `Termin: ${x.termin}` : null, x.telefon ? `Tel. ${x.telefon}` : null,
                x.mechaniker ? `Mechaniker: ${x.mechaniker}` : `angelegt von ${x.ersteller}`, x.tage > 0 ? `seit ${x.tage} ${x.tage === 1 ? 'Tag' : 'Tagen'}` : null].filter(Boolean).join(' · '), acts);
        const left = r2.firstChild;
        if (x.arbeiten.length) {
            const tags = el('div', 'tags');
            x.arbeiten.forEach((t) => tags.append(el('span', 'tag', t)));
            left.append(tags);
        }
        if (x.notiz) left.append(el('div', 's', `„${x.notiz}“`));
        list.append(r2);
    });
}

/* Formular „Auftrag anlegen“ */
let formArbeiten = new Set();
async function openForm(vorgabe) {
    if (!(vorgabe && vorgabe.arbeiten)) vorgabe = null; // Klick-Event vom Knopf ist keine Vorgabe
    const d = (await post('auftragDaten')) || {};
    formArbeiten = new Set(vorgabe ? vorgabe.arbeiten : []);
    const sp = $('f-spieler');
    sp.replaceChildren();
    (d.leute || []).forEach((p) => {
        const o = el('option', '', p.selbst ? `${p.name} (ich selbst)` : p.halter ? `${p.name} (Halter, in der Nähe)` : `${p.name} (in der Nähe)`);
        o.value = p.id;
        o.dataset.telefon = p.telefon || '';
        sp.append(o);
    });
    const halter = (d.leute || []).find((p) => p.halter);
    const frei = el('option', '', 'Anderer Kunde (Name eintragen, z. B. Anruf)');
    frei.value = '';
    sp.append(frei);
    const ws = $('f-werkstatt');
    ws.replaceChildren();
    (d.werkstaetten || []).forEach((w) => {
        const o = el('option', '', w.label);
        o.value = w.id;
        ws.append(o);
    });
    if (d.hier) ws.value = d.hier;
    const ch = $('f-arbeiten');
    ch.replaceChildren();
    (d.teile || []).forEach((t) => {
        const b = el('button', 'check' + (formArbeiten.has(t.key) ? ' on' : ''), t.label);
        b.setAttribute('aria-pressed', String(formArbeiten.has(t.key)));
        b.addEventListener('click', () => {
            if (formArbeiten.has(t.key)) formArbeiten.delete(t.key); else formArbeiten.add(t.key);
            b.classList.toggle('on', formArbeiten.has(t.key));
            b.setAttribute('aria-pressed', String(formArbeiten.has(t.key)));
        });
        ch.append(b);
    });
    $('f-name').value = '';
    $('f-telefon').value = '';
    $('f-kennzeichen').value = d.kennzeichen || '';
    $('f-termin').value = '';
    $('f-notiz').value = vorgabe ? vorgabe.notiz : '';
    if (halter) sp.value = String(halter.id);
    spielerGewaehlt();
    $('form').classList.remove('hidden');
}

function spielerGewaehlt() {
    const sp = $('f-spieler');
    const frei = !sp.value;
    $('f-name-wrap').classList.toggle('hidden', !frei);
    const opt = sp.selectedOptions[0];
    if (!frei && opt) $('f-telefon').value = opt.dataset.telefon || '';
}

$('btn-neu').addEventListener('click', openForm);
$('f-spieler').addEventListener('change', spielerGewaehlt);
$('f-abbrechen').addEventListener('click', () => $('form').classList.add('hidden'));
$('f-anlegen').addEventListener('click', async () => {
    $('f-anlegen').disabled = true;
    const res = await post('auftragAnlegen', {
        spieler: $('f-spieler').value ? Number($('f-spieler').value) : null,
        kunde: $('f-name').value.trim(),
        telefon: $('f-telefon').value.trim(),
        kennzeichen: $('f-kennzeichen').value.trim(),
        werkstatt: $('f-werkstatt').value,
        termin: $('f-termin').value.trim(),
        arbeiten: [...formArbeiten],
        notiz: $('f-notiz').value.trim(),
    });
    $('f-anlegen').disabled = false;
    if (res && res.ok) {
        toast(res.message, 'good');
        $('form').classList.add('hidden');
        loadWerkstattAuftraege();
    } else toast((res && res.message) || 'Auftrag konnte nicht angelegt werden. Eingaben prüfen und erneut versuchen.', 'bad');
});

async function loadAuftraege() {
    loadWerkstattAuftraege();
    const r = await post('auftraege');
    const list = $('au-list');
    list.replaceChildren();
    const a = (r && r.liste) || [];
    if (!a.length) list.append(el('div', 'empty', 'Keine offenen Rufe. Kunden rufen mit /pannenhilfe oder über das Radialmenü (Y).'));
    a.forEach((x) => {
        const acts = el('div', 'acts');
        const take = el('button', 'ghost', x.mechaniker ? 'Route setzen' : 'Annehmen');
        take.addEventListener('click', async () => {
            const res = await post('annehmen', { id: x.id });
            toast((res && res.message) || 'Ruf konnte nicht angenommen werden.', res && res.ok ? 'good' : 'bad');
            loadAuftraege();
        });
        const done = el('button', 'ghost', 'Erledigt');
        zweiterKlick(done, 'Wirklich erledigt?', async () => {
            const res = await post('erledigt', { id: x.id });
            const ok = res && res.ok !== false;
            toast((res && res.message) || (ok ? 'Ruf als erledigt markiert.' : 'Ruf konnte nicht abgeschlossen werden.'), ok ? 'good' : 'bad');
            loadAuftraege();
        });
        acts.append(take, done);
        const sub = [x.strasse || 'Unbekannt', x.text, `vor ${x.minuten} Min.`, x.telefon ? `Tel. ${x.telefon}` : null, x.mechaniker ? `übernommen: ${x.mechaniker}` : null]
            .filter(Boolean).join(' · ');
        list.append(row(`#${x.id} ${x.art === 'abschleppen' ? 'Abschleppen' : 'Pannenhilfe'} – ${x.name}`, sub, acts));
    });
}

/* ---------------- Teile bestellen ---------------- */

function artikel(item) {
    return ((katalog && katalog.artikel) || []).find((a) => a.item === item);
}

function renderKatalog() {
    const box = $('kat');
    box.replaceChildren();
    (katalog.artikel || []).forEach((a, i) => {
        const c = el('div', 'item' + (cart.get(a.item) ? ' in' : ''));
        c.append(el('div', 'n', a.label), el('div', 'd', a.beschreibung || ''), el('div', 'p', money(a.preis)));
        const st = el('div', 'stepper');
        const minus = el('button', '', '−');
        const inp = el('input');
        inp.value = cart.get(a.item) || 0;
        inp.inputMode = 'numeric';
        const plus = el('button', '', '+');
        const set = (n) => {
            n = Math.max(0, Math.min(katalog.maxMenge || 50, n | 0));
            if (n) cart.set(a.item, n); else cart.delete(a.item);
            inp.value = n;
            c.classList.toggle('in', n > 0);
            renderCart();
        };
        minus.addEventListener('click', () => set((cart.get(a.item) || 0) - 1));
        plus.addEventListener('click', () => set((cart.get(a.item) || 0) + 1));
        inp.addEventListener('change', () => set(parseInt(inp.value, 10) || 0));
        st.append(minus, inp, plus);
        c.append(st);
        box.append(c);
    });
}

function renderCart() {
    const lines = $('cart');
    lines.replaceChildren();
    let teile = 0;
    cart.forEach((n, item) => {
        const a = artikel(item);
        if (!a) return;
        teile += a.preis * n;
        const l = el('div', 'line');
        l.append(el('span', '', `${n}× ${a.label}`), el('b', '', money(a.preis * n)));
        lines.append(l);
    });
    if (!lines.children.length) lines.append(el('div', 'empty', 'Noch nichts ausgewählt.'));
    const gebuehr = art === 'lieferung' && cart.size ? (katalog.gebuehr || 0) : 0;
    $('sum-teile').textContent = money(teile);
    $('sum-gebuehr').textContent = money(gebuehr);
    $('sum-total').textContent = money(teile + gebuehr);
    $('sum-konto').textContent = money(katalog.konto);
    $('art-lieferung').textContent = `${money(katalog.gebuehr)} · ins Werkstatt-Lager · ca. ${katalog.lieferMin} Min.`;
    $('ziel-wrap').classList.toggle('hidden', art !== 'lieferung');
    const zs = $('in-ziel');
    if (!zs.children.length) {
        (katalog.werkstaetten || []).forEach((w) => {
            const o = el('option', '', w.label);
            o.value = w.id;
            zs.append(o);
        });
    }
    if (!ziel) ziel = katalog.hier || ((katalog.werkstaetten || [])[0] || {}).id || null;
    zs.value = ziel || '';
    $('art-abholung').textContent = `kostenlos · am Großhandel (Hafen) · bereit in ca. ${katalog.abholMin} Min.`;
    document.querySelectorAll('.art-opt').forEach((b) => b.classList.toggle('active', b.dataset.art === art));
    const btn = $('btn-bestellen');
    const hint = $('cart-hint');
    const zuViele = cart.size > (katalog.maxPositionen || 10);
    btn.disabled = !katalog.darf || cart.size === 0 || zuViele || teile + gebuehr > katalog.konto;
    btn.textContent = cart.size ? `Teile bestellen · ${money(teile + gebuehr)}` : 'Teile bestellen';
    hint.classList.toggle('warn', btn.disabled && cart.size > 0);
    if (!katalog.darf) hint.textContent = 'Bestellen dürfen Gesellen und höher im Dienst.';
    else if (cart.size === 0) hint.textContent = 'Wähle mindestens ein Teil aus dem Katalog.';
    else if (zuViele) hint.textContent = `Höchstens ${katalog.maxPositionen} Positionen.`;
    else if (teile + gebuehr > katalog.konto) hint.textContent = 'Das Firmenkonto reicht nicht.';
    else hint.textContent = art === 'lieferung'
        ? 'Die Ware wird ins Lager der gewählten Werkstatt geliefert. Alle Mechaniker im Dienst werden benachrichtigt.'
        : 'Abholung beim Großhändler am Hafen – dort „Bestellung abholen“. Große Bestellungen ggf. in mehreren Fahrten.';
}

function renderBestellungen() {
    const list = $('best-list');
    list.replaceChildren();
    const b = katalog.bestellungen || [];
    if (!b.length) list.append(el('div', 'empty', 'Noch keine Bestellungen.'));
    b.forEach((x) => {
        let st = x.statusText;
        if (x.restSek) st += ` · noch ${Math.max(1, Math.ceil(x.restSek / 60))} Min.`;
        const wohin = x.art === 'lieferung' ? `Lieferung → ${x.ziel || 'Werkstatt'}` : 'Abholung';
        list.append(row(`#${x.id} · ${wohin} · ${money(x.summe)}`, `${x.text} · ${x.name}`, el('span', 'status ' + x.status, st)));
    });
}

async function loadTeile() {
    const k = await post('katalog');
    if (!k || !k.artikel) return;
    katalog = k;
    cart.forEach((_, item) => { if (!artikel(item)) cart.delete(item); });
    renderKatalog();
    renderCart();
    renderBestellungen();
}

document.querySelectorAll('.art-opt').forEach((b) => b.addEventListener('click', () => { art = b.dataset.art; renderCart(); }));
$('in-ziel').addEventListener('change', (e) => { ziel = e.target.value; });
$('btn-bestellen').addEventListener('click', async () => {
    const posten = [];
    cart.forEach((anzahl, item) => posten.push({ item, anzahl }));
    const summe = $('sum-total').textContent;
    const wohin = art === 'lieferung' ? `Lieferung nach ${$('in-ziel').selectedOptions[0]?.textContent || 'Werkstatt'}` : 'Abholung am Großhandel';
    if (!(await bestaetigen('Bestellung aufgeben?', `${posten.length} Position(en) für ${summe} vom Firmenkonto · ${wohin}.`, 'Bestellen'))) return;
    $('btn-bestellen').disabled = true;
    const r = await post('bestellen', { posten, art, ziel });
    if (r && r.ok) {
        toast(r.message, 'good');
        cart.clear();
    } else toast((r && r.message) || 'Bestellung fehlgeschlagen.', 'bad');
    loadTeile();
});

/* ---------------- Lager ---------------- */

async function loadLager() {
    const r = await post('lager');
    const box = $('lg-list');
    box.replaceChildren();
    const lager = (r && r.liste) || [];
    lager.forEach((w) => {
        const head = el('div', 'lager-head', w.label);
        if (w.hier) head.append(el('span', 'chip ok', 'Du bist hier'));
        const grid = el('div', 'stock');
        if (!w.liste.length) grid.append(el('div', 'empty', 'Leer – unter „Teile bestellen“ nachbestellen.'));
        w.liste.forEach((x) => {
            const r2 = row(x.label, x.teil ? 'Ersatzteil' : 'Sonstiges', el('b', '', x.anzahl));
            if (x.teil && x.anzahl < 3) {
                r2.classList.add('low');
                r2.firstChild.append(el('span', 'chip fuel warn', 'Knapp'));
            }
            grid.append(r2);
        });
        box.append(head, grid);
    });
}

/* ---------------- Rechnung ---------------- */

async function loadInvoice() {
    const data = (await post('rechnungDaten')) || { arbeiten: [], leute: [] };
    const lines = $('lines');
    lines.replaceChildren();
    let sum = 0;
    (data.arbeiten || []).forEach((a) => {
        sum += a.betrag;
        const l = el('div', 'line');
        l.append(el('span', '', a.text), el('b', '', money(a.betrag)));
        lines.append(l);
    });
    if (!lines.children.length) lines.append(el('div', 'empty', 'Noch keine Arbeiten erfasst.'));
    $('sum').textContent = money(sum);
    $('in-amount').value = sum > 0 ? sum.toLocaleString('de-DE') : '';
    $('in-reason').value = (data.arbeiten || []).map((a) => a.text.split(' (')[0]).join(', ').slice(0, 250);
    const sel = $('in-target');
    sel.replaceChildren();
    (data.leute || []).forEach((p) => {
        const o = el('option', '', p.name);
        o.value = p.id;
        if (rechnungFuer && p.cid === rechnungFuer) o.selected = true;
        sel.append(o);
    });
    rechnungFuer = null;
    // Niemand vorauswählen, außer der Kunde kommt aus einem Auftrag
    const leer = el('option', '', sel.children.length ? 'Kunde wählen …' : 'Niemand in der Nähe – unten suchen');
    leer.value = '';
    sel.prepend(leer);
    if (!sel.querySelector('option[selected]')) sel.value = '';
    $('btn-bill').disabled = !sel.value;
}

let sucheTimer = null;
$('in-suche').addEventListener('input', (e) => {
    clearTimeout(sucheTimer);
    const text = e.target.value.trim();
    const box = $('suche-list');
    if (text.length < 2) { box.replaceChildren(); return; }
    sucheTimer = setTimeout(async () => {
        const r = (await post('spielerSuche', { text })) || {};
        box.replaceChildren();
        const l = r.liste || [];
        if (!l.length) box.append(el('div', 'empty', 'Niemand gefunden.'));
        l.forEach((x) => {
            const b = el('button', 'ghost', 'Auswählen');
            b.addEventListener('click', () => {
                const sel = $('in-target');
                let o = [...sel.options].find((op) => op.value === 'cid:' + x.cid);
                if (!o) {
                    o = el('option', '', `${x.name} (Suche)`);
                    o.value = 'cid:' + x.cid;
                    sel.append(o);
                }
                [...sel.options].forEach((op) => { if (!op.value) op.remove(); });
                sel.value = o.value;
                $('btn-bill').disabled = false;
                box.replaceChildren();
                $('in-suche').value = '';
            });
            box.append(row(x.name, x.online ? 'in der Stadt' : 'nicht in der Stadt – sieht die Rechnung beim nächsten Login', b));
        });
    }, 300);
});

$('in-target').addEventListener('change', (e) => { $('btn-bill').disabled = !e.target.value; });
$('in-amount').addEventListener('input', (e) => {
    const digits = e.target.value.replace(/\D/g, '').slice(0, 6);
    e.target.value = digits ? Number(digits).toLocaleString('de-DE') : '';
});
$('btn-bill').addEventListener('click', async () => {
    const amount = parseInt($('in-amount').value.replace(/\D/g, ''), 10) || 0;
    if (amount < 1) return toast('Bitte einen Betrag eingeben.', 'bad');
    const t = $('in-target').value;
    if (!t) return toast('Bitte zuerst einen Kunden wählen.', 'bad');
    const kunde = $('in-target').selectedOptions[0].textContent.replace(/ \((in der Nähe|Suche)\)$/, '');
    if (!(await bestaetigen('Rechnung senden?', `${money(amount)} an ${kunde}${$('in-reason').value.trim() ? ' für „' + $('in-reason').value.trim() + '“' : ''}.`, 'Rechnung senden'))) return;
    $('btn-bill').disabled = true;
    const res = await post('rechnung', { target: /^\d+$/.test(t) ? Number(t) : t, amount, reason: $('in-reason').value.trim() });
    if (res && res.ok) {
        toast(res.message, 'good');
        loadInvoice();
    } else {
        toast((res && res.message) || 'Rechnung konnte nicht gesendet werden. Bitte erneut versuchen.', 'bad');
        $('btn-bill').disabled = false;
    }
});

/* ---------------- Tablet öffnen/schließen ---------------- */

function closeTablet(notify) {
    if (!open) return;
    open = false;
    $('app').classList.add('hidden');
    if (notify) post('close');
}

document.querySelectorAll('.nav').forEach((b) => b.addEventListener('click', () => setTab(b.dataset.tab)));
document.querySelectorAll('[data-goto]').forEach((b) => b.addEventListener('click', () => setTab(b.dataset.goto)));
$('btn-close').addEventListener('click', () => closeTablet(true));

/* ---------------- Minispiel: Muttern über Kreuz ---------------- */

let mini = null; // { typ, ... }

function miniEnde(result) {
    if (!mini) return;
    if (mini.raf) cancelAnimationFrame(mini.raf);
    mini = null;
    $('mini').classList.add('hidden');
    post('mini', result);
}

function miniStatus(text, kind) {
    const s = $('mini-status');
    s.textContent = text || '';
    s.className = kind || '';
}

function shake() {
    const c = document.querySelector('.mini-card');
    c.classList.remove('shake');
    void c.offsetWidth;
    c.classList.add('shake');
}

function startKreuz(d) {
    const n = d.muttern || 5;
    mini = { typ: 'kreuz', n, folge: [], richtung: 0 };
    $('mini-hint').textContent = 'Zieh die Radmuttern über Kreuz an: nach jeder Mutter die gegenüberliegende – nie die direkt daneben. Klicken oder Zifferntasten.';
    const wheel = $('wheel');
    wheel.querySelectorAll('.nut').forEach((x) => x.remove());
    for (let i = 0; i < n; i++) {
        const a = (-90 + (360 / n) * i) * Math.PI / 180;
        const nut = el('button', 'nut', String(i + 1));
        nut.style.left = 140 + Math.cos(a) * 82 + 'px';
        nut.style.top = 140 + Math.sin(a) * 82 + 'px';
        nut.addEventListener('click', () => kreuzKlick(i));
        wheel.append(nut);
    }
    miniStatus(`0 / ${n} fest`);
}

function kreuzKlick(i) {
    if (!mini || mini.typ !== 'kreuz' || mini.fertig) return;
    const { n, folge } = mini;
    const nuts = $('wheel').querySelectorAll('.nut');
    if (folge.includes(i)) return;
    if (folge.length) {
        const prev = folge[folge.length - 1];
        const diff = (i - prev + n) % n;
        const erlaubt = n === 4 ? [2] : n === 6 ? [3, 2, 4] : [2, n - 2];
        const ok = erlaubt.includes(diff) && (!mini.richtung || mini.richtung === diff || n !== 5);
        if (!ok) {
            mini.fertig = true;
            nuts[i].classList.add('falsch');
            shake();
            miniStatus('Falsche Reihenfolge – das Rad sitzt schief!', 'bad');
            setTimeout(() => miniEnde({ ok: false }), 1100);
            return;
        }
        if (!mini.richtung) mini.richtung = diff;
    }
    folge.push(i);
    nuts[i].classList.add('fest');
    miniStatus(`${folge.length} / ${n} fest`, folge.length === n ? 'good' : '');
    if (folge.length === n) {
        mini.fertig = true;
        setTimeout(() => miniEnde({ ok: true }), 700);
    }
}

/* ---------------- Minispiel: Einfüllen bis zur Markierung ---------------- */

function startFuellen(d) {
    const max = Number(d.max) || 5;
    let band;
    let level = 0.04;
    if (d.start && typeof d.start === 'object') {
        band = { min: d.start.min, max: d.start.max };
        level = d.start.stand;
    } else {
        const min = 0.6 + Math.random() * 0.1;
        band = { min, max: min + 0.1 + Math.random() * 0.05 };
    }
    mini = { typ: 'fuellen', max, band, level, flow: 0, holding: false, holdTime: 0, last: performance.now() };
    $('mini-hint').textContent = 'Halten zum Einfüllen. Es läuft nach dem Loslassen noch etwas nach – rechtzeitig aufhören! Dann den Messstab prüfen.';
    $('tube').classList.toggle('kuehl', /kühl/i.test(d.label || ''));
    $('einheit').textContent = d.einheit || 'L';
    $('soll').textContent = `${d.label}: Sollmenge ${(band.min * max).toFixed(1).replace('.', ',')} – ${(band.max * max).toFixed(1).replace('.', ',')} ${d.einheit || 'L'}`;
    const b = $('band');
    b.style.bottom = band.min * 100 + '%';
    b.style.height = (band.max - band.min) * 100 + '%';
    miniStatus('');
    mini.raf = requestAnimationFrame(fuellenLoop);
}

function fuellenLoop(t) {
    if (!mini || mini.typ !== 'fuellen') return;
    const dt = Math.min(0.05, (t - mini.last) / 1000);
    mini.last = t;
    if (mini.holding) {
        mini.holdTime += dt;
        mini.flow = Math.min(0.2, 0.035 + mini.holdTime * 0.13);
    } else {
        mini.flow *= Math.pow(0.02, dt); // Nachlauf klingt ab
        if (mini.flow < 0.002) mini.flow = 0;
    }
    mini.level += mini.flow * dt;
    $('level').style.height = Math.min(100, mini.level * 100) + '%';
    $('liter').textContent = (mini.level * mini.max).toFixed(1).replace('.', ',');
    if (mini.level >= 1) {
        shake();
        miniStatus('Übergelaufen!', 'bad');
        const b = mini.band;
        mini.holding = false;
        setTimeout(() => miniEnde({ ok: false, ablassen: { stand: b.min - 0.12, min: b.min, max: b.max } }), 900);
        mini.typ = 'ende';
        return;
    }
    mini.raf = requestAnimationFrame(fuellenLoop);
}

function giessen(an) {
    if (!mini || mini.typ !== 'fuellen') return;
    mini.holding = an;
    if (an) mini.holdTime = 0;
    $('btn-pour').classList.toggle('on', an);
}

function messstab() {
    if (!mini || mini.typ !== 'fuellen') return;
    if (mini.holding || mini.flow > 0.004) return miniStatus('Warte, bis nichts mehr nachläuft.', 'bad');
    const { level, band } = mini;
    if (level < band.min) return miniStatus('Messstab: unter MIN – noch nachfüllen.', 'bad');
    if (level > band.max) {
        shake();
        miniStatus('Messstab: über MAX – zu viel!', 'bad');
        mini.typ = 'ende';
        setTimeout(() => miniEnde({ ok: false, ablassen: { stand: band.min - 0.12, min: band.min, max: band.max } }), 900);
        return;
    }
    miniStatus('Messstab: zwischen MIN und MAX – perfekt.', 'good');
    mini.typ = 'ende';
    setTimeout(() => miniEnde({ ok: true }), 800);
}

const pour = $('btn-pour');
pour.addEventListener('mousedown', () => giessen(true));
document.addEventListener('mouseup', () => giessen(false));
$('btn-check').addEventListener('click', messstab);

/* ---------------- Minispiel: Ring (statt Skillcheck) ----------------
   Der Zeiger dreht, bis man drückt. Treffer im grünen Bereich = nächste Runde,
   daneben = Fehler, `zeit` Sekunden ohne Eingabe = Fehler. */

const RING = { easy: { breite: 60, tempo: 140 }, medium: { breite: 44, tempo: 190 }, hard: { breite: 30, tempo: 240 } };

function ringBogen(von, breite) {
    const p = (w) => { const r = (w - 90) * Math.PI / 180; return `${100 + Math.cos(r) * 80} ${100 + Math.sin(r) * 80}`; };
    return `M ${p(von)} A 80 80 0 ${breite > 180 ? 1 : 0} 1 ${p(von + breite)}`;
}

function ringRunde() {
    const r = mini.runden[mini.runde];
    const art = RING[r] || RING.medium;
    mini.breite = art.breite;
    mini.tempo = art.tempo * (mini.runde % 2 ? -1 : 1); // jede zweite Runde andersherum
    // Ziel nicht direkt vor dem Zeiger
    mini.ziel = (mini.winkel + 90 + Math.random() * 180) % 360;
    $('ring-ziel').setAttribute('d', ringBogen(mini.ziel, mini.breite));
    $('ring-ziel').classList.remove('treffer');
    mini.seit = performance.now();
    miniStatus(`${mini.runde} / ${mini.runden.length} gesetzt`);
}

function startRing(d) {
    mini = { typ: 'ring', runden: Array.isArray(d.runden) && d.runden.length ? d.runden : ['medium'], runde: 0, winkel: 0, zeit: (d.zeit || 60) * 1000, last: performance.now() };
    $('mini-hint').textContent = 'Drück [Leertaste] oder [E], wenn der Zeiger im grünen Bereich ist. Keine Eile – der Zeiger dreht weiter. Daneben drücken zählt als Fehler.';
    ringRunde();
    mini.raf = requestAnimationFrame(ringLoop);
}

function ringLoop(t) {
    if (!mini || mini.typ !== 'ring') return;
    const dt = Math.min(0.05, (t - mini.last) / 1000);
    mini.last = t;
    if (!mini.pause) mini.winkel = (mini.winkel + mini.tempo * dt + 360) % 360;
    $('ring-zeiger').setAttribute('transform', `rotate(${mini.winkel} 100 100)`);
    const rest = Math.ceil((mini.zeit - (t - mini.seit)) / 1000);
    const z = $('ring-zeit');
    z.textContent = rest <= 15 ? `Noch ${Math.max(0, rest)} s` : '';
    z.className = 'ring-zeit' + (rest <= 15 ? ' warn' : '');
    if (rest <= 0 && !mini.fertig) {
        mini.fertig = true;
        shake();
        miniStatus('Zu lange gezögert!', 'bad');
        setTimeout(() => miniEnde({ ok: false, zeit: true }), 900);
        return;
    }
    mini.raf = requestAnimationFrame(ringLoop);
}

function ringDruck() {
    if (!mini || mini.typ !== 'ring' || mini.fertig || mini.pause) return;
    const im = ((mini.winkel - mini.ziel + 360) % 360) <= mini.breite;
    if (!im) {
        mini.fertig = true;
        shake();
        miniStatus('Daneben – verkantet!', 'bad');
        setTimeout(() => miniEnde({ ok: false }), 900);
        return;
    }
    $('ring-ziel').classList.add('treffer');
    mini.runde += 1;
    if (mini.runde >= mini.runden.length) {
        mini.fertig = true;
        miniStatus(`${mini.runde} / ${mini.runden.length} gesetzt`, 'good');
        setTimeout(() => miniEnde({ ok: true }), 600);
        return;
    }
    mini.pause = true; // kurz zeigen, dann nächste Runde
    setTimeout(() => { if (mini && mini.typ === 'ring') { mini.pause = false; ringRunde(); } }, 350);
}
$('ring').addEventListener('mousedown', ringDruck);

function startMini(d) {
    $('mini-title').textContent = d.titel || 'Arbeitsschritt';
    $('mini-kreuz').classList.toggle('hidden', d.typ !== 'kreuz');
    $('mini-fuellen').classList.toggle('hidden', d.typ !== 'fuellen');
    $('mini-ring').classList.toggle('hidden', d.typ !== 'ring');
    $('mini').classList.remove('hidden');
    if (d.typ === 'kreuz') startKreuz(d);
    else if (d.typ === 'ring') startRing(d);
    else startFuellen(d);
}

/* ---------------- Checkliste ---------------- */

let schritte = [];
function renderSchritte(aktuell) {
    const list = $('st-list');
    list.replaceChildren();
    const von = Math.max(0, aktuell - 3);
    const bis = Math.min(schritte.length, von + 7);
    for (let i = von; i < bis; i++) {
        const li = el('li', i < aktuell - 1 ? 'done' : i === aktuell - 1 ? 'cur' : '', schritte[i]);
        list.append(li);
    }
    $('st-count').textContent = `Schritt ${aktuell} / ${schritte.length}`;
    $('st-bar').style.width = ((aktuell - 1) / schritte.length) * 100 + '%';
}

/* ---------------- Nachrichten & Tasten ---------------- */

window.addEventListener('message', (e) => {
    const d = e.data || {};
    switch (d.action) {
        case 'open':
            open = true;
            basis = d.basis || {};
            renderBasis();
            $('app').classList.remove('hidden', 'invisible');
            setTab(d.tab || 'uebersicht');
            break;
        case 'close':
            open = false;
            $('app').classList.add('hidden');
            break;
        case 'hide': $('app').classList.add('invisible'); break;
        case 'show': $('app').classList.remove('invisible'); break;
        case 'mini': startMini(d.daten || {}); break;
        case 'schritte':
            if (!d.liste) { $('schritte').classList.add('hidden'); break; }
            schritte = d.liste;
            $('st-title').textContent = d.titel || 'Reparatur';
            $('st-fehler').textContent = 'Fehler: 0';
            $('st-fehler').className = '';
            $('schritte').classList.remove('hidden');
            renderSchritte(d.aktuell || 1);
            break;
        case 'schritteAktuell': renderSchritte(d.aktuell); break;
        case 'schritteFehler':
            $('st-fehler').textContent = `Fehler: ${d.fehler}`;
            $('st-fehler').className = 'bad';
            break;
    }
});

document.addEventListener('keydown', (e) => {
    if (mini) {
        if (e.key === 'Escape') return mini.fertig || mini.typ === 'ende' ? null : miniEnde({ abbruch: true });
        if (mini.typ === 'kreuz' && /^[1-9]$/.test(e.key)) return kreuzKlick(Number(e.key) - 1);
        if (mini.typ === 'ring' && (e.code === 'Space' || e.code === 'KeyE') && !e.repeat) { e.preventDefault(); return ringDruck(); }
        if (mini.typ === 'fuellen') {
            if (e.code === 'Space' && !e.repeat) { e.preventDefault(); giessen(true); }
            if (e.key === 'Enter') messstab();
        }
        return;
    }
    if (open && e.key === 'Escape' && !$('form').classList.contains('hidden')) return $('form').classList.add('hidden');
    if (open && (e.key === 'Escape' || e.key === 'F4')) closeTablet(true);
});

document.addEventListener('keyup', (e) => {
    if (mini && e.code === 'Space') giessen(false);
});
