/* ============================================================
   Legend HUD — context-aware keybind hints
   Registered as window.HUD.modules.legend
   Consumes:
     - poker:hudPhase → hud.js forwards to setState(phase, active)
   Also reacts to lobby visibility (to stack itself below).
   Auto-show 10s on first sit; 4s re-show on phase→'turn'.
   ============================================================ */

(function () {
    'use strict';

    const layer    = document.getElementById('hud-legend');
    const pillEl   = document.getElementById('hud-help-pill');
    if (!layer) return;

    const LS_FIRST_SIT = 'pokerHudLegendSeen';
    const FIRST_SIT_MS = 10000;
    const TURN_POP_MS  = 4000;

    const state = {
        built:       false,
        visible:     false,
        phase:       'idle',
        active:      {},            // { fold:true, call:true, raise:true }
        prevPhase:   'idle',
        hideTimer:   null,
    };

    // Row definitions per phase. Each row: { id, keyRef, label, chord? }
    // keyRef is a key into window.KEYS (falls back to literal if absent).
    const ROWS = {
        lobby: [
            { id: 'ready',  keyRef: 'ready',       label: 'legendReady' },
            { id: 'cursor', keyRef: 'cursor',      label: 'legendCursor' },
            { id: 'focus',  keyRef: 'focusCam',    label: 'legendFocusCam', chord: 'HOLD' },
            { id: 'table',  keyRef: 'toggleTable', label: 'legendToggleTable' },
            { id: 'hide',   keyRef: 'legend',      label: 'legendHide' },
        ],
        waiting: [
            { id: 'fold',   keyRef: 'fold',        label: 'legendFold',  dim: true },
            { id: 'call',   keyRef: 'call',        label: 'legendCall',  dim: true },
            { id: 'raise',  keyRef: 'raise',       label: 'legendRaise', dim: true },
            { id: 'peek',   keyRef: 'peek',        label: 'legendPeek' },
            { id: 'cursor', keyRef: 'cursor',      label: 'legendCursor' },
            { id: 'focus',  keyRef: 'focusCam',    label: 'legendFocusCam', chord: 'HOLD' },
            { id: 'table',  keyRef: 'toggleTable', label: 'legendToggleTable' },
            { id: 'hide',   keyRef: 'legend',      label: 'legendHide' },
        ],
        turn: [
            { id: 'fold',   keyRef: 'fold',        label: 'legendFold',  activeKey: 'fold' },
            { id: 'call',   keyRef: 'call',        label: 'legendCall',  activeKey: 'call' },
            { id: 'raise',  keyRef: 'raise',       label: 'legendRaise', activeKey: 'raise' },
            { id: 'peek',   keyRef: 'peek',        label: 'legendPeek' },
            { id: 'focus',  keyRef: 'focusCam',    label: 'legendFocusCam', chord: 'HOLD' },
            { id: 'cursor', keyRef: 'cursor',      label: 'legendCursor' },
            { id: 'table',  keyRef: 'toggleTable', label: 'legendToggleTable' },
            { id: 'hide',   keyRef: 'legend',      label: 'legendHide' },
        ],
        idle: [],
    };

    function build() {
        if (state.built) return;
        layer.innerHTML =
            '<div class="hud-legend-card">' +
                '<div class="hud-legend-title"></div>' +
                '<div class="hud-legend-rows"></div>' +
            '</div>';
        state.built = true;
    }

    function keyLabel(keyRef) {
        const map = window.KEYS || {};
        const raw = map[keyRef] || keyRef || '?';
        // Make it compact for display: "GRAVE" → "~"
        if (raw === 'GRAVE') return '~';
        return String(raw).toUpperCase();
    }

    function rowHTML(row) {
        const classes = ['hud-legend-row'];
        if (row.dim) classes.push('is-dim');
        if (row.activeKey && state.active[row.activeKey]) classes.push('is-active');

        const chordHTML = row.chord
            ? '<span class="hud-legend-chord-prefix">' + row.chord + '</span>'
            : '';

        return '<div class="' + classes.join(' ') + '" data-row="' + row.id + '">' +
                   '<span class="hud-legend-chord">' +
                       chordHTML +
                       '<span class="hud-legend-key">' + keyLabel(row.keyRef) + '</span>' +
                   '</span>' +
                   '<span class="hud-legend-label">' + t(row.label) + '</span>' +
               '</div>';
    }

    function render() {
        if (!state.built) return;

        const titleEl = layer.querySelector('.hud-legend-title');
        const rowsEl  = layer.querySelector('.hud-legend-rows');
        if (titleEl) titleEl.textContent = t('legendTitle');

        const rows = ROWS[state.phase] || [];
        if (rows.length === 0) {
            hide();
            return;
        }
        rowsEl.innerHTML = rows.map(rowHTML).join('');
    }

    function show(durationMs) {
        build();
        state.visible = true;
        layer.classList.add('is-visible');
        if (pillEl) pillEl.classList.add('is-open');
        render();
        if (state.hideTimer) { clearTimeout(state.hideTimer); state.hideTimer = null; }
        if (typeof durationMs === 'number' && durationMs > 0) {
            state.hideTimer = setTimeout(hide, durationMs);
        }
    }

    function hide() {
        state.visible = false;
        layer.classList.remove('is-visible');
        if (pillEl) pillEl.classList.remove('is-open');
        if (state.hideTimer) { clearTimeout(state.hideTimer); state.hideTimer = null; }
    }

    function toggle() {
        if (state.visible) hide();
        else show(); // sticky open
    }

    // ── Always-visible help pill (bottom-left) ──
    function renderPill() {
        if (!pillEl) return;
        const keyRaw = (window.KEYS && window.KEYS.legend) || 'H';
        const keyTxt = keyRaw === 'GRAVE' ? '~' : String(keyRaw).toUpperCase();
        const label  = (typeof t === 'function') ? t('helpPill') : 'Help';
        pillEl.innerHTML =
            '<span class="hud-help-key">' + keyTxt + '</span>' +
            '<span class="hud-help-label">' + (label || 'Help') + '</span>';
    }
    if (pillEl) {
        pillEl.addEventListener('click', function () { toggle(); });
        renderPill();
    }

    // ── Public API (called by hud.js router) ──────────────
    const api = {
        setState: function (phase, activeActions) {
            const prev = state.phase;
            state.phase = phase || 'idle';

            // Normalize activeActions array → set
            state.active = {};
            if (Array.isArray(activeActions)) {
                for (let i = 0; i < activeActions.length; i++) {
                    state.active[activeActions[i]] = true;
                }
            }

            // Phase transitions drive auto-show behaviour
            if (state.phase === 'idle') {
                hide();
            } else {
                // First-sit auto-show (10s), once per client
                const seen = (function () {
                    try { return localStorage.getItem(LS_FIRST_SIT); } catch (_) { return '1'; }
                })();
                if (!seen && prev === 'idle' && state.phase !== 'idle') {
                    try { localStorage.setItem(LS_FIRST_SIT, '1'); } catch (_) {}
                    show(FIRST_SIT_MS);
                } else if (prev !== 'turn' && state.phase === 'turn') {
                    // 4s pop on turn transition
                    show(TURN_POP_MS);
                } else if (state.visible) {
                    // Already visible — just re-render with new rows/active
                    render();
                }
            }
            state.prevPhase = state.phase;
        },
        show: show,
        hide: hide,
        toggle: toggle,
    };

    // ── Listen for the H-key re-show signal from Lua ──────
    // Agent 3 sends poker:hudLegendToggle { show: true|false|null (toggle) }.
    // We accept null/undefined as "toggle" so this is safe before wiring.
    window.addEventListener('message', function (e) {
        const d = e.data || {};
        if (d.action === 'poker:hudLegendToggle') {
            if (d.show === true)       show();
            else if (d.show === false) hide();
            else                       toggle();
        }
        if (d.action === 'poker:setLocale' || d.action === 'poker:config') {
            setTimeout(function () {
                if (state.visible) render();
                renderPill();
            }, 0);
        }
        // Track lobby visibility so we can stack below it via body class
        if (d.action === 'poker:hudLobby') {
            if (d.show === false) document.body.classList.remove('hud-lobby-open');
            else                  document.body.classList.add('hud-lobby-open');
        }
        if (d.action === 'poker:hudHide') {
            document.body.classList.remove('hud-lobby-open');
            hide();
        }
    });

    // Register
    window.HUD = window.HUD || { modules: {} };
    window.HUD.modules = window.HUD.modules || {};
    window.HUD.modules.legend = api;
})();
