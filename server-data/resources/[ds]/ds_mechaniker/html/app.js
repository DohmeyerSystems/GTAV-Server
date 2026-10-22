// Diagnosegerät: nur textContent, keine HTML-Strings aus Spieldaten.
const resource = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_mechaniker';
const $ = (id) => document.getElementById(id);
const money = (n) => '$' + Math.round(Number(n) || 0).toLocaleString('de-DE');
let open = false;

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
    if (text !== undefined) e.textContent = text;
    return e;
}

function toast(text, kind) {
    const t = el('div', 'toast ' + (kind || ''), text);
    $('toasts').appendChild(t);
    setTimeout(() => t.remove(), 3500);
}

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

function partCard(p, i, elektro) {
    const card = el('div', 'part');
    card.style.animationDelay = i * 0.05 + 's';
    const off = elektro && p.key === 'oel';
    const v = Math.round(p.wert);
    if (off) card.classList.add('off');
    else if (v < 25) card.classList.add('bad');
    else if (v < 60) card.classList.add('warn');

    const top = el('div', 'top');
    const gauge = el('div', 'gauge');
    gauge.style.setProperty('--c', off ? 'var(--muted)' : color(v));
    gauge.style.setProperty('--p', 0);
    requestAnimationFrame(() => setTimeout(() => gauge.style.setProperty('--p', off ? 0 : v), 50));
    gauge.append(el('b', '', off ? '–' : v + '%'));
    top.append(gauge);
    const info = el('div');
    info.append(el('div', 'name', p.label));
    info.append(el('div', 'state', off ? 'Elektrofahrzeug' : statusText(v)));
    top.append(info);
    card.append(top);

    const need = el('div', 'need');
    const btn = el('button', 'fix', 'Reparieren');
    if (off) {
        btn.disabled = true;
        btn.textContent = 'Nicht nötig';
    } else if (p.aktion) {
        need.append(document.createTextNode(p.aktion));
        btn.textContent = p.grund ? p.grund : 'Abpumpen';
        btn.disabled = !!p.grund;
        btn.addEventListener('click', () => post('reparieren', { key: p.key }));
    } else if (p.menge) {
        need.append(document.createTextNode(`Benötigt: `));
        need.append(el('b', '', `${p.menge}× ${p.itemLabel}`));
        need.append(el('span', p.vorhanden < p.menge ? 'miss' : '', ` (${p.vorhanden} dabei)`));
        if (p.ziel < 100) need.append(document.createTextNode(` · unterwegs bis ${p.ziel} %`));
        btn.textContent = p.grund ? p.grund : 'Reparieren';
        btn.disabled = !!p.grund;
        btn.addEventListener('click', () => post('reparieren', { key: p.key }));
    } else {
        btn.textContent = p.grund || 'In Ordnung';
        btn.disabled = true;
    }
    card.append(need, btn);
    return card;
}

async function loadInvoice() {
    const data = (await post('rechnungDaten')) || { arbeiten: [], leute: [] };
    const lines = $('lines');
    lines.replaceChildren();
    let sum = 0;
    (data.arbeiten || []).forEach((a) => {
        sum += a.betrag;
        const row = el('div', 'line');
        row.append(el('span', '', a.text), el('b', '', money(a.betrag)));
        lines.append(row);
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
        sel.append(o);
    });
    if (!sel.children.length) {
        const o = el('option', '', 'Niemand in der Nähe');
        o.value = '';
        sel.append(o);
    }
    $('btn-bill').disabled = !sel.value;
}

function render(d) {
    open = true;
    $('app').classList.remove('hidden');
    $('veh-name').textContent = d.fahrzeug.name;
    $('veh-plate').textContent = d.fahrzeug.kennzeichen;
    $('veh-km').textContent = Math.round(d.daten.km).toLocaleString('de-DE') + ' km';
    const ort = $('chip-ort');
    ort.textContent = d.daten.werkstatt ? 'In der Werkstatt' : 'Unterwegs (mobile Reparatur)';
    ort.className = 'chip ' + (d.daten.werkstatt ? 'ok' : '');
    const tools = $('chip-tools');
    tools.textContent = d.daten.werkzeug ? 'Werkzeugkasten ✓' : 'Werkzeugkasten fehlt';
    tools.className = 'chip ' + (d.daten.werkzeug ? 'ok' : 'no');
    const parts = $('parts');
    parts.replaceChildren();
    d.daten.teile.forEach((p, i) => parts.append(partCard(p, i, d.fahrzeug.elektro)));
    loadInvoice();
}

function close(notify) {
    if (!open) return;
    open = false;
    $('app').classList.add('hidden');
    if (notify) post('close');
}

window.addEventListener('message', (e) => {
    const d = e.data || {};
    if (d.action === 'open') render(d);
    else if (d.action === 'close') { open = false; $('app').classList.add('hidden'); }
});

document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && open) close(true); });
$('btn-close').addEventListener('click', () => close(true));
$('btn-hu').addEventListener('click', () => post('hu'));
$('in-amount').addEventListener('input', (e) => {
    const digits = e.target.value.replace(/\D/g, '').slice(0, 6);
    e.target.value = digits ? Number(digits).toLocaleString('de-DE') : '';
});
$('btn-bill').addEventListener('click', async () => {
    const amount = parseInt($('in-amount').value.replace(/\D/g, ''), 10) || 0;
    if (amount < 1) return toast('Bitte einen Betrag eingeben.', 'bad');
    $('btn-bill').disabled = true;
    const res = await post('rechnung', { target: Number($('in-target').value), amount, reason: $('in-reason').value.trim() });
    if (res && res.ok) {
        toast(res.message, 'good');
        loadInvoice();
    } else {
        toast((res && res.message) || 'Fehlgeschlagen.', 'bad');
        $('btn-bill').disabled = false;
    }
});
