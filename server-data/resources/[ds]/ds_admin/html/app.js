'use strict';

// Sicherheit: Alle Daten von Spielern (Namen, Gründe, Texte) ausschließlich über textContent
// einsetzen – niemals innerHTML. Der Server prüft jede Aktion erneut gegen die Rangstufe.

const RESOURCE = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_admin';
const FEHLER = 'Das hat nicht geklappt. Versuch es gleich noch einmal.';
const TABS = [
    ['dashboard', 'Übersicht'], ['spieler', 'Spieler'], ['charaktere', 'Charaktersuche'], ['reports', 'Tickets'],
    ['fahrzeuge', 'Fahrzeuge'], ['welt', 'Welt & Server'], ['wirtschaft', 'Wirtschaft'], ['sanktionen', 'Sanktionen'],
    ['gangs', 'Gangs'], ['logs', 'Logs'], ['werkzeuge', 'Werkzeuge'], ['einstellungen', 'Einstellungen'],
];
const LICENCES = [['id', 'Personalausweis'], ['driver', 'Führerschein'], ['weapon', 'Waffenschein']];
const LEVEL_NAMES = { 1: 'Support', 2: 'Moderator', 3: 'Admin' };

let state = null;          // Daten vom Öffnen (Rechte, Jobs, Items …)
let currentTab = 'dashboard';
let players = [];
let selectedPlayer = null; // Server-ID
let selectedChar = null;   // Bürger-ID
let sanctions = {};
let sanctionSub = 'bans';
let logData = { entries: [], categories: [] };
let playerTimer = null;

const $ = (id) => document.getElementById(id);
const asArray = (value) => (Array.isArray(value) ? value : Object.values(value || {}));

function el(tag, className, text) {
    const node = document.createElement(tag);
    if (className) node.className = className;
    if (text !== undefined && text !== null) node.textContent = String(text);
    return node;
}

function button(text, className, onClick, perm) {
    const b = el('button', 'btn ' + (className || ''), text);
    b.type = 'button';
    if (perm && !can(perm)) b.disabled = true;
    b.addEventListener('click', (e) => { e.stopPropagation(); onClick(); });
    return b;
}

function tag(text, kind) { return el('span', 'tag ' + (kind || ''), text); }

async function post(name, data = {}) {
    try {
        const res = await fetch(`https://${RESOURCE}/${name}`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json; charset=UTF-8' },
            body: JSON.stringify(data),
        });
        return await res.json();
    } catch (e) {
        return null;
    }
}

const fetchData = (name, arg) => post('fetch', { name, arg });
const can = (action) => !!(state && state.permissions && state.permissions[action]);

function money(value) { return '$ ' + Math.round(Number(value || 0)).toLocaleString('de-DE'); }

function duration(seconds) {
    const d = Math.floor(seconds / 86400), h = Math.floor((seconds % 86400) / 3600), m = Math.floor((seconds % 3600) / 60);
    return (d ? d + ' T ' : '') + h + ' Std ' + m + ' Min';
}

function fillDetails(target, rows) {
    target.replaceChildren();
    for (const [label, value, cls] of rows) {
        target.appendChild(el('dt', null, label));
        target.appendChild(el('dd', cls || null, value === undefined || value === null || value === '' ? '–' : value));
    }
}

function emptyInfo(target, text) { target.replaceChildren(el('div', 'empty', text)); }

function toast(message, kind) {
    if (!message) return;
    const bad = kind === 'error';
    const t = el('div', 'toast ' + (bad ? 'bad' : kind === 'success' ? 'good' : ''), message);
    t.setAttribute('role', bad ? 'alert' : 'status');
    // Fehler bleiben länger stehen und lassen sich wegklicken
    if (bad) t.addEventListener('click', () => t.remove());
    $('toasts').appendChild(t);
    setTimeout(() => t.remove(), bad ? 12000 : 3500);
}

// Gezeichnete Symbole für Icon-Knöpfe (statisch, keine Spielerdaten)
const ICONS = {
    hin: '<path d="M5 12h14M13 6l6 6-6 6"/>',
    holen: '<path d="M19 12H5M11 6l-6 6 6 6"/>',
    revive: '<path d="M3 12h4l2-5 4 10 2-5h6"/>',
    heal: '<path d="M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z"/>',
    message: '<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M3 7l9 6 9-6"/>',
};

// ---------------------------------------------------------------------------
// Dialog: prompt({ title, text, fields, ok, danger }) -> Werte oder null
// Felder: { name, label, type: text|number|textarea|select|checkbox, options, value, list, placeholder }
// ---------------------------------------------------------------------------

let modalResolve = null;

function closeModal(result) {
    $('modal').classList.add('hidden');
    if (modalResolve) { modalResolve(result); modalResolve = null; }
}

function prompt(opts) {
    if (modalResolve) closeModal(null);
    $('modal-title').textContent = opts.title;
    $('modal-text').textContent = opts.text || '';
    $('modal-text').classList.toggle('hidden', !opts.text);
    $('modal-ok').textContent = opts.ok || 'OK';
    $('modal-ok').className = 'btn ' + (opts.danger ? 'danger solid' : 'primary');
    $('modal-form').classList.toggle('danger', !!opts.danger);

    const box = $('modal-fields');
    box.replaceChildren();
    const inputs = {};
    for (const f of opts.fields || []) {
        if (f.type === 'checkbox') {
            const label = el('label', 'toggle');
            const input = el('input');
            input.type = 'checkbox';
            input.checked = !!f.value;
            label.append(input, document.createTextNode(' ' + f.label));
            box.appendChild(label);
            inputs[f.name] = input;
            continue;
        }
        const label = el('label', 'field', f.label);
        let input;
        if (f.type === 'select') {
            input = el('select');
        } else if (f.type === 'textarea') {
            input = el('textarea');
            input.rows = 3;
            input.maxLength = f.max || 250;
        } else {
            input = el('input', 'input');
            input.type = f.type || 'text';
            if (f.list) input.setAttribute('list', f.list);
            if (f.max) input.maxLength = f.max;
        }
        if (f.placeholder) input.placeholder = f.placeholder;
        label.appendChild(input);
        box.appendChild(label);
        inputs[f.name] = input;
    }

    const fillSelects = () => {
        const values = readValues();
        for (const f of opts.fields || []) {
            if (f.type !== 'select') continue;
            const input = inputs[f.name];
            const options = typeof f.options === 'function' ? f.options(values) : f.options;
            const previous = input.value;
            input.replaceChildren();
            for (const [value, text] of options || []) {
                const o = el('option', null, text);
                o.value = value;
                input.appendChild(o);
            }
            if ([...input.options].some((o) => o.value === previous)) input.value = previous;
        }
    };
    const readValues = () => {
        const values = {};
        for (const [name, input] of Object.entries(inputs)) values[name] = input.type === 'checkbox' ? input.checked : input.value;
        return values;
    };

    fillSelects();
    for (const f of opts.fields || []) {
        if (f.value !== undefined && f.type !== 'checkbox') inputs[f.name].value = f.value;
        if (f.type === 'select') inputs[f.name].addEventListener('change', fillSelects);
    }
    fillSelects();

    $('modal').classList.remove('hidden');
    const first = Object.values(inputs)[0];
    if (first) setTimeout(() => first.focus(), 30);

    return new Promise((resolve) => {
        modalResolve = (result) => resolve(result === true ? readValues() : null);
    });
}

// Der Bestätigungsknopf wiederholt die Frage ohne Fragezeichen („Inventar leeren?“ -> „Inventar leeren“)
async function confirmAction(title, text) {
    if (!state.settings.confirmDanger) return true;
    return (await prompt({ title, text, ok: title.replace(/\?$/, ''), danger: true })) !== null;
}

// Aktion ausführen, Rückmeldung zeigen, danach optional neu laden
async function act(name, args, after) {
    const res = await post('action', { name, args: args || {} });
    if (!res) return false;
    if (res.message) toast(res.message, res.ok ? 'success' : 'error');
    else if (!res.ok) toast(FEHLER, 'error');
    if (res.ok && after) after();
    return res.ok;
}

// ---------------------------------------------------------------------------
// Übersicht
// ---------------------------------------------------------------------------

function statCard(label, value, small) {
    const card = el('div', 'card stat');
    card.append(el('span', 'label', label), el('span', 'value' + (small ? ' small' : ''), value));
    return card;
}

function logItem(entry) {
    const item = el('div', 'list-item');
    const main = el('div', 'main');
    const title = el('div', 'title');
    title.append(tag(entry.label || entry.category, 'info'), el('span', null, entry.message));
    main.appendChild(title);
    const who = [entry.source && 'von ' + entry.source, entry.target && 'betrifft ' + entry.target].filter(Boolean).join(' · ');
    main.appendChild(el('div', 'meta', entry.time + (who ? ' · ' + who : '')));
    item.appendChild(main);
    return item;
}

async function loadDashboard() {
    const d = await fetchData('dashboard');
    if (!d) return;
    $('dash-sub').textContent = `Server läuft seit ${duration(d.uptime)}`;
    $('nav-online').textContent = d.online;
    setReportBadge(d.reports);

    const cards = $('dash-cards');
    cards.replaceChildren(
        statCard('Spieler online', `${d.online} / ${d.maxPlayers}`),
        statCard('Polizei / Rettung im Dienst', `${d.police} / ${d.ems}`),
        statCard('Offene Tickets', d.reports),
        statCard('Staatskasse', d.state === null || d.state === undefined ? '–' : money(d.state)),
    );
    fillDetails($('dash-status'), [
        ['Wartungsmodus', d.maintenance ? 'aktiv – nur Team kann verbinden' : 'aus', d.maintenance ? 'status-bad' : null],
        ['Whitelist', d.whitelist ? 'aktiv' : 'aus'],
        ['Charaktere gesamt', Number(d.chars || 0).toLocaleString('de-DE')],
        ['Bargeld im Umlauf', money(d.cash)],
        ['Bankguthaben gesamt', money(d.bank)],
        ['Spielerfahrzeuge', Number(d.vehicles || 0).toLocaleString('de-DE')],
    ]);
    const logs = $('dash-logs');
    const list = asArray(d.logs);
    if (!list.length) return emptyInfo(logs, 'Noch keine Ereignisse.');
    logs.replaceChildren(...list.map(logItem));
}

function setReportBadge(count) {
    const badge = $('nav-reports');
    badge.textContent = count;
    badge.classList.toggle('hidden', !count);
}

// ---------------------------------------------------------------------------
// Spieler
// ---------------------------------------------------------------------------

let profileTab = 'uebersicht';
let ticketStatus = '';
let selectedTicket = null;

async function loadPlayers() {
    const list = await fetchData('players');
    if (!list) return;
    players = asArray(list);
    $('nav-online').textContent = players.length;
    renderPlayerList();
    if (selectedPlayer !== null) {
        if (players.some((p) => p.id === selectedPlayer)) loadPlayerDetail(selectedPlayer, true);
        else { selectedPlayer = null; emptyInfo($('player-detail'), 'Spieler hat den Server verlassen.'); }
    }
}

function iconButton(icon, title, onClick, perm) {
    const b = el('button', 'icon-btn small');
    b.type = 'button';
    b.title = title;
    b.setAttribute('aria-label', title);
    b.innerHTML = `<svg viewBox="0 0 24 24">${ICONS[icon]}</svg>`;
    if (perm && !can(perm)) b.classList.add('hidden');
    b.addEventListener('click', (e) => { e.stopPropagation(); onClick(); });
    return b;
}

function renderPlayerList() {
    const filter = $('player-filter').value.trim().toLowerCase();
    const box = $('player-list');
    const shown = players.filter((p) => !filter || [p.id, p.name, p.char, p.job].join(' ').toLowerCase().includes(filter));
    if (!shown.length) return emptyInfo(box, 'Keine Spieler gefunden.');
    box.replaceChildren(...shown.map((p) => {
        const item = el('div', 'list-item clickable' + (p.id === selectedPlayer ? ' selected' : ''));
        item.appendChild(el('span', 'pid', p.id));
        const main = el('div', 'main');
        const title = el('div', 'title', p.char || p.name);
        if (p.team) title.appendChild(tag('Team', 'info'));
        if (p.dead) title.appendChild(tag('Bewusstlos', 'bad'));
        main.appendChild(title);
        main.appendChild(el('div', 'meta', `${p.name} · ${p.job || 'kein Charakter'}${p.onduty ? ' (im Dienst)' : ''} · ${p.ping} ms`));
        item.appendChild(main);
        // Schnellaktionen direkt in der Liste
        const quick = el('div', 'row-actions');
        const target = { target: Number(p.id) };
        quick.append(
            iconButton('hin', 'Zum Spieler', () => act('teleportTo', target), 'teleportTo'),
            iconButton('holen', 'Holen', () => act('bring', target, loadPlayers), 'bring'),
            p.dead ? iconButton('revive', 'Wiederbeleben', () => act('revive', target, loadPlayers), 'revive')
                : iconButton('heal', 'Heilen', () => act('heal', target), 'heal'),
            iconButton('message', 'Nachricht', () => promptMessage(p.id), 'message'),
        );
        item.appendChild(quick);
        item.addEventListener('click', () => { selectedPlayer = p.id; renderPlayerList(); loadPlayerDetail(p.id); });
        return item;
    }));
}

function actionGroup(title, buttons) {
    const wrap = el('div');
    wrap.appendChild(el('div', 'section-title', title));
    const grid = el('div', 'btn-grid');
    for (const b of buttons) if (b) grid.appendChild(b);
    wrap.appendChild(grid);
    return wrap;
}

function jobOptions(groups) {
    return asArray(groups).map((g) => [g.name, g.label]);
}

function gradeOptions(groups, name) {
    const g = asArray(groups).find((x) => x.name === name);
    return g ? asArray(g.grades).map((gr) => [String(gr.grade), `${gr.grade} – ${gr.name}`]) : [];
}

function banFields() {
    return [
        { name: 'reason', label: 'Grund', type: 'textarea', placeholder: 'z. B. RDM, Exploit …' },
        {
            name: 'hours', label: 'Dauer', type: 'select',
            options: asArray(state.banDurations).filter((d) => d.hours !== 0 || can('banPermanent')).map((d) => [String(d.hours), d.label]),
        },
    ];
}

// Dialoge, die an mehreren Stellen genutzt werden ---------------------------

async function promptMessage(id) {
    const v = await prompt({ title: 'Nachricht an Spieler', fields: [{ name: 'text', label: 'Text', type: 'textarea', max: 300 }], ok: 'Senden' });
    if (v) act('message', { target: id, text: v.text });
}

async function promptMoney(args, after, offline, name) {
    const v = await prompt({ title: offline ? 'Geld buchen (offline)' : 'Geld buchen', text: 'Positiver Betrag = gutschreiben, negativer = abziehen.', fields: [
        { name: 'kind', label: 'Konto', type: 'select', options: [['bank', 'Bank'], ['cash', 'Bargeld']] },
        { name: 'amount', label: 'Betrag', type: 'number', placeholder: 'z. B. 5000 oder -5000' },
        { name: 'reason', label: 'Grund (für die Kontoauszüge)', value: 'Team-Korrektur' },
    ], ok: 'Buchen' });
    if (!v) return;
    const amount = Number(v.amount);
    if (!amount) return toast('Gib einen Betrag ungleich 0 ein.', 'error');
    const konto = v.kind === 'bank' ? 'Bank' : 'Bargeld';
    const ok = await prompt({ title: amount > 0 ? 'Gutschrift bestätigen' : 'Abbuchung bestätigen',
        text: `${money(Math.abs(amount))} ${amount > 0 ? 'an' : 'von'} ${name || 'diesen Charakter'} (${konto}) ${amount > 0 ? 'gutschreiben' : 'abziehen'}.\nGrund: ${v.reason || '–'}`,
        ok: amount > 0 ? `${money(amount)} gutschreiben` : `${money(-amount)} abziehen`, danger: amount < 0 });
    if (ok) act(offline ? 'offlineMoney' : 'money', { ...args, kind: v.kind, amount, reason: v.reason }, after);
}

async function promptJob(id, current, after) {
    const v = await prompt({ title: 'Job setzen', fields: [
        { name: 'job', label: 'Job', type: 'select', options: jobOptions(state.jobs), value: current },
        { name: 'grade', label: 'Rang', type: 'select', options: (vals) => gradeOptions(state.jobs, vals.job) },
    ], ok: 'Setzen' });
    if (v) act('setJob', { target: id, job: v.job, grade: Number(v.grade) }, after);
}

async function promptNote(args, after) {
    const v = await prompt({ title: 'Team-Notiz', text: 'Nur für das Team sichtbar, bleibt am Account.', fields: [{ name: 'text', label: 'Notiz', type: 'textarea', max: 500 }], ok: 'Speichern' });
    if (v) act('noteAdd', { ...args, text: v.text }, after);
}

async function characterKill(citizenid, name, after) {
    const v = await prompt({
        title: 'Endgültiger Tod (Character Kill)',
        text: `Der Charakter „${name}“ wird endgültig gelöscht (Archiv: ds_charakterkills).\nZur Bestätigung die Bürger-ID ${citizenid} eintippen.`,
        fields: [
            { name: 'reason', label: 'Grund', type: 'textarea' },
            { name: 'confirm', label: 'Bürger-ID bestätigen', placeholder: citizenid },
        ],
        ok: 'Endgültig töten',
        danger: true,
    });
    if (v) act('characterKill', { citizenid, reason: v.reason, confirm: v.confirm.trim() }, after);
}

// Profil (online und offline gleich aufgebaut) -------------------------------

const PROFILE_TABS = [['uebersicht', 'Übersicht'], ['aktionen', 'Aktionen'], ['akte', 'Akte'], ['notizen', 'Notizen & Tickets'], ['logs', 'Logs']];

function simpleList(title, items, empty) {
    const card = el('div', 'card');
    card.appendChild(el('h2', null, title));
    if (!items.length) { card.appendChild(el('div', 'empty', empty || 'Keine.')); return card; }
    const box = el('div', 'list compact');
    box.append(...items);
    card.appendChild(box);
    return card;
}

function row(titleText, meta, right, extra) {
    const item = el('div', 'list-item');
    const main = el('div', 'main');
    const title = el('div', 'title', titleText);
    main.appendChild(title);
    if (extra) main.appendChild(el('div', 'reason', extra));
    if (meta) main.appendChild(el('div', 'meta', meta));
    item.appendChild(main);
    if (right) item.appendChild(typeof right === 'string' ? el('div', 'amount', right) : right);
    return item;
}

function playtimeText(p) {
    if (!p) return '–';
    const h = Math.floor((p.seconds || 0) / 3600), m = Math.floor(((p.seconds || 0) % 3600) / 60);
    return `${h} Std ${m} Min`;
}

function renderProfile(box, d, mode, reload) {
    const online = mode === 'online';
    const c = online ? d.character : d;
    const target = online ? { target: Number(d.id) } : null;
    const citizenid = c && c.citizenid;
    const name = c ? c.name : d.name;

    // Kopf + Schnellleiste
    const head = el('div', 'detail-head');
    const left = el('div');
    left.appendChild(el('h1', null, name));
    left.appendChild(el('div', 'meta', online
        ? `${d.name} · Server-ID ${d.id}${c ? ' · Bürger-ID ' + c.citizenid : ''}`
        : `${d.citizenid} · Account ${d.account}`));
    const tags = el('div', 'chips top-gap');
    if (online) {
        if (d.level > 0) tags.appendChild(tag(LEVEL_NAMES[d.level] || 'Team', 'info'));
        if (d.dead) tags.appendChild(tag('Bewusstlos', 'bad'));
        if (d.cuffed) tags.appendChild(tag('Gefesselt', 'warn'));
        if (d.frozen) tags.appendChild(tag('Eingefroren', 'warn'));
        if (d.jail > 0) tags.appendChild(tag(`In Haft (${d.jail} Min.)`, 'warn'));
        if (c && c.einreise) tags.appendChild(tag('In der Einreise', 'warn'));
        if (d.rental) tags.appendChild(tag(`Mietwagen ${d.rental.plate} (${Math.max(0, Math.ceil(d.rental.remaining / 60))} Min.)`, 'info'));
    } else {
        tags.appendChild(d.online ? tag('online [' + d.online + ']', 'good') : tag('offline'));
        if (d.banned) tags.appendChild(tag('Account gebannt', 'bad'));
    }
    if (asArray(d.warnings).length) tags.appendChild(tag(asArray(d.warnings).length + ' Verwarnung(en)', 'bad'));
    if (asArray(d.notes).length) tags.appendChild(tag(asArray(d.notes).length + ' Team-Notiz(en)', 'info'));
    const openTickets = asArray(d.tickets).filter((t) => t.status !== 'erledigt').length;
    if (openTickets) tags.appendChild(tag(openTickets + ' offene(s) Ticket(s)', 'warn'));
    left.appendChild(tags);
    head.appendChild(left);
    if (!online && d.online) head.appendChild(button('Online-Ansicht öffnen', '', () => { selectedPlayer = d.online; switchTab('spieler'); loadPlayerDetail(d.online); }));

    const quick = el('div', 'quick-bar');
    if (online) {
        quick.append(
            button('Zum Spieler', '', () => act('teleportTo', target), 'teleportTo'),
            button('Holen', '', () => act('bring', target, reload), 'bring'),
            d.dead ? button('Wiederbeleben', '', () => act('revive', target, reload), 'revive') : button('Heilen', '', () => act('heal', target, reload), 'heal'),
            button('Nachricht', '', () => promptMessage(d.id), 'message'),
        );
        if (c) quick.append(
            button('Geld buchen', '', () => promptMoney(target, reload, false, name), 'money'),
            button('Job setzen', '', () => promptJob(d.id, c.job.name, reload), 'setJob'),
        );
    } else {
        quick.append(button('Geld buchen', '', () => promptMoney({ citizenid }, reload, true, name), 'offlineMoney'));
    }
    quick.append(button('Notiz schreiben', '', () => promptNote(online ? target : { license: d.license }, reload), 'noteAdd'));
    if (citizenid) quick.append(button('Endgültiger Tod', 'danger', () => characterKill(citizenid, name, online ? loadPlayers : () => { selectedChar = null; emptyInfo(box, 'Charakter gelöscht.'); searchCharacters(); }), 'characterKill'));

    quick.querySelectorAll('button:disabled').forEach((b) => b.remove()); // Schnellleiste: nur, was man darf

    // Unterreiter
    const tabs = el('div', 'subtabs top-gap');
    const body = el('div', 'top-gap');
    for (const [key, labelText] of PROFILE_TABS) {
        const t = el('button', 'subtab' + (key === profileTab ? ' active' : ''), labelText);
        t.type = 'button';
        t.addEventListener('click', () => { profileTab = key; renderProfile(box, d, mode, reload); });
        tabs.appendChild(t);
    }

    if (profileTab === 'uebersicht') {
        const grid = el('div', 'grid-2');
        const info = el('div', 'card');
        info.appendChild(el('h2', null, 'Charakter'));
        const dl = el('dl', 'details');
        if (online) {
            fillDetails(dl, c ? [
                ['Geburtsdatum', c.birthdate], ['Telefon', c.phone], ['Bargeld', money(c.cash)], ['Bank', money(c.bank)],
                ['Job', `${c.job.label} – ${c.job.gradeName}${c.job.onduty ? ' (im Dienst)' : ''}`],
                ['Gang', c.gang.name === 'none' ? '–' : `${c.gang.label} – ${c.gang.gradeName}`],
                ['Hunger / Durst', `${c.hunger} % / ${c.thirst} %`], ['Gesundheit / Weste', `${d.health} / ${d.armor}`],
            ] : [['Status', 'Kein Charakter geladen (Auswahl/Einreise)']]);
        } else {
            fillDetails(dl, [
                ['Geburtsdatum', d.birthdate], ['Telefon', d.phone], ['Bargeld', money(d.cash)], ['Bank', money(d.bank)],
                ['Job', d.job], ['Gang', d.gang], ['Zuletzt online', d.lastSeen],
            ]);
        }
        info.appendChild(dl);
        if (c) {
            info.appendChild(el('div', 'section-title', online && can('licence') ? 'Lizenzen (klicken zum Umschalten)' : 'Lizenzen'));
            const chips = el('div', 'chips');
            for (const [key, labelText] of LICENCES) {
                const has = !!(c.licences && c.licences[key]);
                const chip = el('button', 'chip ' + (has ? 'yes' : 'no'), labelText);
                chip.type = 'button';
                chip.disabled = !online || !can('licence');
                chip.addEventListener('click', () => act('licence', { ...target, licence: key }, reload));
                chips.appendChild(chip);
            }
            info.appendChild(chips);
        }

        const acc = el('div', 'card');
        acc.appendChild(el('h2', null, 'Account'));
        const adl = el('dl', 'details');
        const rows = [
            ['Spielzeit gesamt', playtimeText(d.playtime)],
            ['Erstes Mal gesehen', d.playtime && d.playtime.first],
            ['Zuletzt online', d.playtime && d.playtime.last],
            ['Charaktere', asArray(d.characters).length],
        ];
        if (online) {
            rows.push(['Ping', d.ping + ' ms'], ['Routing-Bucket', d.bucket]);
            for (const [key, value] of Object.entries(d.identifiers || {})) if (value && key !== 'account') rows.push([key, value]);
        } else {
            rows.push(['License', d.license]);
        }
        fillDetails(adl, rows);
        acc.appendChild(adl);
        grid.append(info, acc);
        body.appendChild(grid);
    }

    if (profileTab === 'aktionen') {
        if (online) {
            body.appendChild(actionGroup('Bewegung', [
                button('Zum Spieler', '', () => act('teleportTo', target), 'teleportTo'),
                button('Holen', '', () => act('bring', target, reload), 'bring'),
                button('Zurückschicken', '', () => act('sendback', target, reload), d.backPositions > 0 ? 'sendback' : '__none'),
                button('Beobachten', '', () => act('spectate', target), 'spectate'),
                button(d.frozen ? 'Auftauen' : 'Einfrieren', '', () => act('freeze', target, reload), 'freeze'),
            ]));
            body.appendChild(actionGroup('Hilfe', [
                button('Wiederbeleben', '', () => act('revive', target, reload), 'revive'),
                button('Heilen', '', () => act('heal', target, reload), 'heal'),
                button('Entfesseln', '', () => act('uncuff', target, reload), d.cuffed ? 'uncuff' : '__none'),
                button('Nachricht', '', () => promptMessage(d.id), 'message'),
                c && c.einreise ? button('Einreise freigeben', '', () => act('approveEntry', target, reload), 'approveEntry') : null,
            ]));
            if (c) {
                body.appendChild(actionGroup('Verwaltung', [
                    button('Geld buchen', '', () => promptMoney(target, reload, false, name), 'money'),
                    button('Job setzen', '', () => promptJob(d.id, c.job.name, reload), 'setJob'),
                    button('Gang setzen', '', async () => {
                        const v = await prompt({ title: 'Gang setzen', fields: [
                            { name: 'gang', label: 'Gang', type: 'select', options: jobOptions(state.gangs), value: c.gang.name },
                            { name: 'grade', label: 'Rang', type: 'select', options: (vals) => gradeOptions(state.gangs, vals.gang) },
                        ], ok: 'Setzen' });
                        if (v) act('setGang', { ...target, gang: v.gang, grade: Number(v.grade) }, reload);
                    }, 'setGang'),
                    button(c.job.onduty ? 'Aus dem Dienst nehmen' : 'In den Dienst setzen', '', () => act('setDuty', target, reload), 'setDuty'),
                    button('Inventar öffnen', '', () => act('openInventory', target), 'openInventory'),
                    button('Item geben', '', async () => {
                        const v = await prompt({ title: 'Item geben', fields: [
                            { name: 'item', label: 'Item (Name)', list: 'item-list', placeholder: 'z. B. water' },
                            { name: 'count', label: 'Anzahl', type: 'number', value: '1' },
                        ], ok: 'Geben' });
                        if (v) act('giveItem', { ...target, item: v.item.trim(), count: Number(v.count) });
                    }, 'giveItem'),
                    button('Fahrzeug schenken', '', async () => {
                        const v = await prompt({ title: 'Fahrzeug schenken', text: 'Wird dauerhaft auf den Charakter zugelassen und in die Garage gestellt. Schlüssel kommt ins Inventar.', fields: [
                            { name: 'model', label: 'Modell', list: 'vehicle-list', placeholder: 'z. B. sultan' },
                        ], ok: 'Anlegen' });
                        if (v) act('giveVehicle', { ...target, model: v.model.trim() }, reload);
                    }, 'giveVehicle'),
                    button('Inventar leeren', 'danger', async () => {
                        if (await confirmAction('Inventar leeren?', 'Alle Items des Spielers werden gelöscht. Das kann nicht rückgängig gemacht werden.')) act('clearInventory', target);
                    }, 'clearInventory'),
                ]));
            }
        }
        body.appendChild(actionGroup('Sanktionen', [
            online ? button('Verwarnen', '', async () => {
                const v = await prompt({ title: 'Verwarnung', text: 'Der Spieler sieht die Verwarnung sofort. Sie wird gespeichert.', fields: [{ name: 'reason', label: 'Grund', type: 'textarea' }], ok: 'Verwarnen' });
                if (v) act('warn', { ...target, reason: v.reason }, reload);
            }, 'warn') : null,
            online ? button('Kicken', 'danger', async () => {
                const v = await prompt({ title: 'Spieler kicken', fields: [{ name: 'reason', label: 'Grund', type: 'textarea' }], ok: 'Kicken', danger: true });
                if (v) act('kick', { ...target, reason: v.reason }, loadPlayers);
            }, 'kick') : null,
            button('Bannen', 'danger', async () => {
                const v = await prompt({ title: online ? 'Spieler bannen' : 'Account bannen', text: online ? 'Gebannt werden License, Discord und IP des Accounts.' : 'Bannt die License dieses Accounts (alle Charaktere).', fields: banFields(), ok: 'Bannen', danger: true });
                if (v) act(online ? 'ban' : 'offlineBan', { ...(online ? target : { citizenid }), reason: v.reason, hours: Number(v.hours) }, online ? loadPlayers : reload);
            }, online ? 'ban' : 'offlineBan'),
            button('Auf die Whitelist', '', () => act('whitelistAdd', online ? target : { identifier: d.license, note: d.account }), 'whitelistAdd'),
            citizenid ? button('Endgültiger Tod', 'danger', () => characterKill(citizenid, name, online ? loadPlayers : reload), 'characterKill') : null,
        ]));
    }

    if (profileTab === 'akte') {
        const grid = el('div', 'grid-2');
        const bills = asArray(d.bills);
        const billTotal = bills.reduce((s, b) => s + Number(b.betrag || 0), 0);
        grid.appendChild(simpleList(`Offene Rechnungen${bills.length ? ' · ' + money(billTotal) : ''}`,
            bills.map((b) => row(b.grund, `${b.typ === 'bussgeld' ? 'Bußgeld' : 'Rechnung'} · ${b.job || '–'}`, money(b.betrag))), d.bills === undefined || d.bills === null ? 'ds_billing läuft nicht.' : 'Keine.'));
        grid.appendChild(simpleList('Strafregister (MDT)',
            asArray(d.record).map((r) => row(r.delikte || '–', `${r.datum} · ${r.beamter}${r.haft ? ` · ${r.haft} Min. Haft (${r.haft_status})` : ''}`, r.bussgeld ? money(r.bussgeld) : null)), 'Keine Einträge.'));
        grid.appendChild(simpleList('Verwarnungen', asArray(d.warnings).map((w) => row(w.grund, `${w.datum} · von ${w.von}`))));
        const states = { 0: 'unterwegs', 1: 'in Garage', 2: 'abgeschleppt' };
        grid.appendChild(simpleList('Fahrzeuge', asArray(d.vehicles).map((v) => row(`${String(v.plate).trim()} · ${v.vehicle}`, `${states[v.state] || v.state}${v.garage ? ' · ' + v.garage : ''}`))));
        grid.appendChild(simpleList('Charaktere des Accounts', asArray(d.characters).map((ch) => {
            const r = row(ch.name, `${ch.citizenid} · ${ch.job || '–'}${ch.lastSeen ? ' · zuletzt ' + ch.lastSeen : ''}`, ch.online ? tag('online', 'good') : null);
            if (can('offlineSearch')) {
                r.classList.add('clickable');
                r.addEventListener('click', () => openCharacter(ch.citizenid));
            }
            return r;
        })));
        body.appendChild(grid);
    }

    if (profileTab === 'notizen') {
        const grid = el('div', 'grid-2');
        const notes = simpleList('Team-Notizen', asArray(d.notes).map((n) => {
            const del = button('Löschen', 'small danger', async () => {
                if (await confirmAction('Notiz löschen?', n.text)) act('noteDelete', { id: n.id }, reload);
            }, 'noteDelete');
            return row(n.text, `${n.datum} · ${n.von}`, del);
        }), 'Noch keine Notizen.');
        const add = el('div', 'row top-gap');
        add.appendChild(button('Notiz hinzufügen', 'primary', () => promptNote(online ? target : { license: d.license }, reload), 'noteAdd'));
        notes.appendChild(add);
        const tickets = simpleList('Tickets dieses Charakters', asArray(d.tickets).map((t) => {
            const r = row(`#${t.id} · ${t.kategorie}`, `${t.datum} · ${t.status}${t.bearbeiter ? ' · ' + t.bearbeiter : ''}`, tag(t.status, t.status === 'erledigt' ? 'good' : 'warn'), t.text);
            r.classList.add('clickable');
            r.addEventListener('click', () => openTicket(t.id));
            return r;
        }), d.tickets === undefined || d.tickets === null ? 'ds_tablet läuft nicht.' : 'Keine Tickets.');
        grid.append(notes, tickets);
        body.appendChild(grid);
    }

    if (profileTab === 'logs') {
        const logs = asArray(d.logs);
        body.appendChild(online
            ? simpleList('Letzte Ereignisse zu diesem Spieler (seit Serverstart)', logs.map(logItem), 'Keine Einträge.')
            : el('div', 'empty', 'Logs gibt es nur für Spieler, die gerade online sind (vollständig im Discord-Kanal).'));
    }

    box.replaceChildren(head, quick, tabs, body);
}

async function loadPlayerDetail(id, keepScroll) {
    const d = await fetchData('player', id);
    const box = $('player-detail');
    if (!d) return emptyInfo(box, 'Spieler nicht gefunden.');
    if (selectedPlayer !== id) return;
    const scroll = box.scrollTop;
    renderProfile(box, d, 'online', () => loadPlayerDetail(id, true));
    if (keepScroll) box.scrollTop = scroll;
}

// ---------------------------------------------------------------------------
// Charaktersuche (offline)
// ---------------------------------------------------------------------------

async function searchCharacters() {
    const query = $('char-query').value.trim();
    const box = $('char-results');
    if (query.length < 2) return emptyInfo(box, 'Mindestens 2 Zeichen eingeben.');
    const list = asArray(await fetchData('offlineSearch', query));
    if (!list.length) return emptyInfo(box, 'Nichts gefunden.');
    box.replaceChildren(...list.map((r) => {
        const item = el('div', 'list-item clickable' + (r.citizenid === selectedChar ? ' selected' : ''));
        const main = el('div', 'main');
        const title = el('div', 'title', r.name);
        if (r.online) title.appendChild(tag('online [' + r.online + ']', 'good'));
        main.append(title, el('div', 'meta', `${r.citizenid} · ${r.account} · ${r.job || '–'}${r.lastSeen ? ' · zuletzt ' + r.lastSeen : ''}`));
        item.appendChild(main);
        item.addEventListener('click', () => { selectedChar = r.citizenid; searchCharacters(); loadCharDetail(r.citizenid); });
        return item;
    }));
}

async function loadCharDetail(citizenid) {
    const box = $('char-detail');
    const d = await fetchData('offlinePlayer', citizenid);
    if (!d) return emptyInfo(box, 'Charakter nicht gefunden.');
    renderProfile(box, d, 'offline', () => loadCharDetail(citizenid));
}

function openCharacter(citizenid) {
    switchTab('charaktere');
    $('char-query').value = citizenid;
    selectedChar = citizenid;
    searchCharacters();
    loadCharDetail(citizenid);
}

// ---------------------------------------------------------------------------
// Tickets
// ---------------------------------------------------------------------------

async function loadReports() {
    document.querySelectorAll('#ticket-tabs .subtab').forEach((b) => b.classList.toggle('active', b.dataset.status === ticketStatus));
    const statsMode = ticketStatus === 'stats';
    $('ticket-split').classList.toggle('hidden', statsMode);
    $('ticket-stats').classList.toggle('hidden', !statsMode);

    const data = await fetchData('tickets', { status: statsMode ? '' : ticketStatus, query: $('ticket-query').value.trim() });
    if (!data) return emptyInfo($('ticket-list'), 'ds_tablet läuft nicht.');
    const list = asArray(data.list);
    if (ticketStatus === '') setReportBadge(list.length);

    if (statsMode) {
        const stats = asArray(data.stats);
        if (!stats.length) return emptyInfo($('ticket-stats'), 'Noch keine erledigten Tickets.');
        $('ticket-stats').replaceChildren(...stats.map((s) => row(s.bearbeiter, `7 Tage: ${s.tage7 || 0} · 30 Tage: ${s.tage30 || 0} · Ø ${s.minuten ?? '–'} Min. bis erledigt`, `${s.gesamt} gesamt`)));
        return;
    }

    const box = $('ticket-list');
    if (!list.length) emptyInfo(box, 'Keine Tickets in dieser Ansicht.');
    else box.replaceChildren(...list.map((t) => {
        const item = el('div', 'list-item clickable' + (t.id === selectedTicket ? ' selected' : ''));
        const main = el('div', 'main');
        const title = el('div', 'title', `#${t.id} · ${t.spieler}`);
        title.appendChild(tag(t.status, t.status === 'offen' ? 'bad' : t.status === 'erledigt' ? 'good' : 'warn'));
        if (t.letzter === 'spieler' && t.status !== 'erledigt') title.appendChild(tag('neue Antwort', 'info'));
        main.append(title, el('div', 'meta', `${t.kategorie} · ${t.datum}${t.bearbeiter ? ' · ' + t.bearbeiter : ''}${t.source ? ' · online [' + t.source + ']' : ''}`), el('div', 'reason clamp', t.text));
        item.appendChild(main);
        item.addEventListener('click', () => { selectedTicket = t.id; loadReports(); loadTicket(t.id); });
        return item;
    }));
    if (selectedTicket) loadTicket(selectedTicket);
}

function openTicket(id) {
    ticketStatus = 'alle';
    selectedTicket = id;
    switchTab('reports');
}

async function loadTicket(id) {
    const box = $('ticket-detail');
    const t = await fetchData('ticket', id);
    if (!t) return emptyInfo(box, 'Ticket nicht gefunden.');
    if (selectedTicket !== id) return;
    const done = t.status === 'erledigt';
    const op = (name, extra) => act('ticket', { id, op: name, ...(extra || {}) }, () => { loadTicket(id); loadReports(); });

    const head = el('div', 'detail-head');
    const left = el('div');
    left.append(el('h1', null, `#${t.id} · ${t.kategorie}`), el('div', 'meta', `${t.spieler} · erstellt ${t.datum}${t.erledigt ? ' · erledigt ' + t.erledigt : ''}`));
    const tags = el('div', 'chips top-gap');
    tags.appendChild(tag(t.status, t.status === 'offen' ? 'bad' : done ? 'good' : 'warn'));
    if (t.bearbeiter) tags.appendChild(tag('Bearbeiter: ' + t.bearbeiter, 'info'));
    tags.appendChild(t.source ? tag('online [' + t.source + ']', 'good') : tag('offline'));
    left.appendChild(tags);
    head.appendChild(left);

    const actions = el('div', 'quick-bar');
    actions.append(...[
        done ? null : button('Übernehmen', '', () => op('uebernehmen')),
        t.source ? button('Zum Spieler', '', () => op('teleport')) : null,
        t.source ? button('Holen', '', () => op('holen')) : null,
        t.source ? button('Spieler öffnen', '', () => { selectedPlayer = t.source; profileTab = 'uebersicht'; switchTab('spieler'); loadPlayerDetail(t.source); }) : null,
        can('offlineSearch') ? button('Charakter öffnen', '', () => openCharacter(t.citizenid)) : null,
        done ? null : button('Ticket schließen', 'primary', async () => {
            if (await confirmAction('Ticket schließen?', 'Der Spieler wird benachrichtigt.')) op('erledigt');
        }),
    ].filter(Boolean));

    const thread = el('div', 'thread');
    const first = el('div', 'bubble spieler');
    first.append(el('span', 'who', `${t.spieler} · ${t.datum}`), document.createTextNode(t.text));
    thread.appendChild(first);
    for (const m of asArray(t.messages)) {
        const kind = Number(m.intern) === 1 ? 'intern' : m.autor_typ === 'team' ? 'team' : 'spieler';
        const bubble = el('div', 'bubble ' + kind);
        bubble.append(el('span', 'who', `${kind === 'intern' ? 'Intern · ' : ''}${m.autor} · ${m.datum}`), document.createTextNode(m.text));
        thread.appendChild(bubble);
    }

    const reply = el('div', 'thread-reply');
    const input = el('textarea');
    input.rows = 3;
    input.maxLength = 500;
    input.placeholder = done ? 'Ticket ist erledigt – nur interne Notizen möglich.' : 'Antwort an den Spieler oder interne Notiz …';
    const buttons = el('div', 'reply-buttons');
    if (!done) buttons.appendChild(button('Antworten', 'primary', () => { if (input.value.trim()) op('antworten', { text: input.value.trim() }); }));
    buttons.appendChild(button('Intern notieren', '', () => { if (input.value.trim()) op('notiz', { text: input.value.trim() }); }));
    reply.append(input, buttons);

    box.replaceChildren(head, actions, thread, reply);
    thread.scrollTop = thread.scrollHeight;
}

// ---------------------------------------------------------------------------
// Fahrzeuge
// ---------------------------------------------------------------------------

function setupVehicles() {
    $('veh-quick').replaceChildren(...asArray(state.quickVehicles).map((model) => {
        const chip = el('button', 'chip', model);
        chip.type = 'button';
        chip.addEventListener('click', () => act('vehicleSpawn', { model }));
        return chip;
    }));
    $('veh-cleanup').replaceChildren(...asArray(state.cleanupRadius).map((radius) => {
        const chip = el('button', 'chip', `${radius} m`);
        chip.type = 'button';
        chip.addEventListener('click', async () => {
            if (await confirmAction('Fahrzeuge aufräumen?', `Alle leeren Fahrzeuge im Umkreis von ${radius} m werden gelöscht.`)) act('vehicleCleanup', { radius });
        });
        return chip;
    }));
    const models = $('vehicle-list') || document.body.appendChild(Object.assign(el('datalist'), { id: 'vehicle-list' }));
    models.replaceChildren(...asArray(state.vehicles).map((m) => Object.assign(el('option'), { value: m })));
    $('veh-models').replaceChildren(...asArray(state.vehicles).map((m) => Object.assign(el('option'), { value: m })));
    const items = $('item-list') || document.body.appendChild(Object.assign(el('datalist'), { id: 'item-list' }));
    items.replaceChildren(...asArray(state.items).map((i) => Object.assign(el('option', null, i.label), { value: i.name })));
}

// ---------------------------------------------------------------------------
// Welt & Server
// ---------------------------------------------------------------------------

function switchRow(labelText, desc, checked, perm, onChange) {
    const row = el('div', 'switch-row');
    const text = el('div');
    text.appendChild(el('div', null, labelText));
    if (desc) text.appendChild(el('div', 'desc', desc));
    const sw = el('label', 'switch');
    const input = el('input');
    input.type = 'checkbox';
    input.checked = !!checked;
    input.disabled = !!perm && !can(perm);
    input.addEventListener('change', async () => {
        const ok = await onChange(input.checked);
        if (ok === false) input.checked = !input.checked;
    });
    sw.append(input, el('span'));
    row.append(text, sw);
    return row;
}

async function loadWorld() {
    const w = await fetchData('world');
    if (!w) return;
    $('world-sub').textContent = `Wetter: ${w.weather} · Uhrzeit: ${w.time}`;

    $('world-switches').replaceChildren(
        switchRow('Wartungsmodus', 'Nur das Team kann verbinden.', w.maintenance, 'maintenance', async (value) => {
            let kick = false;
            if (value) {
                const v = await prompt({ title: 'Wartungsmodus aktivieren', fields: [{ name: 'kick', label: 'Spieler ohne Teamrechte jetzt trennen', type: 'checkbox' }], ok: 'Aktivieren', danger: true });
                if (!v) return false;
                kick = v.kick;
            }
            return act('maintenance', { value, kick }, loadWorld);
        }),
        switchRow('Whitelist', 'Nur freigeschaltete Accounts können verbinden.', w.whitelist, 'whitelistToggle', (value) => act('whitelistToggle', { value })),
        switchRow('Einreise: Team-Freigabe', 'Nach der Befragung muss das Team freigeben.', w.entryApproval, 'entryApprovalToggle', (value) => act('entryApprovalToggle', { value })),
        switchRow('Kfz-Steuer', 'Wöchentlicher Einzug in die Staatskasse.', w.tax, 'taxToggle', (value) => act('taxToggle', { value })),
        switchRow('Stromausfall', 'Blackout in der ganzen Stadt.', w.blackout, 'blackout', (value) => act('blackout', { value })),
        switchRow('Zeit einfrieren', 'Uhrzeit bleibt stehen.', w.freezeTime, 'freezeTime', (value) => act('freezeTime', { value })),
    );

    $('weather-chips').replaceChildren(...asArray(state.weatherTypes).map((type) => {
        const chip = el('button', 'chip' + (type === w.weather ? ' active' : ''), type);
        chip.type = 'button';
        chip.addEventListener('click', () => act('weather', { weather: type }, loadWorld));
        return chip;
    }));
    $('time-quick').replaceChildren(...[[6, 'Morgen'], [12, 'Mittag'], [18, 'Abend'], [22, 'Nacht'], [0, 'Mitternacht']].map(([hour, label]) => {
        const chip = el('button', 'chip', `${String(hour).padStart(2, '0')}:00 ${label}`);
        chip.type = 'button';
        chip.addEventListener('click', () => act('time', { hour, minute: 0 }, loadWorld));
        return chip;
    }));
}

// ---------------------------------------------------------------------------
// Wirtschaft
// ---------------------------------------------------------------------------

async function loadEconomy() {
    const e = await fetchData('economy');
    if (!e) return;
    const stateAcc = asArray(e.accounts).find((a) => a.id === 'staat');
    $('eco-cards').replaceChildren(
        statCard('Geldmenge (Spieler)', money(Number(e.cash) + Number(e.bank))),
        statCard('davon Bargeld', money(e.cash)),
        statCard('Staatskasse', stateAcc ? money(stateAcc.amount) : '–'),
        statCard('Spielerfahrzeuge', Number(e.vehicles || 0).toLocaleString('de-DE')),
    );

    const accounts = asArray(e.accounts);
    const accBox = $('eco-accounts');
    if (!accounts.length) emptyInfo(accBox, 'Keine Konten.');
    else accBox.replaceChildren(...accounts.map((a) => {
        const item = el('div', 'list-item');
        const main = el('div', 'main');
        main.append(el('div', 'title', a.label), el('div', 'meta', a.id));
        item.append(main, el('div', 'amount', money(a.amount)));
        return item;
    }));

    const top = asArray(e.top);
    const topBox = $('eco-top');
    if (!top.length) emptyInfo(topBox, 'Keine Charaktere.');
    else topBox.replaceChildren(...top.map((t, i) => {
        const item = el('div', 'list-item clickable');
        item.appendChild(el('span', 'pid', i + 1));
        const main = el('div', 'main');
        main.append(el('div', 'title', t.name), el('div', 'meta', `${t.citizenid} · Bar ${money(t.cash)} · Bank ${money(t.bank)}`));
        item.append(main, el('div', 'amount', money(t.cash + t.bank)));
        if (can('offlineSearch')) item.addEventListener('click', () => openCharacter(t.citizenid));
        return item;
    }));

    if (e.tax) {
        fillDetails($('eco-tax'), [
            ['Status', e.tax.enabled ? 'aktiv' : 'aus'],
            ['Satz', `${(e.tax.rate * 100).toLocaleString('de-DE')} % vom Fahrzeugwert`],
            ['Zeitraum', `alle ${e.tax.intervalDays} Tage`],
            ['Mindeststeuer', money(e.tax.minimum)],
            ['Inaktive ausgenommen', `nach ${e.tax.inactiveDays} Tagen`],
        ]);
    } else fillDetails($('eco-tax'), [['Status', 'ds_steuern läuft nicht']]);

    const jobs = asArray(e.jobs).filter((j) => asArray(j.grades).some((g) => g.payment));
    $('eco-jobs').replaceChildren(...jobs.map((j) => {
        const pays = asArray(j.grades).map((g) => g.payment || 0);
        const item = el('div', 'list-item');
        const main = el('div', 'main');
        main.append(el('div', 'title', j.label), el('div', 'meta', `${asArray(j.grades).length} Ränge · ${j.type || 'zivil'}`));
        const range = Math.min(...pays) === Math.max(...pays) ? money(pays[0]) : `${money(Math.min(...pays))} – ${money(Math.max(...pays))}`;
        item.append(main, el('div', 'amount', range));
        return item;
    }));
}

// ---------------------------------------------------------------------------
// Gangs (ds_gangs)
// ---------------------------------------------------------------------------

const GANG_STATUS = { offen: ['In Prüfung', 'info'], angenommen: ['Genehmigt', 'good'], abgelehnt: ['Abgelehnt', 'bad'] };

function farbPunkt(hex) {
    const p = el('span');
    p.style.cssText = `display:inline-block;width:10px;height:10px;border-radius:50%;background:${/^#[0-9a-f]{6}$/i.test(hex || '') ? hex : '#888'}`;
    return p;
}

async function loadGangs() {
    const d = await fetchData('gangs');
    const antraege = asArray(d && d.antraege);
    const gangs = asArray(d && d.gangs);
    const offen = antraege.filter((a) => a.status === 'offen').length;
    $('nav-gangs').textContent = offen;
    $('nav-gangs').classList.toggle('hidden', !offen);

    const aBox = $('gang-antraege');
    if (!d) emptyInfo(aBox, 'ds_gangs läuft nicht.');
    else if (!antraege.length) emptyInfo(aBox, 'Keine Anträge.');
    else aBox.replaceChildren(...antraege.map((a) => {
        const item = el('div', 'list-item');
        const main = el('div', 'main');
        const title = el('div', 'title');
        const [st, kind] = GANG_STATUS[a.status] || [a.status, ''];
        title.append(farbPunkt(a.hex), document.createTextNode(`${a.label} [${a.kuerzel}]`), tag(st, kind));
        const datum = new Date(Number(a.zeit) * 1000).toLocaleString('de-DE', { dateStyle: 'short', timeStyle: 'short' });
        main.append(title, el('div', 'meta', `${a.antragsteller} (${a.citizenid}) · ${datum} · Farbe ${a.farbeLabel}${a.bearbeiter ? ' · bearbeitet von ' + a.bearbeiter : ''}`),
            el('div', 'reason', a.konzept));
        if (a.grund) main.appendChild(el('div', 'meta', 'Begründung: ' + a.grund));
        item.appendChild(main);
        if (a.status === 'offen') {
            const actions = el('div', 'actions');
            actions.append(
                button('Genehmigen', 'small', async () => {
                    const v = await prompt({ title: `„${a.label}“ genehmigen?`, text: 'Die Gang wird angelegt, der Antragsteller wird Boss und bekommt eine Mail.', fields: [
                        { name: 'grund', label: 'Hinweis an den Boss (optional)', type: 'textarea', max: 500 },
                    ], ok: 'Genehmigen' });
                    if (v) act('gangsManage', { id: a.id, annehmen: true, grund: v.grund }, loadGangs);
                }, 'gangsManage'),
                button('Ablehnen', 'small danger', async () => {
                    const v = await prompt({ title: `„${a.label}“ ablehnen?`, text: 'Der Grund geht per Mail an den Antragsteller.', fields: [
                        { name: 'grund', label: 'Grund', type: 'textarea', max: 500 },
                    ], ok: 'Ablehnen', danger: true });
                    if (v) act('gangsManage', { id: a.id, annehmen: false, grund: v.grund }, loadGangs);
                }, 'gangsManage'),
            );
            item.appendChild(actions);
        }
        return item;
    }));

    const gBox = $('gang-liste');
    if (!d) emptyInfo(gBox, '–');
    else if (!gangs.length) emptyInfo(gBox, 'Noch keine Gangs.');
    else gBox.replaceChildren(...gangs.map((g) => {
        const item = el('div', 'list-item');
        const main = el('div', 'main');
        const title = el('div', 'title');
        title.append(farbPunkt(g.hex), document.createTextNode(`${g.label} [${g.kuerzel}]`));
        if (!g.versteck) title.appendChild(tag('kein Versteck', 'warn'));
        main.append(title, el('div', 'meta', `Boss: ${g.boss || '–'} · ${g.mitglieder} Mitglieder (${g.online} online) · ${g.gebiete} Gebiet${g.gebiete === 1 ? "" : "e"} · Kasse ${money(g.bar)} bar / ${money(g.schwarz)} schwarz`));
        const actions = el('div', 'actions');
        actions.appendChild(button('Auflösen', 'small danger', async () => {
            const v = await prompt({ title: `„${g.label}“ auflösen?`, text: 'Alle Mitglieder fliegen raus, Gebiete, Tags, Lager und Kasse werden gelöscht. Das lässt sich nicht rückgängig machen.', ok: 'Auflösen', danger: true });
            if (v) act('gangDissolve', { name: g.name }, loadGangs);
        }, 'gangDissolve'));
        item.append(main, actions);
        return item;
    }));
}

// ---------------------------------------------------------------------------
// Sanktionen
// ---------------------------------------------------------------------------

async function loadSanctions() {
    sanctions = (await fetchData('sanctions')) || {};
    renderSanctions();
}

function renderSanctions() {
    document.querySelectorAll('#sanction-tabs .subtab').forEach((b) => b.classList.toggle('active', b.dataset.sub === sanctionSub));
    $('whitelist-add').classList.toggle('hidden', sanctionSub !== 'whitelist' || !can('whitelistAdd'));
    const filter = $('sanction-filter').value.trim().toLowerCase();
    const box = $('sanction-list');
    const match = (...parts) => !filter || parts.join(' ').toLowerCase().includes(filter);
    let items = [];

    if (sanctionSub === 'bans') {
        items = asArray(sanctions.bans).filter((b) => match(b.name, b.license, b.discord, b.reason, b.bannedby)).map((b) => {
            const item = el('div', 'list-item');
            const main = el('div', 'main');
            const title = el('div', 'title', b.name || 'Unbekannt');
            title.appendChild(b.permanent ? tag('permanent', 'bad') : b.expired ? tag('abgelaufen') : tag('bis ' + b.until_, 'warn'));
            main.append(title, el('div', 'reason', b.reason || '–'), el('div', 'meta', `von ${b.bannedby} · ${b.license || b.discord || '–'}`));
            item.appendChild(main);
            item.appendChild(button('Aufheben', 'small', async () => {
                if (await confirmAction('Bann aufheben?', `${b.name || 'Spieler'} kann danach wieder verbinden.`)) act('unban', { id: b.id }, loadSanctions);
            }, 'unban'));
            return item;
        });
    } else if (sanctionSub === 'warnings') {
        items = asArray(sanctions.warnings).filter((w) => match(w.spieler, w.citizenid, w.grund, w.von)).map((w) => {
            const item = el('div', 'list-item');
            const main = el('div', 'main');
            main.append(el('div', 'title', w.spieler), el('div', 'reason', w.grund), el('div', 'meta', `${w.datum} · von ${w.von}${w.citizenid ? ' · ' + w.citizenid : ''}`));
            item.appendChild(main);
            item.appendChild(button('Löschen', 'small danger', async () => {
                if (await confirmAction('Verwarnung löschen?', w.grund)) act('warningDelete', { id: w.id }, loadSanctions);
            }, 'warningDelete'));
            return item;
        });
    } else {
        items = asArray(sanctions.whitelist).filter((w) => match(w.identifier, w.note, w.added_by)).map((w) => {
            const item = el('div', 'list-item');
            const main = el('div', 'main');
            main.append(el('div', 'title', w.identifier), el('div', 'meta', `${w.note || '–'} · von ${w.added_by || '–'} · ${w.datum}`));
            item.appendChild(main);
            item.appendChild(button('Entfernen', 'small danger', async () => {
                if (await confirmAction('Von der Whitelist entfernen?', w.identifier)) act('whitelistRemove', { identifier: w.identifier }, loadSanctions);
            }, 'whitelistRemove'));
            return item;
        });
    }
    if (!items.length) return emptyInfo(box, 'Keine Einträge.');
    box.replaceChildren(...items);
}

// ---------------------------------------------------------------------------
// Logs
// ---------------------------------------------------------------------------

async function loadLogs() {
    const select = $('log-category');
    const data = await fetchData('logs', select.value || null);
    if (!data) return emptyInfo($('log-list'), 'ds_logs läuft nicht.');
    logData = { entries: asArray(data.entries), categories: asArray(data.categories) };
    if (select.options.length <= 1) {
        const current = select.value;
        select.replaceChildren(Object.assign(el('option', null, 'Alle Kategorien'), { value: '' }),
            ...logData.categories.map((c) => Object.assign(el('option', null, c.label), { value: c.name })));
        select.value = current;
    }
    renderLogs();
}

function renderLogs() {
    const filter = $('log-filter').value.trim().toLowerCase();
    const list = logData.entries.filter((e) => !filter || [e.message, e.source, e.target, e.label].join(' ').toLowerCase().includes(filter));
    if (!list.length) return emptyInfo($('log-list'), 'Keine Einträge.');
    $('log-list').replaceChildren(...list.map(logItem));
}

// ---------------------------------------------------------------------------
// Werkzeuge
// ---------------------------------------------------------------------------

const TOOLS = [
    ['noclip', 'Noclip', 'Frei fliegen, unsichtbar, ohne Kollision.'],
    ['godmode', 'Unverwundbar', 'Kein Schaden.'],
    ['invisible', 'Unsichtbar', 'Für andere Spieler nicht sichtbar.'],
    ['names', 'Namen & IDs', 'Über den Köpfen in der Nähe.'],
    ['blips', 'Spieler auf der Karte', 'Alle Spieler, alle 3 Sekunden aktualisiert.'],
];

function renderTools() {
    $('tool-switches').replaceChildren(...TOOLS.map(([name, labelText, desc]) => switchRow(labelText, desc, state.tools[name], name, async (value) => {
        const res = await post('tool', { name, value });
        if (res && res.tools) state.tools = res.tools;
        return !!(res && res.ok);
    })));
}

// ---------------------------------------------------------------------------
// Einstellungen
// ---------------------------------------------------------------------------

function applySettings() {
    const s = state.settings;
    document.documentElement.style.setProperty('--scale', s.scale / 100);
}

async function saveSettings(patch) {
    const res = await post('saveSettings', patch);
    state.settings = res || { ...state.settings, ...patch };
    applySettings();
    renderSettings();
}

function renderSettings() {
    const s = state.settings;
    $('set-scale').value = s.scale;
    $('set-scale-val').textContent = s.scale;
    $('set-noclip').value = s.noclipSpeed;
    $('set-noclip-val').textContent = Number(s.noclipSpeed).toFixed(1);
    $('set-confirm').checked = !!s.confirmDanger;
    const start = $('set-start');
    if (!start.options.length) start.replaceChildren(...TABS.map(([v, l]) => Object.assign(el('option', null, l), { value: v })));
    start.value = s.startTab;

    const granted = Object.entries(state.permissions || {}).filter(([, v]) => v).length;
    const total = Object.keys(state.permissions || {}).length;
    $('set-perms').replaceChildren(
        el('span', 'chip yes', `Rang: ${state.me.levelLabel}`),
        el('span', 'chip', `${granted} von ${total} Aktionen erlaubt`),
    );
}

// ---------------------------------------------------------------------------
// Navigation & Öffnen
// ---------------------------------------------------------------------------

const loaders = {
    dashboard: loadDashboard, spieler: loadPlayers, reports: loadReports, welt: loadWorld,
    wirtschaft: loadEconomy, sanktionen: loadSanctions, logs: loadLogs, gangs: loadGangs,
    werkzeuge: renderTools, einstellungen: renderSettings,
    charaktere: () => {}, fahrzeuge: () => {},
};

function tabAllowed(tab) {
    const nav = document.querySelector(`.nav-item[data-tab="${tab}"]`);
    return nav && !nav.classList.contains('hidden');
}

function switchTab(tab) {
    if (!tabAllowed(tab)) tab = 'dashboard';
    currentTab = tab;
    document.querySelectorAll('.nav-item').forEach((n) => n.classList.toggle('active', n.dataset.tab === tab));
    document.querySelectorAll('.tab').forEach((t) => t.classList.toggle('active', t.id === 'tab-' + tab));
    $('title').textContent = (TABS.find(([k]) => k === tab) || [, 'Admin-Tablet'])[1];
    clearInterval(playerTimer);
    if (tab === 'spieler') playerTimer = setInterval(loadPlayers, 10000);
    loaders[tab]();
}

function applyPermissions() {
    document.querySelectorAll('[data-perm]').forEach((node) => {
        node.classList.toggle('hidden', !can(node.dataset.perm));
    });
    // Sanktionen sichtbar, wenn wenigstens eine Liste erlaubt ist
    const nav = document.querySelector('.nav-item[data-tab="sanktionen"]');
    nav.classList.toggle('hidden', !(can('bansView') || can('warningsView') || can('whitelistView')));
    const world = document.querySelector('.nav-item[data-tab="welt"]');
    world.classList.toggle('hidden', !['announce', 'maintenance', 'weather', 'time'].some(can));
    const subs = document.querySelector('.subtab[data-sub="bans"]');
    subs.classList.toggle('hidden', !can('bansView'));
    if (!can('bansView')) sanctionSub = can('warningsView') ? 'warnings' : 'whitelist';
}

function open(data) {
    data.permissions = data.permissions || {};
    state = data;
    $('me-name').textContent = `${data.me.name} · ID ${data.me.id}`;
    $('me-rank').textContent = data.me.levelLabel;
    $('btn-spectate-stop').classList.toggle('hidden', !data.spectating);
    applySettings();
    applyPermissions();
    setupVehicles();
    $('tablet').classList.remove('hidden');
    switchTab(state.settings.startTab || 'dashboard');
}

function close() {
    $('tablet').classList.add('hidden');
    closeModal(null);
    clearInterval(playerTimer);
}

// Ankündigungen: nacheinander je 12 Sekunden anzeigen
const announceQueue = [];
let announceBusy = false;
function showAnnouncement(text) {
    announceQueue.push(text);
    if (announceBusy) return;
    const next = () => {
        const item = announceQueue.shift();
        if (item === undefined) { announceBusy = false; $('announce').classList.add('hidden'); return; }
        announceBusy = true;
        $('announce-text').textContent = item;
        $('announce').classList.remove('hidden');
        setTimeout(next, 12000);
    };
    next();
}

window.addEventListener('message', (event) => {
    const msg = event.data || {};
    if (msg.action === 'open') open(msg.data);
    else if (msg.action === 'close') close();
    else if (msg.action === 'announce') showAnnouncement(msg.text);
});

// ---------------------------------------------------------------------------
// Ereignisse
// ---------------------------------------------------------------------------

document.querySelectorAll('.nav-item').forEach((n) => n.addEventListener('click', () => switchTab(n.dataset.tab)));
$('btn-close').addEventListener('click', () => post('close'));
$('btn-refresh').addEventListener('click', () => switchTab(currentTab));
$('btn-spectate-stop').addEventListener('click', () => { post('tool', { name: 'spectateStop' }); $('btn-spectate-stop').classList.add('hidden'); });

$('modal-form').addEventListener('submit', (e) => { e.preventDefault(); closeModal(true); });
$('modal-cancel').addEventListener('click', () => closeModal(null));

document.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape') return;
    if (!$('modal').classList.contains('hidden')) closeModal(null);
    else if (!$('tablet').classList.contains('hidden')) post('close');
});

$('player-filter').addEventListener('input', renderPlayerList);
$('char-search').addEventListener('click', searchCharacters);
$('char-query').addEventListener('keydown', (e) => { if (e.key === 'Enter') searchCharacters(); });
document.querySelectorAll('#ticket-tabs .subtab').forEach((b) => b.addEventListener('click', () => { ticketStatus = b.dataset.status; loadReports(); }));
let ticketSearchTimer = null;
$('ticket-query').addEventListener('input', () => { clearTimeout(ticketSearchTimer); ticketSearchTimer = setTimeout(loadReports, 300); });

$('veh-spawn').addEventListener('click', () => {
    const model = $('veh-model').value.trim();
    if (model) act('vehicleSpawn', { model });
});
$('veh-model').addEventListener('keydown', (e) => { if (e.key === 'Enter') $('veh-spawn').click(); });
document.querySelectorAll('[data-action]').forEach((b) => b.addEventListener('click', async () => {
    const name = b.dataset.action;
    if (name === 'vehicleDelete' && !(await confirmAction('Fahrzeug löschen?', 'Das aktuelle bzw. nächste Fahrzeug wird entfernt.'))) return;
    act(name);
}));

$('announce-send').addEventListener('click', async () => {
    const text = $('announce-input').value.trim();
    if (!text) return;
    if (await act('announce', { text })) $('announce-input').value = '';
});
$('weather-menu').addEventListener('click', () => post('command', { name: 'weather' }));
$('time-set').addEventListener('click', () => act('time', { hour: Number($('time-hour').value), minute: Number($('time-minute').value || 0) }, loadWorld));

$('eco-state').addEventListener('click', async () => {
    const v = await prompt({ title: 'Staatskasse anpassen', text: 'Negativer Betrag = abziehen. Wird protokolliert.', fields: [
        { name: 'amount', label: 'Betrag', type: 'number' },
        { name: 'reason', label: 'Grund', placeholder: 'z. B. Event-Preisgeld' },
    ], ok: 'Buchen' });
    if (!v) return;
    const amount = Number(v.amount);
    if (!amount) return toast('Gib einen Betrag ungleich 0 ein.', 'error');
    const ok = await prompt({ title: 'Staatskasse anpassen?', text: `${money(Math.abs(amount))} ${amount > 0 ? 'in die Staatskasse buchen' : 'aus der Staatskasse abziehen'}.\nGrund: ${v.reason || '–'}`,
        ok: amount > 0 ? `${money(amount)} buchen` : `${money(-amount)} abziehen`, danger: amount < 0 });
    if (ok) act('stateAccount', { amount, reason: v.reason }, loadEconomy);
});
$('eco-tax-collect').addEventListener('click', async () => {
    if (await confirmAction('Steuern einziehen?', 'Zieht alle fälligen Kfz-Steuern sofort ein (nicht fällige bleiben unberührt).')) act('taxCollect', {}, loadEconomy);
});

document.querySelectorAll('#sanction-tabs .subtab').forEach((b) => b.addEventListener('click', () => { sanctionSub = b.dataset.sub; renderSanctions(); }));
$('sanction-filter').addEventListener('input', renderSanctions);
$('whitelist-add-btn').addEventListener('click', async () => {
    const identifier = $('whitelist-id').value.trim();
    if (!identifier) return;
    if (await act('whitelistAdd', { identifier, note: $('whitelist-note').value.trim() }, loadSanctions)) {
        $('whitelist-id').value = '';
        $('whitelist-note').value = '';
    }
});

$('log-category').addEventListener('change', loadLogs);
$('log-filter').addEventListener('input', renderLogs);

$('tool-waypoint').addEventListener('click', () => post('tool', { name: 'waypoint' }));
$('tool-coords').addEventListener('click', async () => {
    const res = await post('tool', { name: 'coords' });
    if (res && res.message) $('tool-hint').textContent = res.message;
});
$('tool-heal').addEventListener('click', () => act('heal', { target: state.me.id }));
$('tool-revive').addEventListener('click', () => act('revive', { target: state.me.id }));

$('set-scale').addEventListener('input', (e) => { $('set-scale-val').textContent = e.target.value; });
$('set-scale').addEventListener('change', (e) => saveSettings({ scale: Number(e.target.value) }));
$('set-noclip').addEventListener('input', (e) => { $('set-noclip-val').textContent = Number(e.target.value).toFixed(1); });
$('set-noclip').addEventListener('change', (e) => saveSettings({ noclipSpeed: Number(e.target.value) }));
$('set-confirm').addEventListener('change', (e) => saveSettings({ confirmDanger: e.target.checked }));
$('set-start').addEventListener('change', (e) => saveSettings({ startTab: e.target.value }));

function tick() {
    $('clock').textContent = new Date().toLocaleTimeString('de-DE', { hour: '2-digit', minute: '2-digit' });
}
tick();
setInterval(tick, 1000);
