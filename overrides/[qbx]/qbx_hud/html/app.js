// [ds] HUD (Glass & Motion) – nimmt dieselben NUI-Nachrichten wie das Original-qbx_hud entgegen
const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'qbx_hud';
const $ = (id) => document.getElementById(id);
const post = (name, data = {}) => fetch(`https://${RES}/${name}`, { method: 'POST', body: JSON.stringify(data) }).catch(() => {});
const geld = (v) => '$' + Math.floor(Math.abs(v || 0)).toLocaleString('de-DE');

// ---------------------------------------------------------------------------
// Status-Ringe
// ---------------------------------------------------------------------------

const ICONS = {
    health: '<path d="M12 21s-7.5-4.6-9.5-9.3C1 8 3.4 4.5 7 4.5c2 0 3.5 1.1 5 3 1.5-1.9 3-3 5-3 3.6 0 6 3.5 4.5 7.2C19.5 16.4 12 21 12 21z"/>',
    armor: '<path d="M12 2 4 5v6c0 5 3.4 9.4 8 11 4.6-1.6 8-6 8-11V5z"/>',
    hunger: '<path d="M4 11h16a8 8 0 0 0-16 0zm-1 2h18v2H3zm1 4h16a3 3 0 0 1-3 3H7a3 3 0 0 1-3-3z"/>',
    thirst: '<path d="M12 2s7 7.6 7 12.5A7 7 0 0 1 5 14.5C5 9.6 12 2 12 2z"/>',
    stress: '<path d="M13 2 4 14h6l-1 8 9-12h-6z"/>',
    oxygen: '<path d="M3 8h11a3 3 0 1 0-3-3h-2a5 5 0 1 1 5 5H3zm0 4h16a3 3 0 1 1-3 3h2a1 1 0 1 0 1-1H3zm0 4h8v2H3z"/>',
    voice: '<path d="M12 2a3 3 0 0 1 3 3v6a3 3 0 0 1-6 0V5a3 3 0 0 1 3-3zm-7 9h2a5 5 0 0 0 10 0h2a7 7 0 0 1-6 6.9V21h-2v-3.1A7 7 0 0 1 5 11z"/>',
    radio: '<path d="M7 2h2v4h9a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h1zm1 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6zm6 0v2h4v-2zm0 4v2h4v-2z"/>',
    parachute: '<path d="M12 3C6.5 3 2 7 2 11h20c0-4-4.5-8-10-8zM4 12l7 7h2l7-7h-2l-5.4 5.4L12 12l-.6 5.4L6 12z"/>',
    hygiene: '<path d="M7 4a3 3 0 0 1 5.8-1H18v2h-5.2A3 3 0 0 1 10 7v1h1a5 5 0 0 1 5 5v7H6v-7a5 5 0 0 1 3-4.6V7a3 3 0 0 1-2-3zm3 0a1 1 0 1 0 0 0zM8 14v4h6v-4z"/><circle cx="18.5" cy="9" r="1.2"/><circle cx="20" cy="12.5" r="1"/>',
    blase: '<path d="M7 2h10v2h-1v3l3 4v9a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2v-9l3-4V4H7zm3 2v3.7L7.5 11H17l-3-3.3V4z"/>',
};
const FARBEN = { health: '#3ee08f', armor: '#5b8cff', hunger: '#f5b942', thirst: '#38bdf8', stress: '#ff5c8a', oxygen: '#c4b5fd', voice: '#f4f6fb', radio: '#22d3ee', parachute: '#fbbf24', hygiene: '#7dd3fc', blase: '#facc15' };
const RINGE = ['health', 'armor', 'hunger', 'thirst', 'hygiene', 'blase', 'stress', 'oxygen', 'voice', 'radio', 'parachute'];
const UMFANG = 2 * Math.PI * 22;
const ringe = {};

for (const key of RINGE) {
    const el = document.createElement('div');
    el.className = 'ring aus';
    el.style.color = FARBEN[key];
    el.innerHTML = `<svg class="bogen" viewBox="0 0 50 50"><circle class="spur" cx="25" cy="25" r="22"/><circle class="wert" cx="25" cy="25" r="22" stroke="${FARBEN[key]}" stroke-dasharray="${UMFANG}" stroke-dashoffset="0"/></svg>
        <svg class="ico" viewBox="0 0 24 24">${ICONS[key]}</svg><span class="marke weg"></span>`;
    $('status').appendChild(el);
    ringe[key] = { el, wert: el.querySelector('.wert'), marke: el.querySelector('.marke') };
}

function ring(key, wert, sichtbar, opts = {}) {
    const r = ringe[key];
    const v = Math.max(0, Math.min(100, Number(wert) || 0));
    r.el.classList.toggle('aus', !sichtbar);
    r.wert.style.strokeDashoffset = UMFANG * (1 - v / 100);
    if (opts.farbe) r.wert.setAttribute('stroke', opts.farbe);
    r.el.classList.toggle('kritisch', !!opts.kritisch);
    r.el.classList.toggle('spricht', !!opts.spricht);
    if (opts.marke !== undefined) {
        r.marke.classList.toggle('weg', !opts.marke);
        r.marke.textContent = opts.marke || '';
    }
}

// Sprechlautstärke (pma-voice): Reichweite in Metern → Stufe
function stimme(dist) {
    if (!dist) return { v: 0, marke: '' };
    if (dist <= 2) return { v: 33, marke: 'Flüstern' };
    if (dist <= 4) return { v: 66, marke: '' };
    return { v: 100, marke: 'Rufen' };
}

function hudtick(d) {
    $('status').classList.toggle('hidden', !d.show || d.cinematic);
    const tot = d.playerDead === true;
    const hp = tot ? 0 : d.health;
    ring('health', hp, !d.dynamicHealth || hp < 100 || tot, { farbe: tot ? '#ff5c6c' : FARBEN.health, kritisch: hp <= 25 });
    ring('armor', d.armor, !d.dynamicArmor || d.armor > 0);
    ring('hunger', d.hunger, !d.dynamicHunger || d.hunger < 90, { kritisch: d.hunger <= 15 });
    ring('thirst', d.thirst, !d.dynamicThirst || d.thirst < 90, { kritisch: d.thirst <= 15 });
    // [ds_alltag] Hygiene (100 = frisch) und Blase (0 = leer) – nur zeigen, wenn es relevant wird
    if (d.hygiene !== undefined) ring('hygiene', d.hygiene, d.hygiene < 60, { kritisch: d.hygiene <= 20 });
    if (d.blase !== undefined) ring('blase', d.blase, d.blase > 40, { kritisch: d.blase >= 85 });
    ring('stress', d.stress, !d.dynamicStress || d.stress > 0, { kritisch: d.stress >= 80 });
    // qbx_hud liefert an Land die verbrauchte Ausdauer (0 = ausgeruht) → Ring zeigt die verbleibende Ausdauer
    const verbraucht = Math.max(0, Math.min(100, Number(d.oxygen) || 0));
    ring('oxygen', 100 - verbraucht, !d.dynamicOxygen || verbraucht > 0, { kritisch: verbraucht >= 85 });
    const s = stimme(d.voice);
    ring('voice', s.v, true, { spricht: d.talking, farbe: d.talking ? '#3ee08f' : FARBEN.voice });
    ring('radio', 100, !!d.radio && d.radio !== 0, { marke: d.radio ? String(d.radio) : '' });
    ring('parachute', 100, Number(d.parachute) >= 0); // -1 = kein Fallschirm
    if (d.cruise !== undefined) $('i-tempomat').classList.toggle('an', !!d.cruise);
}

// ---------------------------------------------------------------------------
// Fahrzeug
// ---------------------------------------------------------------------------

const BOGEN = $('tacho-bogen'), DZ = $('drehzahl-bogen');
const BOGEN_L = BOGEN.getTotalLength(), DZ_L = DZ.getTotalLength();
BOGEN.style.strokeDasharray = BOGEN_L; DZ.style.strokeDasharray = DZ_L;
const MAX_KMH = 260;

function fahrzeug(d) {
    const zeigen = d.show && d.isPaused !== 1 && d.isPaused !== true;
    $('fahrzeug').classList.toggle('hidden', !zeigen);
    if (!zeigen) return;
    const kmh = Math.max(0, Math.round(d.speed || 0));
    $('tempo').textContent = kmh;
    BOGEN.style.strokeDashoffset = BOGEN_L * (1 - Math.min(kmh, MAX_KMH) / MAX_KMH);
    const rpm = d.engineOn === false ? 0 : Math.max(0, Math.min(1, Number(d.rpm) || 0));
    DZ.style.strokeDashoffset = DZ_L * (1 - rpm);
    DZ.classList.toggle('rot', rpm > .9);
    $('gang').textContent = d.engineOn === false ? 'AUS' : d.gear === 0 && kmh > 1 ? 'R' : kmh < 1 && rpm < .25 ? 'N' : (d.gear ?? 'N');
    // Tank
    const tank = Math.max(0, Math.min(100, Math.round(d.fuel || 0)));
    $('tank-wert').style.width = tank + '%';
    $('tank-text').textContent = tank + '%';
    const t = document.querySelector('.tank');
    t.classList.toggle('niedrig', tank <= 25 && tank > 10);
    t.classList.toggle('leer', tank <= 10);
    // Symbole
    const gurt = $('i-gurt');
    gurt.classList.toggle('weg', d.showSeatbelt === false);
    gurt.classList.toggle('gut', !!d.seatbelt);
    gurt.classList.toggle('alarm', !d.seatbelt && kmh > 15);
    const motor = $('i-motor');
    const mz = Number(d.motor ?? 100);
    motor.classList.toggle('gut', d.engineOn !== false && mz >= 60);
    motor.classList.toggle('warn', d.engineOn !== false && mz < 60 && mz >= 30);
    motor.classList.toggle('alarm', d.engineOn !== false && mz < 30);
    const licht = $('i-licht');
    licht.classList.toggle('an', d.licht === 1);
    licht.classList.toggle('fern', d.licht === 2);
    $('i-hoehe').classList.toggle('weg', !d.showAltitude);
    if (d.showAltitude) $('hoehe').textContent = `${d.altitude} m`;
}

// ---------------------------------------------------------------------------
// Kompass
// ---------------------------------------------------------------------------

const RICHTUNGEN = ['N', 'NO', 'O', 'SO', 'S', 'SW', 'W', 'NW'];
const SCHRITT_VH = 4.5; // Breite je 15° (CSS)
(function skala() {
    let html = '';
    for (let runde = 0; runde < 3; runde++) {
        for (let g = 0; g < 360; g += 15) {
            const r = g % 45 === 0 ? RICHTUNGEN[g / 45] : (g % 15 === 0 ? '·' : '');
            html += `<span class="${g % 45 === 0 ? 'haupt' : ''} ${g === 0 ? 'nord' : ''}">${r}</span>`;
        }
    }
    $('kompass-skala').innerHTML = html;
})();

function kompass(grad) {
    // GTA: Heading gegen den Uhrzeigersinn; Werte kommen bereits als Kompassgrad
    const g = ((Number(grad) % 360) + 360) % 360;
    $('grad').textContent = `${Math.round(g)}° ${RICHTUNGEN[Math.round(g / 45) % 8]}`;
    const versatz = (360 + g) / 15 * SCHRITT_VH + SCHRITT_VH / 2;
    $('kompass-skala').style.transform = `translateX(-${versatz}vh)`;
}

function baseplate(d) {
    $('kompass').classList.toggle('hidden', !d.show);
    if (d.street1 !== undefined) $('strasse1').textContent = d.street1 || '';
    if (d.street2 !== undefined) $('strasse2').textContent = d.street2 || '';
    if (d.plz !== undefined) $('plz').textContent = d.plz || '';
    document.querySelector('.kompass-band').classList.toggle('weg', d.showCompass === false);
    $('strasse1').parentElement.querySelectorAll('#strasse1, #strasse2, #plz, .trenner').forEach((e) => e.classList.toggle('weg', d.showStreets === false));
}

// ---------------------------------------------------------------------------
// Geld
// ---------------------------------------------------------------------------

const geldTimer = {};
function geldZeigen(art, ms = 4000) {
    const el = $(art === 'cash' ? 'geld-bar' : 'geld-bank');
    el.classList.add('zeigen');
    clearTimeout(geldTimer[art]);
    geldTimer[art] = setTimeout(() => el.classList.remove('zeigen'), ms);
}

function geldUpdate(d) {
    if (d.cash !== undefined) $('bar').textContent = geld(d.cash);
    if (d.bank !== undefined) $('bank').textContent = geld(d.bank);
    if (d.type && d.amount) {
        const delta = $(d.type === 'cash' ? 'bar-delta' : 'bank-delta');
        delta.textContent = `${d.minus ? '−' : '+'}${geld(d.amount)}`;
        delta.className = 'geld-delta ' + (d.minus ? 'minus' : 'plus');
        setTimeout(() => { delta.textContent = ''; }, 3500);
        geldZeigen(d.type);
    }
}

// ---------------------------------------------------------------------------
// Einstellungen
// ---------------------------------------------------------------------------

const EINSTELLUNGEN = [
    { gruppe: 'Karte & Kompass', items: [
        { key: 'isOutMapChecked', cb: 'showOutMap', label: 'Minikarte auch zu Fuß' },
        { key: 'isHideMapChecked', cb: 'HideMap', label: 'Minikarte ausblenden' },
        { key: 'isToggleMapShapeChecked', cb: 'ToggleMapShape', label: 'Runde Minikarte', an: (v) => v === 'circle' },
        { key: 'isToggleMapBordersChecked', cb: 'ToggleMapBorders', label: 'Kartenrahmen' },
        { key: 'isOutCompassChecked', cb: 'showOutCompass', label: 'Kompass auch zu Fuß' },
        { key: 'isCompassShowChecked', cb: 'showCompassBase', label: 'Kompassband' },
        { key: 'isShowStreetsChecked', cb: 'showStreetsNames', label: 'Straßennamen' },
        { key: 'isCompassFollowChecked', cb: 'showFollowCompass', label: 'Kompass folgt der Kamera' },
    ] },
    { gruppe: 'Status nur bei Bedarf', items: [
        { key: 'isDynamicHealthChecked', cb: 'dynamicHealth', label: 'Gesundheit (nur wenn verletzt)' },
        { key: 'isDynamicArmorChecked', cb: 'dynamicArmor', label: 'Schutzweste (nur wenn getragen)' },
        { key: 'isDynamicHungerChecked', cb: 'dynamicHunger', label: 'Hunger (erst ab 90 %)' },
        { key: 'isDynamicThirstChecked', cb: 'dynamicThirst', label: 'Durst (erst ab 90 %)' },
        { key: 'isDynamicStressChecked', cb: 'dynamicStress', label: 'Stress (nur wenn vorhanden)' },
        { key: 'isDynamicOxygenChecked', cb: 'dynamicOxygen', label: 'Ausdauer/Luft (nur wenn nötig)' },
    ] },
    { gruppe: 'Hinweise', items: [
        { key: 'isLowFuelChecked', cb: 'showFuelAlert', label: 'Warnung bei wenig Kraftstoff' },
        { key: 'isMapNotifChecked', cb: 'showMapNotif', label: 'Hinweise beim Kartenwechsel' },
        { key: 'isCinematicNotifChecked', cb: 'showCinematicNotif', label: 'Hinweise Kinomodus' },
    ] },
    { gruppe: 'Leistung & Kino', items: [
        { key: 'isChangeFPSChecked', cb: 'changeFPS', label: 'HUD sparsam aktualisieren (mehr FPS)', an: (v) => v === true || v === 'Optimized' },
        { key: 'isChangeCompassFPSChecked', cb: 'changeCompassFPS', label: 'Kompass sparsam aktualisieren' },
        { key: 'isCineamticModeChecked', cb: 'cinematicMode', label: 'Kinomodus (schwarze Balken)' },
    ] },
];
const werte = {};

function menueBauen() {
    $('menue-inhalt').innerHTML = EINSTELLUNGEN.map((g) => `<div class="gruppe"><h2>${g.gruppe}</h2>${g.items.map((i) => {
        const an = i.an ? i.an(werte[i.key]) : !!werte[i.key];
        return `<div class="schalter ${an ? 'an' : ''}" data-cb="${i.cb}" data-key="${i.key}"><span>${i.label}</span><span class="knopf"></span></div>`;
    }).join('')}</div>`).join('');
}

$('menue-inhalt').addEventListener('click', (e) => {
    const s = e.target.closest('.schalter');
    if (!s) return;
    s.classList.toggle('an');
    const k = s.dataset.key;
    if (k === 'isToggleMapShapeChecked') werte[k] = werte[k] === 'circle' ? 'square' : 'circle';
    else werte[k] = !werte[k];
    post(s.dataset.cb);
});

function menueZu() { $('menue').classList.add('hidden'); post('closeMenu'); }
$('menue-zu').onclick = menueZu;
$('hud-neu').onclick = () => post('restartHud');
$('hud-reset').onclick = () => post('resetStorage');
document.addEventListener('keyup', (e) => { if (e.key === 'Escape' && !$('menue').classList.contains('hidden')) menueZu(); });

// ---------------------------------------------------------------------------
// Nachrichten vom Client
// ---------------------------------------------------------------------------

window.addEventListener('message', (e) => {
    const d = e.data || {};
    if (d.test && d.event) { werte[d.event] = d.toggle; return; }
    switch (d.action) {
        case 'hudtick': hudtick(d); break;
        case 'car': fahrzeug(d); break;
        case 'baseplate': baseplate(d); break;
        case 'update': if (d.value !== undefined) kompass(d.value); break;
        case 'updatemoney': geldUpdate(d); break;
        case 'show': geldUpdate(d); geldZeigen(d.type === 'bank' ? 'bank' : 'cash'); break;
        case 'showconstant': geldUpdate(d); geldZeigen('cash'); geldZeigen('bank'); break;
        case 'open': menueBauen(); $('menue').classList.remove('hidden'); break;
    }
});
