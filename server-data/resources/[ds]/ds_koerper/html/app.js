// Körper-Ansicht: nur textContent, keine HTML-Strings aus Spieldaten.
const resource = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_koerper';
const $ = (id) => document.getElementById(id);
const STUFE = ['', 'leicht', 'mittel', 'schwer'];
let d = null;
let zoneSel = null;
let open = false;

function post(name, data) {
    return fetch(`https://${resource}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(data || {}) }).catch(() => null);
}

function el(tag, cls, text) {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined && text !== null) e.textContent = text;
    return e;
}

function zoneLabel(key) {
    const z = (d.zonen || []).find((x) => x.key === key);
    return z ? z.label : key;
}

function verletzungen(zone) {
    return ((d.zustand && d.zustand.z) || {})[zone] || [];
}

function schwere(zone) {
    return verletzungen(zone).reduce((m, v) => Math.max(m, v.s), 0);
}

function blutet(zone) {
    return verletzungen(zone).some((v) => v.b && !v.v);
}

function renderBody() {
    document.querySelectorAll('#body .zone').forEach((p) => {
        const z = p.dataset.zone;
        p.classList.remove('s1', 's2', 's3', 'blutet', 'sel');
        const s = schwere(z);
        if (s) p.classList.add('s' + s);
        if (blutet(z)) p.classList.add('blutet');
        if (z === zoneSel) p.classList.add('sel');
    });
    const blut = Math.round((d.zustand && d.zustand.blut) || 100);
    $('blut').textContent = blut + ' %';
    $('blut-bar').style.width = blut + '%';
}

function aktionButton(b, zone, index, v) {
    const max = b.arten && v ? b.arten[v.a] : null;
    const zuSchwer = v && max !== undefined && max !== null && v.s > max;
    const btn = el('button', 'act' + (b.fach ? ' fach' : ''), b.label);
    btn.append(el('small', '', zuSchwer ? 'zu schwer – Arzt/Krankenhaus' : `${b.itemLabel} (${b.vorhanden} dabei)`));
    btn.disabled = zuSchwer || b.vorhanden < 1;
    btn.addEventListener('click', () => post('behandeln', { key: b.key, zone, index: index + 1 }));
    return btn;
}

function renderZone() {
    const list = $('verletzungen');
    list.replaceChildren();
    if (!zoneSel) {
        $('zone-title').textContent = 'Bereich wählen';
        list.append(el('div', 'empty', 'Klicke auf einen Körperbereich, um Verletzungen zu sehen und zu behandeln.'));
        return;
    }
    $('zone-title').textContent = zoneLabel(zoneSel);
    const inj = verletzungen(zoneSel);
    if (!inj.length) {
        list.append(el('div', 'empty ok', 'Keine Verletzungen.'));
        return;
    }
    inj.forEach((v, i) => {
        const art = (d.arten || {})[v.a] || { label: v.a };
        const card = el('div', 'inj s' + v.s);
        card.append(el('div', 'n', `${art.label} (${STUFE[v.s] || v.s})`));
        const status = [];
        if (v.b && !v.v) status.push('🩸 blutet');
        if (v.v) status.push('✓ versorgt – heilt');
        if (v.g === 'gips') status.push('Gips');
        if (v.g === 'schiene') status.push('geschient');
        if (!v.v && !art.heilt && v.g !== 'gips') status.push('heilt nicht von selbst');
        card.append(el('div', 'm', status.join(' · ') || 'unversorgt'));
        const acts = el('div', 'acts');
        (d.behandlungen || []).filter((b) => !b.global && b.arten && b.arten[v.a] !== undefined).forEach((b) => acts.append(aktionButton(b, zoneSel, i, v)));
        if (!acts.children.length) acts.append(el('div', 'empty', 'Keine passende Behandlung verfügbar.'));
        card.append(acts);
        list.append(card);
    });
}

function renderGlobal() {
    const g = $('global');
    g.replaceChildren();
    const glob = (d.behandlungen || []).filter((b) => b.global);
    if (!glob.length) g.append(el('div', 'empty', '–'));
    const acts = el('div', 'acts');
    glob.forEach((b) => acts.append(aktionButton(b, null, -1, null)));
    g.append(acts);
    const sm = d.zustand && d.zustand.sm && d.zustand.sm > d.jetzt;
    if (sm) g.append(el('div', 'empty ok', `Schmerzmittel wirkt noch ${Math.ceil((d.zustand.sm - d.jetzt) / 60)} Min.`));
    $('hint-krankenhaus').textContent = d.patient
        ? (d.krankenhaus ? 'Im Krankenhaus: OP und Gips möglich.' : 'Operation und Gips nur im Krankenhaus.')
        : 'Schwere Verletzungen (Schuss, Bruch) brauchen einen Arzt. Ohne Personal im Dienst: Notaufnahme im Krankenhaus.';
}

function renderKleidung() {
    $('kleidung-wrap').classList.toggle('hidden', !!d.patient || !d.kleidung);
    if (d.patient || !d.kleidung) return;
    const box = $('kleidung');
    box.replaceChildren();
    let gruppe = null;
    d.kleidung.forEach((k, i) => {
        if (k.gruppe !== gruppe) {
            gruppe = k.gruppe;
            box.append(el('div', 'grp', gruppe));
        }
        const row = el('div', 'kl' + (k.an ? '' : ' off'));
        row.style.animationDelay = i * 0.02 + 's';
        const left = el('div');
        left.append(el('div', 'n', k.label), el('div', 's', k.an ? 'getragen' : 'nichts an'));
        row.append(left);
        if (k.an) {
            const b = el('button', '', 'Ausziehen');
            b.addEventListener('click', () => post('ausziehen', { key: k.key }));
            row.append(b);
        }
        box.append(row);
    });
}

function renderVitals() {
    $('vitals-wrap').classList.toggle('hidden', !d.vitals);
    if (!d.vitals) return;
    const box = $('vitals');
    box.replaceChildren();
    [['Gesundheit', d.vitals.gesundheit], ['Schutzweste', d.vitals.weste], ['Sättigung', d.vitals.hunger], ['Durst gestillt', d.vitals.durst]].forEach(([label, v]) => {
        const w = el('div', 'vital');
        const r = el('div', 'row');
        r.append(el('span', '', label), el('b', '', `${Math.round(v)} %`));
        const bar = el('div', 'bar');
        const s = el('span');
        s.style.width = Math.max(0, Math.min(100, v)) + '%';
        bar.append(s);
        w.append(r, bar);
        box.append(w);
    });
}

function render() {
    $('eyebrow').textContent = d.patient ? 'Patient' : 'Mein Körper';
    $('title').textContent = d.patient ? d.patient : 'Kleidung & Gesundheit';
    if (!zoneSel) {
        const first = (d.zonen || []).find((z) => verletzungen(z.key).length);
        zoneSel = first ? first.key : null;
    }
    renderBody();
    renderZone();
    renderGlobal();
    renderKleidung();
    renderVitals();
}

document.querySelectorAll('#body .zone').forEach((p) => p.addEventListener('click', () => {
    zoneSel = p.dataset.zone;
    renderBody();
    renderZone();
}));

window.addEventListener('message', (e) => {
    const m = e.data || {};
    if (m.action === 'open' || m.action === 'update') {
        if (m.action === 'open') zoneSel = null;
        d = m;
        open = true;
        $('app').classList.remove('hidden', 'invisible');
        render();
    } else if (m.action === 'hide') {
        $('app').classList.add('invisible');
    } else if (m.action === 'show') {
        $('app').classList.remove('invisible');
    } else if (m.action === 'close') {
        open = false;
        $('app').classList.add('hidden');
    }
});

function close() {
    if (!open) return;
    open = false;
    $('app').classList.add('hidden');
    post('close');
}
document.addEventListener('keydown', (e) => { if ((e.key === 'Escape' || e.key === 'F3') && open) close(); });
$('btn-close').addEventListener('click', close);
