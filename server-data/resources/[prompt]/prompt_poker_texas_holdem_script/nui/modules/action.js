/* ============================================================
   Action strip — bottom-center Fold / Call(Check) / Raise row
   Registers as window.HUD.modules.action = { showTurn(data), hide() }
   Message: poker:hudTurn { yourTurn, canCheck, toCall, minRaise,
                            maxRaise, timerSec }
   ============================================================ */
(function () {
    'use strict';

    const layer = document.getElementById('hud-action-strip');
    if (!layer) return;

    layer.classList.add('action-strip', 'is-hidden');

    // Static structure; content updated per turn.
    layer.innerHTML =
        '<div class="action-row" data-action="fold">' +
          '<span class="action-key"></span>' +
          '<span class="action-label"></span>' +
        '</div>' +
        '<div class="action-sep"></div>' +
        '<div class="action-row" data-action="call">' +
          '<span class="action-key"></span>' +
          '<span class="action-label"></span>' +
        '</div>' +
        '<div class="action-sep"></div>' +
        '<div class="action-row" data-action="raise">' +
          '<span class="action-key"></span>' +
          '<span class="action-label"></span>' +
        '</div>';

    const rows = {
        fold:  layer.querySelector('[data-action="fold"]'),
        call:  layer.querySelector('[data-action="call"]'),
        raise: layer.querySelector('[data-action="raise"]'),
    };

    // Click-to-act — route to the same hudAction Lua callback the keybinds use.
    // Server validates whether it's actually our turn, so we don't gate here.
    Object.keys(rows).forEach(function (key) {
        const row = rows[key];
        if (!row) return;
        row.addEventListener('click', function () {
            if (typeof sendToGame !== 'function') return;
            sendToGame('hudAction', { action: key });
        });
    });

    function fmt(n) {
        if (n === null || n === undefined) return '0';
        return String(n).replace(/\B(?=(\d{3})+(?!\d))/g, ',');
    }

    function keyFor(name) {
        const k = (window.KEYS && window.KEYS[name]) || '';
        return k ? String(k) : '';
    }

    function setRow(row, key, label) {
        row.querySelector('.action-key').textContent   = key || '';
        row.querySelector('.action-label').textContent = label || '';
        row.querySelector('.action-key').style.display = key ? '' : 'none';
    }

    function showTurn(data) {
        data = data || {};
        const canCheck = data.canCheck === true;
        const toCall   = data.toCall || 0;

        // Fold
        setRow(rows.fold,
            keyFor('fold'),
            (typeof t === 'function' ? t('actionFold') : 'Fold'));

        // Call / Check swap
        if (canCheck) {
            setRow(rows.call,
                keyFor('call'),
                (typeof t === 'function' ? t('actionCheck') : 'Check'));
        } else {
            const callLabel = (typeof t === 'function')
                ? t('actionCallFor', toCall)
                : ('Call $' + fmt(toCall));
            setRow(rows.call, keyFor('call'), callLabel);
        }

        // Raise
        setRow(rows.raise,
            keyFor('raise'),
            (typeof t === 'function' ? t('actionRaise') : 'Raise'));

        layer.classList.remove('is-hidden');
        layer.classList.add('is-visible');
    }

    function hide() {
        layer.classList.remove('is-visible');
        layer.classList.add('is-hidden');
    }

    window.HUD = window.HUD || { modules: {} };
    window.HUD.modules = window.HUD.modules || {};
    window.HUD.modules.action = { showTurn: showTurn, hide: hide };
})();
