/* ============================================================
   Floats — transient labels (+$600 etc.) rising over seats
   Registers as window.HUD.modules.floats = {
     pushFloat(seatIndex, text, color, ms)
   }
   Message: poker:hudFloat { seatIndex, text, color, ms }
   Positions itself via labels module's getSeatScreen(), with a
   local fallback map populated by hooking poker:hudLabels.
   ============================================================ */
(function () {
    'use strict';

    const layer = document.getElementById('hud-floats');
    if (!layer) return;

    layer.classList.add('floats-layer');

    // Local fallback so we work even if the labels module isn't loaded yet.
    const seatCoords = Object.create(null);

    window.addEventListener('message', function (e) {
        const d = e.data || {};
        if (d.action !== 'poker:hudLabels') return;
        const labels = d.labels || [];
        for (let i = 0; i < labels.length; i++) {
            const L = labels[i] || {};
            if (typeof L.seatIndex !== 'number') continue;
            const s = L.screen || { x: 0, y: 0, visible: false };
            seatCoords[L.seatIndex] = { x: s.x || 0, y: s.y || 0, visible: !!s.visible };
        }
    });

    function getSeat(seatIndex) {
        if (window.HUD && window.HUD.modules && window.HUD.modules.labels &&
            typeof window.HUD.modules.labels.getSeatScreen === 'function') {
            const c = window.HUD.modules.labels.getSeatScreen(seatIndex);
            if (c) return c;
        }
        return seatCoords[seatIndex] || null;
    }

    const VALID_COLORS = { gold: 1, red: 1, green: 1 };

    function pushFloat(seatIndex, text, color, ms) {
        const coord = getSeat(seatIndex);
        if (!coord || !coord.visible) return;

        const lifespan = Math.max(400, ms || 6000);
        const el = document.createElement('div');
        el.className = 'float' + (VALID_COLORS[color] ? (' float-' + color) : '');
        el.textContent = String(text || '');
        el.style.transform =
            'translate(' + Math.round(coord.x) + 'px,' + Math.round(coord.y) + 'px)';
        layer.appendChild(el);

        // Force a reflow so the enter transition triggers.
        // eslint-disable-next-line no-unused-expressions
        el.offsetWidth;
        el.classList.add('is-rising');

        setTimeout(function () {
            el.classList.add('is-fading');
        }, Math.max(150, lifespan - 500));

        setTimeout(function () {
            if (el.parentNode) el.parentNode.removeChild(el);
        }, lifespan + 60);
    }

    window.HUD = window.HUD || { modules: {} };
    window.HUD.modules = window.HUD.modules || {};
    window.HUD.modules.floats = { pushFloat: pushFloat };
})();
