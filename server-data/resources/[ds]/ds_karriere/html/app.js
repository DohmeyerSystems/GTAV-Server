// Karriere-Tablet: nur textContent, keine HTML-Strings aus Spieldaten.
const resource = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_karriere';
const $ = (id) => document.getElementById(id);
let state = { data: null, tab: 'stellen', open: false, titel: { stellen: 'Stellenmarkt', laufbahn: 'Meine Laufbahn', personal: 'Team & Personal' } };
const FEHLER = 'Das hat nicht geklappt. Versuch es gleich noch einmal.';

async function call(name, data) {
    try {
        const r = await fetch(`https://${resource}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(data || {}) });
        const res = (await r.json()) || {};
        return [res.ok || null, res.res];
    } catch (e) {
        return [null, null];
    }
}

function el(tag, cls, text) {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined && text !== null) e.textContent = text;
    return e;
}

function btn(text, cls, fn) {
    const b = el('button', cls || 'btn', text);
    b.addEventListener('click', fn);
    return b;
}

function toast(text, kind) {
    if (!text) return;
    const t = el('div', 'toast ' + (kind || ''), text);
    t.setAttribute('role', kind === 'bad' ? 'alert' : 'status');
    // Fehler bleiben länger stehen und lassen sich wegklicken
    if (kind === 'bad') t.addEventListener('click', () => t.remove());
    $('toasts').appendChild(t);
    setTimeout(() => t.remove(), kind === 'bad' ? 12000 : 4000);
}

function result([ok, msg]) {
    toast(msg || (ok ? 'Erledigt.' : FEHLER), ok ? 'good' : 'bad');
    return ok;
}

// Unumkehrbares braucht einen zweiten Klick innerhalb von 3 s
let scharf = null;
function zweiterKlick(b, frage) {
    if (scharf && scharf.b === b) { clearTimeout(scharf.t); scharf = null; return true; }
    if (scharf) { scharf.b.textContent = scharf.text; scharf.b.classList.remove('armed'); clearTimeout(scharf.t); }
    const text = b.textContent;
    b.textContent = frage;
    b.classList.add('armed');
    scharf = { b, text, t: setTimeout(() => { b.textContent = text; b.classList.remove('armed'); scharf = null; }, 3000) };
    return false;
}

const ICON = {
    theorie: '<path d="M4 5.5A2.5 2.5 0 0 1 6.5 3H20v15H6.5A2.5 2.5 0 0 0 4 20.5z"/><path d="M4 20.5A2.5 2.5 0 0 0 6.5 23H20v-5"/><path d="M8 8h8M8 12h5"/>',
    praxis: '<path d="M14.7 6.3a4 4 0 0 0-5.4 5.4L3 18l3 3 6.3-6.3a4 4 0 0 0 5.4-5.4l-2.6 2.6-2.4-.6-.6-2.4z"/>',
};
function pruef(art, text) {
    const d = el('div', 'pruef');
    const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    svg.setAttribute('viewBox', '0 0 24 24');
    svg.innerHTML = ICON[art];
    d.append(svg, el('span', '', text));
    return d;
}

// ---------------------------------------------------------------- Dialog
function modal(title, body, actions) {
    $('modal-title').textContent = title;
    $('modal-body').replaceChildren(...(Array.isArray(body) ? body : [body]));
    $('modal-actions').replaceChildren(btn('Abbrechen', 'btn', closeModal), ...actions);
    $('modal').classList.remove('hidden');
}
function closeModal() { $('modal').classList.add('hidden'); }

function textDialog(title, hint, placeholder, onOk, okText) {
    const ta = el('textarea');
    ta.rows = 6;
    ta.maxLength = 1500;
    ta.placeholder = placeholder || '';
    modal(title, [el('p', 'hint', hint), ta], [btn(okText || 'Senden', 'primary small', async () => {
        if (await onOk(ta.value.trim())) closeModal();
    })]);
    setTimeout(() => ta.focus(), 50);
}

// ---------------------------------------------------------------- Stellenmarkt
const STATUS = { offen: ['Eingegangen', 'warn'], gespraech: ['Gespräch', 'good'], angenommen: ['Zusage', 'good'], abgelehnt: ['Absage', 'bad'], zurueckgezogen: ['Zurückgezogen', ''] };

function renderStellen(preselect) {
    const d = state.data;
    const grid = $('stellen');
    grid.replaceChildren();
    d.stellen.forEach((s) => {
        const card = el('div', 'job');
        card.append(el('div', 't', s.label), el('div', 'b', s.beruf), el('div', 'd', s.text));
        const row = el('div', 'row');
        row.append(el('span', 'tag ' + (s.offen ? 'good' : 'bad'), s.offen ? 'Bewerbungen offen' : 'Keine Stellen frei'));
        if (s.meinJob) row.append(el('span', 'tag', 'Dein Arbeitgeber'));
        else row.append(btn('Bewerben', 'btn', () => bewerben(s)));
        row.lastChild.disabled = !s.offen;
        card.append(row);
        grid.append(card);
        if (preselect && preselect === s.job && s.offen && !s.meinJob) setTimeout(() => bewerben(s), 300);
    });

    const list = $('meine-bewerbungen');
    list.replaceChildren();
    if (!d.bewerbungen.length) list.append(el('div', 'empty', 'Noch keine Bewerbungen.'));
    d.bewerbungen.forEach((b) => {
        const it = el('div', 'item');
        const left = el('div');
        left.append(el('div', 'n', b.label), el('div', 'm', `${b.datum}${b.antwort ? ' · ' + b.antwort : ''}`));
        const acts = el('div', 'acts');
        const st = STATUS[b.status] || [b.status, ''];
        acts.append(el('span', 'tag ' + st[1], st[0]));
        if (b.status === 'offen' || b.status === 'gespraech') {
            const z = btn('Zurückziehen', 'btn bad', async () => {
                if (!zweiterKlick(z, 'Wirklich zurückziehen?')) return;
                result(await call('zurueckziehen', { id: b.id }));
                refresh();
            });
            acts.append(z);
        }
        it.append(left, acts);
        list.append(it);
    });
}

function bewerben(s) {
    textDialog(`Bewerbung: ${s.label}`, `Schreib ein kurzes Anschreiben: Wer bist du, warum ${s.beruf}, wann bist du erreichbar? Deine Telefonnummer wird automatisch mitgeschickt.`,
        'Sehr geehrte Damen und Herren, …', async (text) => {
            const ok = result(await call('bewerben', { job: s.job, text }));
            if (ok) refresh();
            return ok;
        }, 'Bewerbung abschicken');
}

// ---------------------------------------------------------------- Laufbahn
function reqRow(r) {
    const row = el('div', 'req');
    const bar = el('div', 'bar' + (r.ok ? ' ok' : ''));
    const fill = el('span');
    bar.append(fill);
    requestAnimationFrame(() => setTimeout(() => { fill.style.width = Math.min(100, (r.ist / r.soll) * 100) + '%'; }, 60));
    row.append(el('div', '', r.label), bar, el('div', 'v', `${r.ist} / ${r.soll}`));
    return row;
}

function renderLaufbahn() {
    const lb = state.data.laufbahn;
    $('nav-laufbahn').classList.toggle('hidden', !lb);
    if (!lb) return;
    state.titel.laufbahn = lb.label;
    if (state.tab === 'laufbahn') $('tab-title').textContent = lb.label;
    $('lb-sub').textContent = `Aktuell: ${lb.rangName} · ${lb.stunden} Dienststunden${lb.dienstImTablet ? (lb.imDienst ? ' · im Dienst' : ' · nicht im Dienst') : ''}`;
    $('lb-dienst').replaceChildren();
    if (lb.dienstImTablet) {
        const d = btn(lb.imDienst ? 'Dienst beenden' : 'Dienst beginnen', 'btn', async () => {
            if (lb.imDienst && !zweiterKlick(d, 'Dienst wirklich beenden?')) return;
            result(await call('dienst'));
            refresh();
        });
        $('lb-dienst').append(d);
    }

    const ladder = $('lb-ladder');
    ladder.replaceChildren();
    (lb.leiter || []).forEach((name, i) => {
        const s = el('div', 'step' + (i < lb.rang ? ' done' : i === lb.rang ? ' now' : ''));
        s.append(el('small', '', i < lb.rang ? 'geschafft' : i === lb.rang ? 'aktuell' : `Stufe ${i}`), document.createTextNode(name));
        ladder.append(s);
    });

    const next = $('lb-next');
    next.replaceChildren();
    if (lb.max) {
        next.append(el('div', 'n', 'Höchste Stufe erreicht.'));
    } else if (lb.nurChef) {
        next.append(el('div', '', `${lb.zielName}: Diesen Rang vergibt nur die Firmenleitung.`));
    } else {
        next.append(el('div', 'n', `Nächster Schritt: ${lb.zielName}`));
        lb.anforderungen.forEach((r) => next.append(reqRow(r)));
        if (lb.theorie) {
            const row = el('div', 'row');
            row.append(pruef('theorie', lb.theorie.label));
            if (lb.theorie.bestanden) row.append(el('span', 'tag good', `bestanden am ${lb.theorie.bestanden}`));
            else {
                const b = btn(lb.cooldown > 0 ? `Neuer Versuch in ${Math.ceil(lb.cooldown / 60)} Min.` : 'Prüfung ablegen', 'primary small', startTheorie);
                b.disabled = !lb.basisErfuellt || lb.cooldown > 0;
                row.append(b);
            }
            next.append(row);
        }
        if (lb.praxis) {
            const row = el('div', 'row');
            row.append(pruef('praxis', 'Praktische Prüfung'));
            row.append(lb.praxis.bestanden ? el('span', 'tag good', `bestanden am ${lb.praxis.bestanden} (${lb.praxis.pruefer})`)
                : el('span', 'tag warn', `abgenommen von ${lb.praxis.prueferRang} oder höher`));
            next.append(row);
        }
        next.append(el('p', 'hint', lb.mitPruefung
            ? 'Sind alle Punkte erfüllt, wirst du automatisch befördert. Für die Praxis meldest du dich bei einem Prüfer – er trägt das Ergebnis im Tablet ein.'
            : (lb.befoerderbar ? 'Alle Anforderungen erfüllt – die Firmenleitung kann dich jetzt befördern.' : 'Sammle Erfahrung im Dienst. Danach kann dich die Firmenleitung befördern.')));
    }

    const z = $('lb-zeugnisse');
    z.replaceChildren();
    if (!lb.zeugnisse.length) z.append(el('div', 'empty', 'Noch keine Prüfungen abgelegt.'));
    lb.zeugnisse.forEach((x) => {
        const it = el('div', 'item');
        const left = el('div');
        left.append(el('div', 'n', x.rang), el('div', 'm', [x.theorie && `Theorie: ${x.theorie}`, x.praxis && `Praxis: ${x.praxis} (${x.pruefer})`].filter(Boolean).join(' · ')));
        it.append(left, el('span', 'tag good', 'bestanden'));
        z.append(it);
    });
}

async function startTheorie() {
    const [ok, exam] = await call('theorieStart');
    if (!ok) return toast(exam || 'Die Prüfung konnte nicht gestartet werden. Versuch es gleich noch einmal.', 'bad');
    const answers = {};
    const body = [el('p', 'hint', `${exam.fragen.length} Fragen, mindestens ${exam.required} richtig.`)];
    exam.fragen.forEach((q, i) => {
        const box = el('div', 'q');
        box.append(el('div', 'f', `${i + 1}. ${q.frage}`));
        q.optionen.forEach((o) => {
            const opt = el('button', 'opt', o.text);
            opt.setAttribute('aria-pressed', 'false');
            opt.addEventListener('click', () => {
                answers[q.id] = o.wert;
                box.querySelectorAll('.opt').forEach((x) => { x.classList.remove('sel'); x.setAttribute('aria-pressed', 'false'); });
                opt.classList.add('sel');
                opt.setAttribute('aria-pressed', 'true');
            });
            box.append(opt);
        });
        body.push(box);
    });
    modal(exam.label, body, [btn('Prüfung abgeben', 'primary small', async () => {
        if (Object.keys(answers).length < exam.fragen.length) return toast('Bitte alle Fragen beantworten.', 'bad');
        const [done, res] = await call('theorieAbgeben', { antworten: answers });
        closeModal();
        if (!done) return toast('Die Antworten kamen nicht an – die Prüfung wurde abgebrochen. Starte sie neu.', 'bad');
        toast(res.bestanden ? `Bestanden! ${res.richtig}/${res.gesamt} richtig.` : `Nicht bestanden: ${res.richtig}/${res.gesamt} (nötig ${res.required}).`, res.bestanden ? 'good' : 'bad');
        refresh();
    })]);
}

// ---------------------------------------------------------------- Personal
async function renderPersonal() {
    const [p] = await call('personal');
    $('nav-personal').classList.toggle('hidden', !p);
    if (!p || state.tab !== 'personal') return;
    state.titel.personal = `${p.label} – Team`;
    $('tab-title').textContent = state.titel.personal;
    $('ps-bewerbungen-wrap').classList.toggle('hidden', !p.personal);
    $('ps-stelle-wrap').classList.toggle('hidden', !p.personal);

    if (p.personal) {
        const list = $('ps-bewerbungen');
        list.replaceChildren();
        if (!p.bewerbungen.length) list.append(el('div', 'empty', 'Keine offenen Bewerbungen.'));
        p.bewerbungen.forEach((b) => {
            const it = el('div', 'item');
            const left = el('div');
            left.append(el('div', 'n', `${b.name} · Tel. ${b.telefon || '–'}`), el('div', 'm', `${b.datum}${b.status === 'gespraech' ? ' · zum Gespräch eingeladen' : ''}\n${b.text}`));
            const acts = el('div', 'acts');
            const answer = (aktion, title, hint, okText) => textDialog(title, hint, '', async (text) => {
                const ok = result(await call('bewerbungAntwort', { id: b.id, aktion, text }));
                if (ok) renderPersonal();
                return ok;
            }, okText);
            acts.append(
                btn('Zum Gespräch', 'btn', () => answer('gespraech', 'Einladung zum Gespräch', 'Wann und wo? Geht per Handy-Mail raus.', 'Einladen')),
                btn('Einstellen', 'btn good', () => answer('einstellen', `${b.name} einstellen`, 'Optional: Nachricht zum Start (wann, wo melden).', 'Einstellen')),
                btn('Absagen', 'btn bad', () => answer('ablehnen', 'Absage', 'Optional: kurze Begründung.', 'Absage senden')),
            );
            it.append(left, acts);
            list.append(it);
        });
        $('ps-stelle').value = p.stelle.text || '';
        $('ps-offen').checked = !!p.stelle.offen;
    }

    const ma = $('ps-mitarbeiter');
    ma.replaceChildren();
    p.mitarbeiter.forEach((m) => {
        const it = el('div', 'item');
        const left = el('div');
        const f = m.fortschritt;
        let info = `${m.rangName}${m.online ? ' · online' : ''}`;
        if (f && !f.max && !f.nurChef) {
            const req = f.anforderungen.map((r) => `${r.label} ${r.ist}/${r.soll}`).join(' · ');
            const exams = [f.theorie && `Theorie ${f.theorie.bestanden ? 'bestanden' : 'offen'}`, f.praxis && `Praxis ${f.praxis.bestanden ? 'bestanden' : 'offen'}`].filter(Boolean).join(' · ');
            info += `\nNächster Rang ${f.zielName}: ${req}${exams ? ' · ' + exams : ''}`;
        }
        left.append(el('div', 'n', m.name + (m.ich ? ' (du)' : '')), el('div', 'm', info));
        const acts = el('div', 'acts');
        if (m.praxisAbnehmen) {
            acts.append(btn('Praxisprüfung bewerten', 'btn', () => {
                const ta = el('textarea');
                ta.rows = 3;
                ta.placeholder = 'Bemerkung (z. B. was gut/schlecht lief)';
                const send = async (bestanden) => {
                    const ok = result(await call('praxis', { citizenid: m.citizenid, bestanden, bemerkung: ta.value.trim() }));
                    if (ok) { closeModal(); renderPersonal(); }
                };
                modal(`Praktische Prüfung: ${m.name}`, [el('p', 'hint', `Prüfung zu ${f.zielName}. Bewerte erst, wenn du die Aufgaben vor Ort abgenommen hast.`), ta],
                    [btn('Nicht bestanden', 'btn bad', () => send(false)), btn('Bestanden', 'primary small', () => send(true))]);
            }));
        }
        if (m.befoerdern) {
            const b = btn(`Befördern zu ${f.zielName}`, 'btn good', async () => {
                if (!zweiterKlick(b, `${m.name} wirklich befördern?`)) return;
                if (result(await call('befoerdern', { citizenid: m.citizenid }))) renderPersonal();
            });
            acts.append(b);
        }
        it.append(left, acts);
        ma.append(it);
    });
}

$('ps-stelle-save').addEventListener('click', async () => {
    result(await call('stelle', { text: $('ps-stelle').value.trim(), offen: $('ps-offen').checked }));
});

// ---------------------------------------------------------------- Allgemein
function setTab(tab) {
    state.tab = tab;
    document.querySelectorAll('.nav-item').forEach((b) => b.classList.toggle('active', b.dataset.tab === tab));
    ['stellen', 'laufbahn', 'personal'].forEach((t) => $('tab-' + t).classList.toggle('hidden', t !== tab));
    $('tab-title').textContent = state.titel[tab];
    if (tab === 'personal') renderPersonal();
}

function render(preselect) {
    const d = state.data;
    $('me').replaceChildren(el('b', '', d.name),
        document.createTextNode(d.laufbahn ? `${d.laufbahn.rangName} · ${d.laufbahn.label}` : 'Ohne Ausbildungsberuf'));
    renderStellen(preselect);
    renderLaufbahn();
    renderPersonal();
}

async function refresh() {
    const [d] = await call('daten');
    if (d) { state.data = d; render(); }
}

window.addEventListener('message', (e) => {
    const m = e.data || {};
    if (m.action === 'open') {
        state.open = true;
        state.data = m.data;
        $('app').classList.remove('hidden');
        render(m.job);
        setTab(m.tab || (m.data.laufbahn ? 'laufbahn' : 'stellen'));
    } else if (m.action === 'close') {
        state.open = false;
        $('app').classList.add('hidden');
    }
});

document.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape' || !state.open) return;
    if (!$('modal').classList.contains('hidden')) return closeModal();
    state.open = false;
    $('app').classList.add('hidden');
    call('close');
});
$('btn-close').addEventListener('click', () => { state.open = false; $('app').classList.add('hidden'); call('close'); });
document.querySelectorAll('.nav-item').forEach((b) => b.addEventListener('click', () => setTab(b.dataset.tab)));
