/* ============================================================
   Pot strip — top-center pot + round indicator
   Registers as window.HUD.modules.pot = { update(data) }
   Message: poker:hudPot { pot, round, activeSeatIndex }
   ============================================================ */
(function () {
    'use strict';

    const layer = document.getElementById('hud-pot-strip');
    if (!layer) return;

    // Build DOM once; update in-place each message.
    layer.classList.add('pot-strip');
    layer.innerHTML =
        '<span class="pot-seg pot-label"></span>' +
        '<span class="pot-sep">&middot;</span>' +
        '<span class="pot-seg pot-amount"></span>' +
        '<span class="pot-sep">&middot;</span>' +
        '<span class="pot-seg pot-round"></span>';

    const elLabel  = layer.querySelector('.pot-label');
    const elAmount = layer.querySelector('.pot-amount');
    const elRound  = layer.querySelector('.pot-round');

    const ROUND_KEY = {
        preflop:  'roundPreflop',
        flop:     'roundFlop',
        turn:     'roundTurn',
        river:    'roundRiver',
        showdown: 'roundShowdown',
    };

    function fmt(n) {
        if (n === null || n === undefined) return '0';
        return String(n).replace(/\B(?=(\d{3})+(?!\d))/g, ',');
    }

    function update(data) {
        data = data || {};
        const pot    = data.pot || 0;
        const round  = (data.round || '').toLowerCase();
        const roundKey = ROUND_KEY[round] || null;

        elLabel.textContent  = (typeof t === 'function' ? t('hudPot') : 'POT');
        elAmount.textContent = '$' + fmt(pot);

        if (roundKey) {
            elRound.textContent  = (typeof t === 'function' ? t(roundKey) : round);
            elRound.style.display = '';
            layer.querySelectorAll('.pot-sep')[1].style.display = '';
        } else {
            elRound.textContent  = '';
            elRound.style.display = 'none';
            layer.querySelectorAll('.pot-sep')[1].style.display = 'none';
        }

        // Forward activeSeatIndex to labels module so it can ring the active seat.
        if (window.HUD && window.HUD.modules && window.HUD.modules.labels &&
            typeof window.HUD.modules.labels.setActive === 'function') {
            window.HUD.modules.labels.setActive(
                typeof data.activeSeatIndex === 'number' ? data.activeSeatIndex : -1
            );
        }
    }

    window.HUD = window.HUD || { modules: {} };
    window.HUD.modules = window.HUD.modules || {};
    window.HUD.modules.pot = { update: update };
})();
