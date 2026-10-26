// Funkgerät: Kanalwahl, Dienstkanäle, Lautstärke, Status, Notruftaste; Rauschen und Sprecher-Anzeige beim Empfang
const resource = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_funk';
const $ = (id) => document.getElementById(id);
const el = (tag, cls, text) => { const e = document.createElement(tag); if (cls) e.className = cls; if (text !== undefined) e.textContent = text; return e; };
const post = (name, data) => fetch(`https://${resource}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(data || {}) })
    .then((r) => r.json()).catch(() => null);

let daten = null;           // vom Server beim Öffnen
let zustand = { kanal: 0, signal: 0, digital: false, lautstaerke: 60 };
let offen = false;
let rxNamen = [];
let tx = false;
let keinNetzBis = 0;
let statusAktiv = null;
let meldungTimer = null;

const rauschen = $('rauschen');
const keinnetz = $('keinnetz');

function zahl(nr) { return Number(nr).toFixed(2).replace('.', ','); }
function istDigital(nr) { return nr > 0 && daten && nr <= daten.geschuetzt; }
function kanalName(nr) { const k = (daten && daten.kanaele || []).find((x) => x.nr === nr); return k ? k.name : null; }

function stufe(s) { return s > 0.6 ? 4 : s > 0.4 ? 3 : s > 0.2 ? 2 : s > 0.06 ? 1 : 0; }

function zeichnen() {
    const nr = zustand.kanal || 0;
    const an = nr > 0;
    const digital = istDigital(nr);
    const d = $('display');
    d.classList.toggle('aus', !an);
    d.classList.toggle('keinnetz', an && digital && zustand.signal < 0.06);
    $('btn-an').setAttribute('aria-pressed', String(an));
    $('kanal-anzeige').textContent = !an ? 'AUS' : digital ? `K ${String(nr).padStart(2, '0')}` : `${zahl(nr)}`;
    $('kanal-name').textContent = !an ? 'Gerät ausgeschaltet' : digital ? (kanalName(nr) || 'Behördenfunk') : 'Jedermannfunk · MHz';
    $('art').textContent = !an ? '' : digital ? 'DIGITAL' : 'ANALOG · DIREKT';
    const balken = $('balken');
    balken.classList.toggle('hidden', !an || !digital);
    [...balken.children].forEach((b, i) => b.classList.toggle('an', i < stufe(zustand.signal)));
    $('rx').textContent = rxNamen.length ? `▸ ${rxNamen.join(', ')}` : '';
    $('tx').classList.toggle('hidden', !tx);
    $('btn-teilnehmer').classList.toggle('hidden', !(an && digital));
    if (!(an && digital)) $('teilnehmer').classList.add('hidden');
    document.querySelectorAll('#schnell .chip').forEach((c) => c.classList.toggle('aktiv', Number(c.dataset.nr) === nr));
    mini();
}

function akkuZeigen(akku, laden) {
    const a = Math.max(0, Math.round(akku));
    $('akku-wert').textContent = `${a}%${laden ? ' ⚡' : ''}`;
    $('akku').classList.toggle('niedrig', a <= 15);
}

function meldung(text) {
    $('kanal-name').textContent = text;
    clearTimeout(meldungTimer);
    meldungTimer = setTimeout(zeichnen, 2600);
}

async function wechseln(nr) {
    if (!nr || Number.isNaN(nr)) return meldung('Ungültiger Kanal');
    const r = await post('kanal', { nr });
    if (r && r.zustand) zustand = r.zustand;
    if (!r || !r.ok) return meldung((r && r.info) || 'Nicht möglich');
    $('eingabe').value = '';
    zeichnen();
}

function naechster(richtung) {
    const nr = zustand.kanal || 0;
    const liste = (daten.kanaele || []).map((k) => k.nr).sort((a, b) => a - b);
    const ab = daten.geschuetzt + 1;
    if (istDigital(nr)) {
        const i = liste.indexOf(nr) + richtung;
        if (i >= 0 && i < liste.length) return liste[i];
        return richtung > 0 ? ab : nr;
    }
    const neu = Math.floor(nr || ab) + richtung;
    if (neu < ab) return liste.length ? liste[liste.length - 1] : ab;
    return Math.min(neu, Math.floor(daten.max));
}

function schnellwahl() {
    const box = $('schnell');
    box.replaceChildren();
    const k = daten.kanaele || [];
    $('schnell-block').classList.toggle('hidden', !k.length);
    k.forEach((x) => {
        const c = el('button', 'chip');
        c.dataset.nr = x.nr;
        c.append(el('b', null, String(x.nr).padStart(2, '0')), document.createTextNode(x.name));
        c.addEventListener('click', () => wechseln(x.nr));
        box.append(c);
    });
}

function statusTasten() {
    const box = $('status');
    box.replaceChildren();
    const s = daten.status;
    $('status-block').classList.toggle('hidden', !s);
    if (!s) return;
    // Lua-Liste { [1]=…, [6]=… } kommt als JSON-Array (Index ab 0) an
    const text = (i) => (Array.isArray(s) ? s[i - 1] : (s[i] || s[String(i)]));
    for (let i = 1; i <= 6; i += 1) {
        if (!text(i)) continue;
        const b = el('button', statusAktiv === i ? 'aktiv' : '', String(i));
        b.title = text(i);
        b.addEventListener('click', async () => {
            const r = await post('status', { nr: i });
            if (r && r.ok) { statusAktiv = i; statusTasten(); meldung(`Status ${i}: ${b.title}`); }
        });
        box.append(b);
    }
}

function mini() {
    const m = $('mini');
    const an = (zustand.kanal || 0) > 0;
    const keinNetz = Date.now() < keinNetzBis;
    const zeigen = !offen && an && (rxNamen.length || tx || keinNetz);
    m.classList.toggle('hidden', !zeigen);
    if (!zeigen) return;
    m.replaceChildren();
    m.classList.toggle('keinnetz', keinNetz);
    const nr = zustand.kanal;
    m.append(el('span', 'k', istDigital(nr) ? `K ${String(nr).padStart(2, '0')}` : zahl(nr)));
    if (keinNetz) m.append(document.createTextNode('Kein Netz'));
    else if (tx) m.append(el('span', 'tx', 'TX'), document.createTextNode('Senden'));
    else m.append(document.createTextNode(rxNamen.join(', ')));
}

// ---------------------------------------------------------------------------
// Bedienung
// ---------------------------------------------------------------------------

$('btn-an').addEventListener('click', async () => {
    if ((zustand.kanal || 0) > 0) {
        const r = await post('aus');
        if (r && r.zustand) zustand = r.zustand;
        zeichnen();
        return;
    }
    const erster = (daten.kanaele || [])[0];
    wechseln(daten.letzter || (erster && erster.nr) || daten.geschuetzt + 1);
});
$('btn-hoch').addEventListener('click', () => wechseln(naechster(1)));
$('btn-runter').addEventListener('click', () => wechseln(naechster(-1)));
$('btn-wechseln').addEventListener('click', () => wechseln(Number($('eingabe').value.replace(',', '.'))));
$('eingabe').addEventListener('keydown', (e) => { if (e.key === 'Enter') $('btn-wechseln').click(); });

let lautTimer = null;
$('laut').addEventListener('input', (e) => {
    $('laut-wert').textContent = e.target.value;
    clearTimeout(lautTimer);
    lautTimer = setTimeout(() => post('lautstaerke', { wert: Number(e.target.value) }), 150);
});

$('btn-teilnehmer').addEventListener('click', async () => {
    const box = $('teilnehmer');
    if (!box.classList.contains('hidden')) return box.classList.add('hidden');
    const r = await post('teilnehmer');
    box.replaceChildren();
    const l = (r && r.liste) || [];
    if (!l.length) box.append(el('div', 'leer', 'Niemand sonst auf dem Kanal.'));
    l.forEach((n) => box.append(el('div', null, n)));
    box.classList.remove('hidden');
});

// Notruftaste: 1 Sekunde halten (gegen versehentliches Auslösen)
(() => {
    const b = $('btn-notruf');
    const balken = $('notruf-fortschritt');
    let start = null;
    let raf = null;
    const stop = () => { start = null; cancelAnimationFrame(raf); balken.style.width = '0'; };
    const lauf = () => {
        if (!start) return;
        const p = Math.min(1, (performance.now() - start) / 1000);
        balken.style.width = `${p * 100}%`;
        if (p >= 1) {
            stop();
            post('notruf');
            b.classList.add('gesendet');
            b.firstChild.textContent = 'Notruf gesendet';
            setTimeout(() => { b.classList.remove('gesendet'); b.firstChild.textContent = 'Notruftaste'; }, 4000);
            return;
        }
        raf = requestAnimationFrame(lauf);
    };
    b.addEventListener('mousedown', () => { start = performance.now(); raf = requestAnimationFrame(lauf); });
    ['mouseup', 'mouseleave'].forEach((ev) => b.addEventListener(ev, stop));
})();

document.addEventListener('keydown', (e) => {
    if (!offen) return;
    if (e.key === 'Escape') post('schliessen');
});

// ---------------------------------------------------------------------------
// Nachrichten vom Spiel
// ---------------------------------------------------------------------------

// Kanal aus Empfangs-/Sendemeldungen übernehmen (auch wenn das Gerät nie geöffnet war)
function kanalAus(m) {
    if (!daten) daten = { geschuetzt: m.geschuetzt || 10, kanaele: [], max: 999.99 };
    if (m.kanal !== undefined) zustand.kanal = m.kanal;
}

function rauschPegel(p) {
    const laut = (zustand.lautstaerke ?? 60) / 100;
    if (p <= 0.01) { rauschen.pause(); return; }
    rauschen.volume = Math.min(1, p * laut * 0.6);
    if (rauschen.paused) rauschen.play().catch(() => {});
}

window.addEventListener('message', (e) => {
    const m = e.data || {};
    switch (m.aktion) {
        case 'oeffnen':
            daten = m.daten;
            zustand = m.daten.zustand || zustand;
            offen = true;
            $('laut').value = zustand.lautstaerke;
            $('laut-wert').textContent = zustand.lautstaerke;
            $('btn-notruf').classList.toggle('hidden', !daten.notruf);
            akkuZeigen(daten.akku, false);
            schnellwahl();
            statusTasten();
            $('geraet').classList.remove('hidden');
            zeichnen();
            break;
        case 'schliessen':
            offen = false;
            $('geraet').classList.add('hidden');
            $('teilnehmer').classList.add('hidden');
            mini();
            break;
        case 'zustand':
            zustand = m.zustand;
            zeichnen();
            break;
        case 'akku':
            akkuZeigen(m.akku, m.laden);
            break;
        case 'rx':
            rxNamen = m.namen || [];
            kanalAus(m);
            zeichnen();
            break;
        case 'tx':
            tx = !!m.an;
            kanalAus(m);
            zeichnen();
            break;
        case 'keinNetz':
            keinNetzBis = Date.now() + 2500;
            keinnetz.currentTime = 0;
            keinnetz.volume = 0.5;
            keinnetz.play().catch(() => {});
            zeichnen();
            setTimeout(mini, 2600);
            break;
        case 'rauschen':
            rauschPegel(m.pegel || 0);
            break;
        case 'rauschschwanz':
            if (!rauschen.paused) break;
            rauschen.volume = 0.25 * ((zustand.lautstaerke ?? 60) / 100);
            rauschen.play().catch(() => {});
            setTimeout(() => rauschen.pause(), 180);
            break;
        default:
    }
});
