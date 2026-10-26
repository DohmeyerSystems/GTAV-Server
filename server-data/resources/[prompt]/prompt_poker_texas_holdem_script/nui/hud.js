/* ============================================================
   Immersive HUD Controller (new stack)
   ------------------------------------------------------------
   Listens for poker:hud* messages from Lua and renders into
   the #hud-root layers. Each module below is an independent
   renderer touching only its own layer, so Phase B agents can
   build them in parallel without stepping on each other.

   Shared helpers:
     - t(key, ...args)  →  localized string (from script.js)
     - window.L         →  locale strings
     - window.KEYS      →  keybind map from Config.Keys
     - sendToGame(ep, data) → fetch POST to Lua NUI callback
   ============================================================ */

(function () {
    'use strict';

    // ── HUD root + layer refs ─────────────────────────────
    const root         = document.getElementById('hud-root');
    const layerLabels  = document.getElementById('hud-player-labels');
    const layerPot     = document.getElementById('hud-pot-strip');
    const layerLobby   = document.getElementById('hud-lobby');
    const layerLegend  = document.getElementById('hud-legend');
    const layerHole    = document.getElementById('hud-hole-cards');
    const layerAction  = document.getElementById('hud-action-strip');
    const layerRaise   = document.getElementById('hud-raise-bar');
    const layerProg    = document.getElementById('hud-progress-line');
    const layerFloats  = document.getElementById('hud-floats');

    // ── Master state — any module can read, only one writes ───
    const hud = {
        visible: false,
        phase:  'idle',     // 'lobby' | 'waiting' | 'turn' | 'idle'
        locale: {},
        keys:   {},
    };

    function setVisible(on) {
        hud.visible = !!on;
        root.style.display = on ? 'block' : 'none';
    }

    // ── Module registry — Phase B agents register renderers here ──
    const modules = {
        labels:   null,  // { update(data) } — 2D world-tracked tags
        pot:      null,  // { update(data) } — pot + round
        lobby:    null,  // { show(data), hide() } — lobby card
        legend:   null,  // { setState(state, active) } — keybind hints
        holeCards:null,  // { setCards(cards), peek(on) } — hole cards + peek
        action:   null,  // { showTurn(data), hide() } — action strip
        raise:    null,  // { open(min, max), close(), nudge(delta) } — raise bar
        progress: null,  // { start(sec), stop() } — timer line
        floats:   null,  // { pushFloat(seatIdx, text, color, ms) } — last-raise etc.
    };
    window.HUD = { modules, hud, setVisible };

    // ── Message router ────────────────────────────────────
    window.addEventListener('message', function (event) {
        const data = event.data || {};
        const action = data.action || '';
        if (!action.startsWith('poker:hud')) return;

        switch (action) {
            case 'poker:hudShow':
                setVisible(true);
                break;
            case 'poker:hudHide':
                setVisible(false);
                break;
            case 'poker:hudPhase':
                hud.phase = data.phase || 'idle';
                if (modules.legend && modules.legend.setState) {
                    modules.legend.setState(hud.phase, data.activeActions || []);
                }
                break;
            case 'poker:hudLobby':
                if (modules.lobby) {
                    if (data.show === false) modules.lobby.hide && modules.lobby.hide();
                    else modules.lobby.show && modules.lobby.show(data);
                }
                break;
            case 'poker:hudPot':
                modules.pot && modules.pot.update && modules.pot.update(data);
                break;
            case 'poker:hudLabels':
                modules.labels && modules.labels.update && modules.labels.update(data.labels || []);
                break;
            case 'poker:hudHoleCards':
                modules.holeCards && modules.holeCards.setCards && modules.holeCards.setCards(data.cards || []);
                break;
            case 'poker:hudPeek':
                modules.holeCards && modules.holeCards.peek && modules.holeCards.peek(data.on === true);
                break;
            case 'poker:hudTurn':
                if (modules.action) {
                    if (data.yourTurn) modules.action.showTurn && modules.action.showTurn(data);
                    else modules.action.hide && modules.action.hide();
                }
                break;
            case 'poker:hudRaiseOpen':
                modules.raise && modules.raise.open && modules.raise.open(data.min, data.max, data.step || 1);
                break;
            case 'poker:hudRaiseClose':
                modules.raise && modules.raise.close && modules.raise.close();
                break;
            case 'poker:hudRaiseNudge':
                modules.raise && modules.raise.nudge && modules.raise.nudge(data.delta || 0);
                break;
            case 'poker:hudProgressStart':
                modules.progress && modules.progress.start && modules.progress.start(data.seconds || 30);
                break;
            case 'poker:hudProgressStop':
                modules.progress && modules.progress.stop && modules.progress.stop();
                break;
            case 'poker:hudFloat':
                modules.floats && modules.floats.pushFloat && modules.floats.pushFloat(
                    data.seatIndex, data.text, data.color, data.ms || 6000
                );
                break;
        }
    });

    // ── Locale / keys mirror from setLocale / config ──────
    // script.js already caches to window.L / window.KEYS; re-bind here
    // so HUD modules can rely on hud.locale / hud.keys if they prefer.
    const _origAdd = window.addEventListener;
    function rebindLocale() {
        hud.locale = window.L || {};
        hud.keys   = window.KEYS || {};
    }
    window.addEventListener('message', function (e) {
        if (e.data && (e.data.action === 'poker:setLocale' || e.data.action === 'poker:config')) {
            setTimeout(rebindLocale, 0);
        }
    });

    // Initial sync in case messages fired before we attached
    rebindLocale();
})();
