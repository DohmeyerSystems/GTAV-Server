'use strict';

// Sicherheit: Alle Daten von Spielern (Namen, Gründe, Texte) ausschließlich über textContent
// einsetzen – niemals innerHTML. Der Server prüft jede Aktion erneut gegen die Rangstufe.

const RESOURCE = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'ds_admin';
const ACCENTS = ['#ef4444', '#f59e0b', '#22c55e', '#3b82f6', '#a855f7', '#14b8a6'];
const TABS = [
    ['dashboard', 'Übersicht'], ['spieler', 'Spieler'], ['charaktere', 'Charaktersuche'], ['reports', 'Reports'],
    ['fahrzeuge', 'Fahrzeuge'], ['welt', 'Welt & Server'], ['wirtschaft', 'Wirtschaft'], ['sanktionen', 'Sanktionen'],
    ['logs', 'Logs'], ['werkzeuge', 'Werkzeuge'], ['einstellungen', 'Einstellungen'],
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

function money(value) { return '$' + Math.round(Number(value || 0)).toLocaleString('de-DE'); }

function duration(seconds) {
    const d = Math.floor(seconds / 86400), h = Math.floor((seconds % 86400) / 3600), m = Math.floor((seconds % 3600) / 60);
    return (d ? d + ' T ' : '') + h + ' Std ' + m + ' Min';
}

function hexToRgba(hex, alpha) {
    const n = parseInt(hex.slice(1), 16);
    return `rgba(${(n >> 16) & 255}, ${(n >> 8) & 255}, ${n & 255}, ${alpha})`;
}

function fillDetails(target, rows) {
    target.replaceChildren();
    for (const [label, value, cls] of rows) {
        target.appendChild(el('dt', null, label));
        target.appendChild(el('dd', cls || null, value === undefined || value === null || value === '' ? '–' : value));
    }
}

function emptyInfo(target, text) { target.replaceChildren(el('div', 'empty', text)); }

let toastTimer = null;
function toast(message, kind) {
    if (!message) return;
    const t = $('toast');
    t.textContent = message;
    t.className = 'toast ' + (kind || '');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => t.classList.add('hidden'), 3500);
}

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
    $('modal-ok').className = 'btn ' + (opts.danger ? 'danger' : 'primary');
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

async function confirmAction(title, text) {
    if (!state.settings.confirmDanger) return true;
    return (await prompt({ title, text, ok: 'Bestätigen', danger: true })) !== null;
}

// Aktion ausführen, Rückmeldung zeigen, danach optional neu laden
async function act(name, args, after) {
    const res = await post('action', { name, args: args || {} });
    if (!res) return false;
    if (res.message) toast(res.message, res.ok ? 'success' : 'error');
    else if (!res.ok) toast('Aktion fehlgeschlagen.', 'error');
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
        statCard('Offene Reports', d.reports),
        statCard('Staatskasse', d.state === null || d.state === undefined ? '–' : money(d.state)),
    );
    fillDetails($('dash-status'), [
        ['Wartungsmodus', d.maintenance ? 'AKTIV' : 'aus', d.maintenance ? 'status-bad' : null],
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

async function loadPlayerDetail(id, keepScroll) {
    const d = await fetchData('player', id);
    const box = $('player-detail');
    if (!d) return emptyInfo(box, 'Spieler nicht gefunden.');
    if (selectedPlayer !== id) return;
    const scroll = box.scrollTop;
    const c = d.character;
    const reload = () => loadPlayerDetail(id, true);
    const target = { target: id };

    const head = el('div', 'detail-head');
    const left = el('div');
    const title = el('h1', null, c ? c.name : d.name);
    left.appendChild(title);
    left.appendChild(el('div', 'meta', `${d.name} · Server-ID ${d.id}${c ? ' · Bürger-ID ' + c.citizenid : ''}`));
    const tags = el('div', 'chips top-gap');
    if (d.level > 0) tags.appendChild(tag(LEVEL_NAMES[d.level] || 'Team', 'info'));
    if (d.dead) tags.appendChild(tag('Bewusstlos', 'bad'));
    if (d.cuffed) tags.appendChild(tag('Gefesselt', 'warn'));
    if (d.frozen) tags.appendChild(tag('Eingefroren', 'warn'));
    if (c && c.einreise) tags.appendChild(tag('In der Einreise', 'warn'));
    if (asArray(d.warnings).length) tags.appendChild(tag(asArray(d.warnings).length + ' Verwarnung(en)', 'bad'));
    left.appendChild(tags);
    head.appendChild(left);

    const grid = el('div', 'grid-2');
    const info = el('div', 'card');
    info.appendChild(el('h2', null, 'Charakter'));
    const dl = el('dl', 'details');
    fillDetails(dl, c ? [
        ['Geburtsdatum', c.birthdate],
        ['Telefon', c.phone],
        ['Bargeld', money(c.cash)],
        ['Bank', money(c.bank)],
        ['Job', `${c.job.label} – ${c.job.gradeName}${c.job.onduty ? ' (im Dienst)' : ''}`],
        ['Gang', c.gang.name === 'none' ? '–' : `${c.gang.label} – ${c.gang.gradeName}`],
        ['Hunger / Durst', `${c.hunger} % / ${c.thirst} %`],
        ['Gesundheit / Weste', `${d.health} / ${d.armor}`],
    ] : [['Status', 'Kein Charakter geladen (Auswahl/Einreise)']]);
    info.appendChild(dl);

    const ids = el('div', 'card');
    ids.appendChild(el('h2', null, 'Verbindung'));
    const idl = el('dl', 'details');
    const identRows = [['Ping', d.ping + ' ms'], ['Routing-Bucket', d.bucket]];
    for (const [key, value] of Object.entries(d.identifiers || {})) if (value) identRows.push([key, value]);
    fillDetails(idl, identRows);
    ids.appendChild(idl);
    grid.append(info, ids);

    const groups = el('div');
    groups.appendChild(actionGroup('Bewegung', [
        button('➜ Zum Spieler', '', () => act('teleportTo', target), 'teleportTo'),
        button('⤶ Holen', '', () => act('bring', target, reload), 'bring'),
        button('↩ Zurückschicken', '', () => act('sendback', target, reload), d.backPositions > 0 ? 'sendback' : '__none'),
        button('👁 Beobachten', '', () => act('spectate', target), 'spectate'),
        button(d.frozen ? '❄ Auftauen' : '❄ Einfrieren', '', () => act('freeze', target, reload), 'freeze'),
    ]));
    groups.appendChild(actionGroup('Hilfe', [
        button('✚ Wiederbeleben', '', () => act('revive', target, reload), 'revive'),
        button('❤ Heilen', '', () => act('heal', target, reload), 'heal'),
        button('⛓ Entfesseln', '', () => act('uncuff', target, reload), d.cuffed ? 'uncuff' : '__none'),
        button('✉ Nachricht', '', async () => {
            const v = await prompt({ title: 'Nachricht an Spieler', fields: [{ name: 'text', label: 'Text', type: 'textarea', max: 300 }], ok: 'Senden' });
            if (v) act('message', { ...target, text: v.text });
        }, 'message'),
        c && c.einreise ? button('🛂 Einreise freigeben', '', () => act('approveEntry', target, reload), 'approveEntry') : null,
    ]));
    if (c) {
        groups.appendChild(actionGroup('Verwaltung', [
            button('🎒 Inventar öffnen', '', () => act('openInventory', target), 'openInventory'),
            button('🎁 Item geben', '', async () => {
                const v = await prompt({ title: 'Item geben', fields: [
                    { name: 'item', label: 'Item (Name)', list: 'item-list', placeholder: 'z. B. water' },
                    { name: 'count', label: 'Anzahl', type: 'number', value: '1' },
                ], ok: 'Geben' });
                if (v) act('giveItem', { ...target, item: v.item.trim(), count: Number(v.count) });
            }, 'giveItem'),
            button('💵 Geld', '', async () => {
                const v = await prompt({ title: 'Geld buchen', text: 'Negativer Betrag = abziehen.', fields: [
                    { name: 'kind', label: 'Konto', type: 'select', options: [['bank', 'Bank'], ['cash', 'Bargeld']] },
                    { name: 'amount', label: 'Betrag', type: 'number', placeholder: 'z. B. 5000 oder -5000' },
                    { name: 'reason', label: 'Grund (für die Kontoauszüge)', value: 'Team-Korrektur' },
                ], ok: 'Buchen' });
                if (v) act('money', { ...target, kind: v.kind, amount: Number(v.amount), reason: v.reason }, reload);
            }, 'money'),
            button('💼 Job setzen', '', async () => {
                const v = await prompt({ title: 'Job setzen', fields: [
                    { name: 'job', label: 'Job', type: 'select', options: jobOptions(state.jobs), value: c.job.name },
                    { name: 'grade', label: 'Rang', type: 'select', options: (vals) => gradeOptions(state.jobs, vals.job) },
                ], ok: 'Setzen' });
                if (v) act('setJob', { ...target, job: v.job, grade: Number(v.grade) }, reload);
            }, 'setJob'),
            button('🏴 Gang setzen', '', async () => {
                const v = await prompt({ title: 'Gang setzen', fields: [
                    { name: 'gang', label: 'Gang', type: 'select', options: jobOptions(state.gangs), value: c.gang.name },
                    { name: 'grade', label: 'Rang', type: 'select', options: (vals) => gradeOptions(state.gangs, vals.gang) },
                ], ok: 'Setzen' });
                if (v) act('setGang', { ...target, gang: v.gang, grade: Number(v.grade) }, reload);
            }, 'setGang'),
            button(c.job.onduty ? '⏸ Aus dem Dienst' : '▶ In den Dienst', '', () => act('setDuty', target, reload), 'setDuty'),
            button('🚗 Fahrzeug schenken', '', async () => {
                const v = await prompt({ title: 'Fahrzeug schenken', text: 'Wird dauerhaft auf den Charakter zugelassen und in die Garage gestellt. Schlüssel kommt ins Inventar.', fields: [
                    { name: 'model', label: 'Modell', list: 'vehicle-list', placeholder: 'z. B. sultan' },
                ], ok: 'Anlegen' });
                if (v) act('giveVehicle', { ...target, model: v.model.trim() }, reload);
            }, 'giveVehicle'),
            button('🧹 Inventar leeren', 'danger', async () => {
                if (await confirmAction('Inventar leeren?', 'Alle Items des Spielers werden gelöscht. Das kann nicht rückgängig gemacht werden.')) act('clearInventory', target);
            }, 'clearInventory'),
        ]));

        const lic = el('div');
        lic.appendChild(el('div', 'section-title', 'Lizenzen (klicken zum Umschalten)'));
        const chips = el('div', 'chips');
        for (const [key, labelText] of LICENCES) {
            const has = !!(c.licences && c.licences[key]);
            const chip = el('button', 'chip ' + (has ? 'yes' : 'no'), (has ? '✓ ' : '✗ ') + labelText);
            chip.type = 'button';
            chip.disabled = !can('licence');
            chip.addEventListener('click', () => act('licence', { ...target, licence: key }, reload));
            chips.appendChild(chip);
        }
        lic.appendChild(chips);
        groups.appendChild(lic);
    }
    groups.appendChild(actionGroup('Sanktionen', [
        button('⚠ Verwarnen', '', async () => {
            const v = await prompt({ title: 'Verwarnung', text: 'Der Spieler sieht die Verwarnung sofort. Sie wird gespeichert.', fields: [{ name: 'reason', label: 'Grund', type: 'textarea' }], ok: 'Verwarnen' });
            if (v) act('warn', { ...target, reason: v.reason }, reload);
        }, 'warn'),
        button('👢 Kicken', 'danger', async () => {
            const v = await prompt({ title: 'Spieler kicken', fields: [{ name: 'reason', label: 'Grund', type: 'textarea' }], ok: 'Kicken', danger: true });
            if (v) act('kick', { ...target, reason: v.reason }, loadPlayers);
        }, 'kick'),
        button('⛔ Bannen', 'danger', async () => {
            const v = await prompt({ title: 'Spieler bannen', text: 'Gebannt werden License, Discord und IP des Accounts.', fields: banFields(), ok: 'Bannen', danger: true });
            if (v) act('ban', { ...target, reason: v.reason, hours: Number(v.hours) }, loadPlayers);
        }, 'ban'),
        button('✅ Whitelist', '', () => act('whitelistAdd', target), 'whitelistAdd'),
        c ? button('☠ Character Kill', 'danger', () => characterKill(c.citizenid, c.name, loadPlayers), 'characterKill') : null,
    ]));

    const extra = el('div', 'grid-2 top-gap');
    extra.append(warningsCard(d.warnings), vehiclesCard(d.vehicles));

    box.replaceChildren(head, grid, groups, extra);
    if (keepScroll) box.scrollTop = scroll;
}

function warningsCard(warnings) {
    const card = el('div', 'card');
    card.appendChild(el('h2', null, 'Verwarnungen'));
    const list = asArray(warnings);
    if (!list.length) { card.appendChild(el('div', 'empty', 'Keine.')); return card; }
    const box = el('div', 'list compact');
    for (const w of list) {
        const item = el('div', 'list-item');
        const main = el('div', 'main');
        main.append(el('div', 'reason', w.grund), el('div', 'meta', `${w.datum} · von ${w.von}`));
        item.appendChild(main);
        box.appendChild(item);
    }
    card.appendChild(box);
    return card;
}

function vehiclesCard(vehicles) {
    const card = el('div', 'card');
    card.appendChild(el('h2', null, 'Fahrzeuge'));
    const list = asArray(vehicles);
    if (!list.length) { card.appendChild(el('div', 'empty', 'Keine.')); return card; }
    const box = el('div', 'list compact');
    const states = { 0: 'unterwegs', 1: 'in Garage', 2: 'abgeschleppt' };
    for (const v of list) {
        const item = el('div', 'list-item');
        const main = el('div', 'main');
        main.append(el('div', 'title', `${String(v.plate).trim()} · ${v.vehicle}`), el('div', 'meta', `${states[v.state] || v.state}${v.garage ? ' · ' + v.garage : ''}`));
        item.appendChild(main);
        box.appendChild(item);
    }
    card.appendChild(box);
    return card;
}

async function characterKill(citizenid, name, after) {
    const v = await prompt({
        title: 'Character Kill',
        text: `Der Charakter „${name}“ wird endgültig gelöscht (Archiv: ds_charakterkills).\nZur Bestätigung die Bürger-ID ${citizenid} eintippen.`,
        fields: [
            { name: 'reason', label: 'Grund', type: 'textarea' },
            { name: 'confirm', label: 'Bürger-ID bestätigen', placeholder: citizenid },
        ],
        ok: 'Endgültig löschen',
        danger: true,
    });
    if (v) act('characterKill', { citizenid, reason: v.reason, confirm: v.confirm.trim() }, after);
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
    const reload = () => loadCharDetail(citizenid);

    const head = el('div', 'detail-head');
    const left = el('div');
    left.append(el('h1', null, d.name), el('div', 'meta', `${d.citizenid} · Account ${d.account}`));
    const tags = el('div', 'chips top-gap');
    tags.appendChild(d.online ? tag('online [' + d.online + ']', 'good') : tag('offline'));
    if (d.banned) tags.appendChild(tag('Account gebannt', 'bad'));
    left.appendChild(tags);
    head.appendChild(left);
    if (d.online) head.appendChild(button('Im Spieler-Tab öffnen', '', () => { selectedPlayer = d.online; switchTab('spieler'); loadPlayerDetail(d.online); }));

    const card = el('div', 'card');
    const dl = el('dl', 'details');
    const lic = LICENCES.filter(([k]) => d.licences && d.licences[k]).map(([, l]) => l).join(', ');
    fillDetails(dl, [
        ['Geburtsdatum', d.birthdate], ['Telefon', d.phone], ['Bargeld', money(d.cash)], ['Bank', money(d.bank)],
        ['Job', d.job], ['Gang', d.gang], ['Lizenzen', lic || 'keine'], ['Zuletzt online', d.lastSeen], ['License', d.license],
    ]);
    card.appendChild(dl);

    const actions = actionGroup('Aktionen', [
        button('💵 Geld', '', async () => {
            const v = await prompt({ title: 'Geld buchen (offline)', text: 'Negativer Betrag = abziehen.', fields: [
                { name: 'kind', label: 'Konto', type: 'select', options: [['bank', 'Bank'], ['cash', 'Bargeld']] },
                { name: 'amount', label: 'Betrag', type: 'number' },
                { name: 'reason', label: 'Grund', value: 'Team-Korrektur' },
            ], ok: 'Buchen' });
            if (v) act('offlineMoney', { citizenid, kind: v.kind, amount: Number(v.amount), reason: v.reason }, reload);
        }, 'offlineMoney'),
        button('✅ Whitelist (License)', '', () => act('whitelistAdd', { identifier: d.license, note: d.account }), 'whitelistAdd'),
        button('⛔ Account bannen', 'danger', async () => {
            const v = await prompt({ title: 'Account bannen', text: 'Bannt die License dieses Accounts (alle Charaktere).', fields: banFields(), ok: 'Bannen', danger: true });
            if (v) act('offlineBan', { citizenid, reason: v.reason, hours: Number(v.hours) }, reload);
        }, 'offlineBan'),
        button('☠ Character Kill', 'danger', () => characterKill(citizenid, d.name, () => { selectedChar = null; emptyInfo(box, 'Charakter gelöscht.'); searchCharacters(); }), 'characterKill'),
    ]);

    const extra = el('div', 'grid-2 top-gap');
    extra.append(warningsCard(d.warnings), vehiclesCard(d.vehicles));
    box.replaceChildren(head, card, actions, extra);
}

// ---------------------------------------------------------------------------
// Reports
// ---------------------------------------------------------------------------

async function loadReports() {
    const list = asArray(await fetchData('reports'));
    setReportBadge(list.length);
    const box = $('report-list');
    if (!list.length) return emptyInfo(box, 'Keine offenen Reports. 🎉');
    box.replaceChildren(...list.map((r) => {
        const item = el('div', 'list-item');
        const main = el('div', 'main');
        const title = el('div', 'title', `#${r.id} · ${r.spieler}`);
        title.append(tag(r.kategorie, 'info'), tag(r.status, r.status === 'offen' ? 'warn' : 'good'));
        title.appendChild(r.online ? tag('online [' + r.online + ']', 'good') : tag('offline'));
        main.append(title, el('div', 'reason', r.text), el('div', 'meta', `${r.datum}${r.bearbeiter ? ' · bearbeitet von ' + r.bearbeiter : ''}`));
        item.appendChild(main);
        if (r.online) {
            const actions = el('div', 'actions');
            actions.append(
                button('Zum Spieler', 'small', () => act('teleportTo', { target: r.online }), 'teleportTo'),
                button('Holen', 'small', () => act('bring', { target: r.online }), 'bring'),
                button('Details', 'small', () => { selectedPlayer = r.online; switchTab('spieler'); loadPlayerDetail(r.online); }),
            );
            item.appendChild(actions);
        }
        return item;
    }));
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
        if (can('offlineSearch')) item.addEventListener('click', () => { switchTab('charaktere'); $('char-query').value = t.citizenid; selectedChar = t.citizenid; searchCharacters(); loadCharDetail(t.citizenid); });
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
    document.documentElement.style.setProperty('--accent', s.accent);
    document.documentElement.style.setProperty('--accent-soft', hexToRgba(s.accent, 0.18));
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
    $('set-accents').replaceChildren(...ACCENTS.map((color) => {
        const sw = el('div', 'swatch' + (color === s.accent ? ' active' : ''));
        sw.style.background = color;
        sw.addEventListener('click', () => saveSettings({ accent: color }));
        return sw;
    }));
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
    wirtschaft: loadEconomy, sanktionen: loadSanctions, logs: loadLogs,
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
    $('me-name').textContent = `${data.me.name} [${data.me.id}]`;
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
$('btn-report-menu').addEventListener('click', () => post('command', { name: 'reports' }));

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
    if (v) act('stateAccount', { amount: Number(v.amount), reason: v.reason }, loadEconomy);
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
