/* ============================================================
   Lobby HUD module — glass card, bottom-right
   Registered as window.HUD.modules.lobby
   Consumes: poker:hudLobby { show, ready, playerCount,
                              minPlayers, startingIn }
   ============================================================ */

(function () {
    'use strict';

    const layer = document.getElementById('hud-lobby');
    if (!layer) return;

    // Internal state (rebuild the DOM only when we need to show)
    const state = {
        built:        false,
        visible:      false,
        ready:        false,
        playerCount:  0,
        minPlayers:   2,
        startingIn:   null,
    };

    // DOM refs (filled by build())
    const dom = {
        card: null,
        title: null,
        count: null,
        dot: null,
        statusText: null,
        hint: null,
        countdown: null,
    };

    function build() {
        if (state.built) return;

        layer.innerHTML =
            '<div class="hud-lobby-card">' +
                '<div class="hud-lobby-title"></div>' +
                '<div class="hud-lobby-count">' +
                    '<span class="val-cur">0</span>' +
                    '<span class="sep">/</span>' +
                    '<span class="val-min">0</span>' +
                '</div>' +
                '<div class="hud-lobby-status">' +
                    '<span class="hud-lobby-dot"></span>' +
                    '<span class="hud-lobby-status-text"></span>' +
                '</div>' +
                '<div class="hud-lobby-countdown" style="display:none"></div>' +
                '<div class="hud-lobby-hint"></div>' +
            '</div>';

        dom.card        = layer.querySelector('.hud-lobby-card');
        dom.title       = layer.querySelector('.hud-lobby-title');
        dom.count       = layer.querySelector('.hud-lobby-count');
        dom.countCur    = layer.querySelector('.val-cur');
        dom.countMin    = layer.querySelector('.val-min');
        dom.dot         = layer.querySelector('.hud-lobby-dot');
        dom.statusText  = layer.querySelector('.hud-lobby-status-text');
        dom.hint        = layer.querySelector('.hud-lobby-hint');
        dom.countdown   = layer.querySelector('.hud-lobby-countdown');

        // Click anywhere on the card to toggle ready (mouse path).
        // Lua-side receives `hudReady` and fires the server toggleReady.
        dom.card.addEventListener('click', function () {
            sendToGame('hudReady', { ready: !state.ready });
        });

        state.built = true;
    }

    function keyCap(key) {
        const k = (key || '').toUpperCase();
        return '<span class="hud-key">' + (k || '?') + '</span>';
    }

    function render() {
        if (!state.built) return;

        // Title — table brand (use pokerTable key)
        dom.title.textContent = t('pokerTable');

        // Player count — "3 / 2 players" → we show current / min
        dom.countCur.textContent = String(state.playerCount || 0);
        dom.countMin.textContent = String(state.minPlayers || 0);

        // Status line — ready vs not-ready
        if (state.ready) {
            layer.classList.add('is-ready');
            dom.statusText.textContent = t('lobbyReady');
        } else {
            layer.classList.remove('is-ready');
            // If not enough players yet, show "Waiting for players" instead of "Not ready"
            if ((state.playerCount || 0) < (state.minPlayers || 0)) {
                dom.statusText.textContent = t('lobbyWaiting');
            } else {
                dom.statusText.textContent = t('lobbyNotReady');
            }
        }

        // Hint row — press SPACE to (un)ready
        const readyKey = (window.KEYS && window.KEYS.ready) || 'SPACE';
        const hintTpl = state.ready ? t('lobbyUnready', '%s') : t('lobbyPressReady', '%s');
        // Replace the literal "%s" placeholder we just produced with a rendered key cap
        dom.hint.innerHTML = hintTpl.replace('%s', keyCap(readyKey));

        // Countdown — only if server pushed startingIn
        if (typeof state.startingIn === 'number' && state.startingIn > 0) {
            dom.countdown.style.display = '';
            dom.countdown.textContent = t('lobbyStartingIn', state.startingIn);
        } else {
            dom.countdown.style.display = 'none';
        }
    }

    // ── Public API ────────────────────────────────────────
    const api = {
        show: function (data) {
            build();
            state.visible     = true;
            state.ready       = data.ready === true;
            state.playerCount = data.playerCount || 0;
            state.minPlayers  = data.minPlayers  || 0;
            state.startingIn  = (typeof data.startingIn === 'number') ? data.startingIn : null;
            layer.classList.add('is-visible');
            render();
        },
        hide: function () {
            state.visible = false;
            layer.classList.remove('is-visible', 'is-ready');
        },
    };

    // Re-render when locale arrives after the lobby was already shown
    window.addEventListener('message', function (e) {
        const d = e.data || {};
        if ((d.action === 'poker:setLocale' || d.action === 'poker:config') && state.visible) {
            setTimeout(render, 0);
        }
    });

    // Register into the HUD module registry
    window.HUD = window.HUD || { modules: {} };
    window.HUD.modules = window.HUD.modules || {};
    window.HUD.modules.lobby = api;
})();
