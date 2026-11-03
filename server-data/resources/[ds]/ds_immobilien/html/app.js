// Immobilien – Möbelkatalog, Einrichten und Platzier-Editor
const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_immobilien';
const $ = (id) => document.getElementById(id);
const post = (name, data = {}) => fetch(`https://${RES}/${name}`, {
    method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(data),
}).then((r) => r.json()).catch(() => ({}));

const money = (v) => '$' + Math.floor(v || 0).toLocaleString('de-DE');
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

// Kategorie-Kürzel statt Symbolen; Katalogbild, wenn vorhanden (Quasar-Möbel)
const KUERZEL = {
    sofa: 'So', tisch: 'Ti', stuhl: 'St', bett: 'Be', lager: 'La', kueche: 'Kü', bad: 'Ba', technik: 'Te', licht: 'Li',
    deko: 'De', pflanze: 'Pf', bild: 'Bi', garten: 'Ga', sport: 'Sp', sicherheit: 'Si', hinterzimmer: 'Hz',
};
const ico = (k) => k && k.img
    ? `<img src="${esc(k.img)}" referrerpolicy="no-referrer" alt="" loading="lazy" onerror="this.replaceWith(document.createTextNode('${KUERZEL[k.kat] || '–'}'))">`
    : (KUERZEL[(k || {}).kat] || '–');

const S = { modus: 'laden', tab: 'katalog', kat: null, suche: '', kategorien: [], katalog: [], lager: [], platziert: [], gebuehr: null };
let kaufItem = null, bildItem = null;

// ---------------------------------------------------------------------------
// Katalog
// ---------------------------------------------------------------------------

const KAT = () => Object.fromEntries(S.katalog.map((k) => [k.key, k]));
const imGarten = () => S.modus === 'garten';

function tabs() {
    const list = [{ key: 'katalog', label: S.modus === 'laden' ? 'Sortiment' : 'Katalog (Lieferung)' }, { key: 'lager', label: 'Meine Möbel', n: S.lager.reduce((a, l) => a + l.anzahl, 0) }];
    if (S.modus !== 'laden') list.push({ key: 'platziert', label: imGarten() ? 'Im Garten' : 'In der Wohnung', n: S.platziert.length });
    $('tabs').innerHTML = list.map((t) => `<button class="tab ${S.tab === t.key ? 'on' : ''}" data-tab="${t.key}">${t.label}${t.n !== undefined ? `<span class="n">${t.n}</span>` : ''}</button>`).join('');
}

function kats() {
    const vorhanden = new Set(S.katalog.filter(sichtbar).map((k) => k.kat));
    const list = [{ key: null, label: 'Alle' }, ...S.kategorien.filter((k) => vorhanden.has(k.key))];
    $('kats').innerHTML = list.map((k) => `<button class="kat ${S.kat === k.key ? 'on' : ''}" data-kat="${k.key ?? ''}">${esc(k.label)}</button>`).join('');
}

function sichtbar(k) { return !imGarten() || k.garten; }

function filter(k) {
    if (!k || !sichtbar(k)) return false;
    if (S.kat && k.kat !== S.kat) return false;
    return !S.suche || k.label.toLowerCase().includes(S.suche);
}

function tags(k) {
    const t = [];
    if (k.lager) t.push(`<span class="tag">${k.lager} Fächer</span>`);
    if (k.kleiderschrank) t.push('<span class="tag">Kleiderschrank</span>');
    if (k.bild) t.push('<span class="tag">eigenes Bild</span>');
    if (k.alarm) t.push('<span class="tag">Alarm</span>');
    if (k.funktion) t.push(`<span class="tag">${{ dusche: 'Dusche', badewanne: 'Badewanne', toilette: 'Toilette', waschbecken: 'Waschbecken', herd: 'Kochen', grill: 'Grillen' }[k.funktion] || 'Funktion'}</span>`);
    if (k.garten) t.push('<span class="tag g">Garten</span>');
    return t.join('');
}

function grid() {
    const kat = KAT();
    let html = '';
    if (S.tab === 'katalog') {
        html = S.katalog.filter(filter).map((k) => `
            <div class="card">
                <div class="ico">${ico(k)}</div>
                <div class="name">${esc(k.label)}</div>
                <div class="meta">${tags(k)}</div>
                <div class="preis">${money(k.preis)}</div>
                <div class="row"><button class="btn" data-kaufen="${k.key}">Kaufen</button></div>
            </div>`).join('');
    } else if (S.tab === 'lager') {
        html = S.lager.map((l) => ({ ...l, k: kat[l.key] })).filter((l) => filter(l.k)).map((l) => `
            <div class="card">
                <div class="ico">${ico(l.k)}</div>
                <div class="name">${esc(l.k.label)}</div>
                <div class="meta"><span class="tag">${l.anzahl}× auf Lager</span>${tags(l.k)}</div>
                <div class="row">${S.modus === 'laden' ? '<span class="muted">In der Wohnung mit /einrichten aufstellen.</span>' : `<button class="btn" data-aufstellen="${l.key}">Aufstellen</button>`}</div>
            </div>`).join('');
    } else {
        html = S.platziert.filter((p) => filter(kat[p.key] || { label: p.label, kat: '', garten: true })).map((p) => `
            <div class="card">
                <div class="ico">${p.bild && p.url ? `<img src="${esc(p.url)}" referrerpolicy="no-referrer" alt="" onerror="this.replaceWith('Bi')">` : ico(kat[p.key])}</div>
                <div class="name">${esc(p.label)}</div>
                <div class="row">
                    <button class="btn" data-verschieben="${p.id}">Verschieben</button>
                    ${p.bild ? `<button class="btn ghost" data-bild="${p.id}">Bild</button>` : ''}
                    <button class="btn bad" data-einlagern="${p.id}" title="Zurück in „Meine Möbel“">Einlagern</button>
                </div>
            </div>`).join('');
    }
    $('grid').innerHTML = html || `<div class="leer">${S.tab === 'lager' ? 'Noch keine Möbel auf Lager – kauf welche im Katalog.' : S.tab === 'platziert' ? 'Hier steht noch nichts.' : 'Nichts gefunden.'}</div>`;
}

function hinweis() {
    $('hinweis').textContent = S.modus === 'laden'
        ? 'Gekaufte Möbel landen in „Meine Möbel“ und können in jeder deiner Immobilien aufgestellt werden.'
        : `Lieferung: +${Math.round((S.gebuehr?.prozent || 0) * 100)} % (mind. ${money(S.gebuehr?.min)}) · Im Möbelhaus ohne Liefergebühr.${imGarten() ? ' Es werden nur gartentaugliche Möbel angezeigt.' : ''}`;
}

function render() { tabs(); kats(); grid(); hinweis(); }

let toastTimer;
function toast(msg, ok) {
    if (!msg) return;
    const t = $('toast');
    t.textContent = msg;
    t.className = 'toast ' + (ok ? 'ok' : 'err');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => t.classList.add('hidden'), 4500);
}

// ---------------------------------------------------------------------------
// Dialoge
// ---------------------------------------------------------------------------

function kaufSumme() {
    const n = Math.max(1, Math.min(20, parseInt($('kauf-anzahl').value, 10) || 1));
    const summe = kaufItem.preis * n;
    const gebuehr = S.gebuehr ? Math.max(S.gebuehr.min, Math.floor(summe * S.gebuehr.prozent)) : 0;
    $('kauf-summe').innerHTML = `${n} × ${money(kaufItem.preis)} = ${money(summe)}${gebuehr ? `<br>+ Lieferung ${money(gebuehr)}` : ''}<br>Gesamt: <b>${money(summe + gebuehr)}</b>`;
    return n;
}

function kaufOeffnen(key) {
    kaufItem = KAT()[key];
    if (!kaufItem) return;
    $('kauf-name').textContent = kaufItem.label;
    $('kauf-anzahl').value = 1;
    kaufSumme();
    $('kauf').classList.remove('hidden');
}

function bildOeffnen(id) {
    bildItem = S.platziert.find((p) => String(p.id) === String(id));
    if (!bildItem) return;
    $('bild-name').textContent = bildItem.label;
    $('bild-url').value = bildItem.url || '';
    vorschau();
    $('bild').classList.remove('hidden');
    $('bild-url').focus();
}

function vorschau() {
    const url = $('bild-url').value.trim();
    const img = $('bild-vorschau');
    img.referrerPolicy = 'no-referrer';
    if (/^https:\/\//i.test(url)) img.src = url; else img.removeAttribute('src');
}

async function bildSpeichern(url) {
    const id = bildItem.id;
    $('bild').classList.add('hidden');
    const r = await post('bildLink', { id, url });
    if (r.platziert) S.platziert = r.platziert;
    toast(r.message, r.ok);
    render();
}

// ---------------------------------------------------------------------------
// Events
// ---------------------------------------------------------------------------

document.addEventListener('click', async (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    const d = b.dataset;
    if (d.tab) { S.tab = d.tab; render(); }
    else if (d.kat !== undefined && b.classList.contains('kat')) { S.kat = d.kat || null; render(); }
    else if (d.kaufen) kaufOeffnen(d.kaufen);
    else if (d.aufstellen) post('aufstellen', { key: d.aufstellen });
    else if (d.verschieben) post('verschieben', { id: Number(d.verschieben) });
    else if (d.bild) bildOeffnen(d.bild);
    else if (d.einlagern) {
        b.disabled = true;
        const r = await post('einlagern', { id: Number(d.einlagern) });
        if (r.platziert) S.platziert = r.platziert;
        if (r.lager) S.lager = r.lager;
        toast(r.message, r.ok);
        render();
    } else if (d.d) {
        const i = $('kauf-anzahl');
        i.value = Math.max(1, Math.min(20, (parseInt(i.value, 10) || 1) + Number(d.d)));
        kaufSumme();
    }
});

$('schliessen').onclick = () => post('schliessen');
$('suche').oninput = (e) => { S.suche = e.target.value.trim().toLowerCase(); grid(); };
$('kauf-anzahl').oninput = kaufSumme;
$('kauf-nein').onclick = () => $('kauf').classList.add('hidden');
$('kauf-ja').onclick = async () => {
    const anzahl = kaufSumme();
    $('kauf-ja').disabled = true;
    const r = await post('kaufen', { key: kaufItem.key, anzahl });
    $('kauf-ja').disabled = false;
    $('kauf').classList.add('hidden');
    if (r.lager) S.lager = r.lager;
    toast(r.message, r.ok);
    render();
};
$('bild-url').oninput = vorschau;
$('bild-nein').onclick = () => $('bild').classList.add('hidden');
$('bild-ja').onclick = () => bildSpeichern($('bild-url').value.trim());
$('bild-leer').onclick = () => bildSpeichern('');

// ---------------------------------------------------------------------------
// Platzier-Editor
// ---------------------------------------------------------------------------

const FELDER = [['x', 'X'], ['y', 'Y'], ['z', 'Z'], ['rx', 'RX'], ['ry', 'RY'], ['rz', 'RZ']];
const ED = { werte: {}, schritt: 0.05 };
const DREH = { 0.01: 1, 0.05: 5, 0.25: 15 };

function editorRender() {
    $('ed-felder').innerHTML = FELDER.map(([k, l]) => `
        <div class="ed-row">
            <label>${l}</label>
            <button data-ed="${k}" data-r="-1">−</button>
            <input data-feld="${k}" type="text" inputmode="decimal" value="${(+ED.werte[k] || 0).toFixed(k.startsWith('r') ? 1 : 3)}">
            <button data-ed="${k}" data-r="1">+</button>
        </div>`).join('');
}

function editorSenden() { post('editor', ED.werte); }

$('editor').addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    if (b.dataset.ed) {
        const k = b.dataset.ed;
        const s = k.startsWith('r') ? DREH[ED.schritt] : ED.schritt;
        ED.werte[k] = (+ED.werte[k] || 0) + s * Number(b.dataset.r);
        if (k.startsWith('r')) ED.werte[k] = ((ED.werte[k] % 360) + 360) % 360;
        editorRender();
        editorSenden();
    } else if (b.dataset.s) {
        ED.schritt = Number(b.dataset.s);
        document.querySelectorAll('.ed-schritt button').forEach((x) => x.classList.toggle('on', x === b));
    } else if (b.dataset.a) {
        post('editorAktion', { aktion: b.dataset.a });
    }
});

$('editor').addEventListener('change', (e) => {
    const k = e.target.dataset.feld;
    if (!k) return;
    const v = parseFloat(String(e.target.value).replace(',', '.'));
    if (Number.isFinite(v)) { ED.werte[k] = v; editorSenden(); }
    editorRender();
});

// ---------------------------------------------------------------------------
// Nachrichten vom Client
// ---------------------------------------------------------------------------

window.addEventListener('message', (e) => {
    const m = e.data || {};
    if (m.action === 'katalog') {
        Object.assign(S, {
            modus: m.modus, kategorien: m.kategorien || [], katalog: m.katalog || [], lager: m.lager || [], platziert: m.platziert || [],
            gebuehr: m.gebuehr || null, tab: m.modus === 'laden' ? 'katalog' : 'lager', kat: null, suche: '',
        });
        $('suche').value = '';
        $('titel').textContent = m.titel || 'Einrichten';
        $('modus-label').textContent = m.modus === 'laden' ? 'Möbelhaus' : m.modus === 'garten' ? 'Garten einrichten' : 'Wohnung einrichten';
        $('kauf').classList.add('hidden');
        $('bild').classList.add('hidden');
        $('app').classList.remove('hidden');
        render();
    } else if (m.action === 'katalogZu') {
        $('app').classList.add('hidden');
    } else if (m.action === 'editor') {
        if (!m.offen) return $('editor').classList.add('hidden');
        ED.werte = { ...m.werte };
        $('ed-label').textContent = m.label || '';
        editorRender();
        $('editor').classList.remove('hidden');
    }
});

document.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape') return;
    if (!$('editor').classList.contains('hidden')) return post('editorAktion', { aktion: 'zurueck' });
    if (!$('kauf').classList.contains('hidden')) return $('kauf').classList.add('hidden');
    if (!$('bild').classList.contains('hidden')) return $('bild').classList.add('hidden');
    if (!$('app').classList.contains('hidden')) post('schliessen');
});
