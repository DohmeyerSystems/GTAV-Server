/* =============================================================
   Browser Test Bridge (no-op under FiveM)
   -------------------------------------------------------------
   test.html drives the game with the legacy `poker:*` events
   (poker:show, poker:stateUpdate, poker:setHand, poker:yourTurn,
   poker:roundEnd). The immersive HUD (hole cards, action strip,
   timer bar, raise bar) listens for `poker:hud*` events that
   Lua emits in production. This bridge translates one into
   the other so both UIs come alive in the browser harness.
   Completely bypassed when running inside FiveM.
   ============================================================= */
(function () {
    'use strict';
    if (typeof GetParentResourceName === 'function') return;

    // Seed keybind + locale strings so the action strip shows labels.
    window.KEYS = window.KEYS || {
        fold: 'F', call: 'C', raise: 'R', peek: 'G',
        toggleTable: 'TAB', help: 'H'
    };
    window.L = window.L || {
        actionFold: 'Fold',
        actionCheck: 'Check',
        actionCall: 'Call',
        actionCallFor: 'Call $%s',
        actionRaise: 'Raise'
    };

    function emit(action, data) {
        var msg = Object.assign({ action: action }, data || {});
        window.postMessage(msg, '*');
    }

    function canCheckFrom(d) {
        var acts = d && d.validActions;
        return !!(acts && acts.indexOf('check') !== -1);
    }

    var iTurn = false;

    window.addEventListener('message', function (e) {
        var d = e.data;
        if (!d || !d.action) return;

        switch (d.action) {
            case 'poker:show':
            case 'poker:gameStart':
                emit('poker:hudShow');
                break;

            case 'poker:hide':
                emit('poker:hudHide');
                break;

            case 'poker:setHand':
                emit('poker:hudHoleCards', { cards: d.cards || [] });
                emit('poker:hudPeek', { on: true });
                break;

            case 'poker:clearHand':
                emit('poker:hudHoleCards', { cards: [] });
                break;

            case 'poker:yourTurn':
                iTurn = true;
                emit('poker:hudShow');
                emit('poker:hudTurn', {
                    yourTurn: true,
                    canCheck: canCheckFrom(d),
                    toCall: d.callAmount || 0,
                    minRaise: d.minRaise || 0,
                    maxRaise: d.maxRaise || 0,
                    timerSec: d.timer || 30
                });
                emit('poker:hudProgressStart', { seconds: d.timer || 30 });
                break;

            case 'poker:stateUpdate':
                var st = d.state || {};
                emit('poker:hudPot', { pot: st.pot || 0, phase: st.phase || 'IDLE' });
                var myTurn = st.mySeatIndex >= 0 && st.activeSeat === st.mySeatIndex;
                if (!myTurn && iTurn) {
                    iTurn = false;
                    emit('poker:hudTurn', { yourTurn: false });
                    emit('poker:hudProgressStop');
                }
                break;

            case 'poker:roundEnd':
                iTurn = false;
                emit('poker:hudTurn', { yourTurn: false });
                emit('poker:hudProgressStop');
                emit('poker:hudHoleCards', { cards: [] });
                break;
        }
    });

    // Keybinds — in FiveM these go through RegisterKeyMapping + Lua.
    // In the browser, wire F/C/R (and TAB toggle) directly so the test
    // harness matches real gameplay.
    window.addEventListener('keydown', function (e) {
        if (!iTurn && e.key !== 'Tab') return;
        if (e.target && /INPUT|TEXTAREA/.test(e.target.tagName)) return;
        var key = (e.key || '').toLowerCase();
        if (key === 'f') {
            if (typeof sendToGame === 'function') sendToGame('hudAction', { action: 'fold' });
            e.preventDefault();
        } else if (key === 'c') {
            if (typeof sendToGame === 'function') sendToGame('hudAction', { action: 'call' });
            e.preventDefault();
        } else if (key === 'r') {
            if (typeof sendToGame === 'function') sendToGame('hudAction', { action: 'raise' });
            e.preventDefault();
        } else if (e.key === 'Tab') {
            emit('poker:legacyToggle');
            e.preventDefault();
        }
    });
})();
