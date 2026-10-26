/* ============================================================
   2D world-tracked player labels
   Registers as window.HUD.modules.labels = {
     update(labels), setActive(seatIndex), getSeatScreen(seatIndex)
   }
   Message: poker:hudLabels { labels: [{seatIndex,name,stack,posTag,
                              bet,state,screen:{x,y,visible}}]}
   ============================================================ */
(function () {
    'use strict';

    const layer = document.getElementById('hud-player-labels');
    if (!layer) return;

    layer.classList.add('labels-layer');

    // Pool elements per seatIndex so the DOM is stable across frames.
    const pool = Object.create(null);   // seatIndex -> { root, elName, elStack, elPos, elBet, elState }
    const seatCoords = Object.create(null); // seatIndex -> { x, y, visible }
    let activeSeatIndex = -1;

    function fmt(n) {
        if (n === null || n === undefined) return '0';
        return String(n).replace(/\B(?=(\d{3})+(?!\d))/g, ',');
    }

    function createLabel(seatIndex) {
        const root = document.createElement('div');
        root.className = 'label';
        root.dataset.seat = String(seatIndex);

        root.innerHTML =
            '<div class="label-row label-row-top">' +
              '<span class="label-pos"></span>' +
              '<span class="label-name"></span>' +
            '</div>' +
            '<div class="label-row label-row-bot">' +
              '<span class="label-stack"></span>' +
              '<span class="label-bet"></span>' +
            '</div>' +
            '<div class="label-state"></div>';

        const entry = {
            root:    root,
            elName:  root.querySelector('.label-name'),
            elStack: root.querySelector('.label-stack'),
            elPos:   root.querySelector('.label-pos'),
            elBet:   root.querySelector('.label-bet'),
            elState: root.querySelector('.label-state'),
        };
        pool[seatIndex] = entry;
        layer.appendChild(root);
        return entry;
    }

    function applyStateClass(root, state) {
        root.classList.remove('is-active', 'is-folded', 'is-allin', 'is-seated', 'is-empty');
        switch (state) {
            case 'ACTIVE': root.classList.add('is-active'); break;
            case 'FOLDED': root.classList.add('is-folded'); break;
            case 'ALL_IN': root.classList.add('is-allin'); break;
            case 'SEATED': root.classList.add('is-seated'); break;
            default:       root.classList.add('is-empty'); break;
        }
    }

    function update(labels) {
        labels = labels || [];
        const seen = Object.create(null);

        for (let i = 0; i < labels.length; i++) {
            const L = labels[i] || {};
            const seatIndex = L.seatIndex;
            if (typeof seatIndex !== 'number') continue;
            seen[seatIndex] = true;

            const screen = L.screen || { x: 0, y: 0, visible: false };
            seatCoords[seatIndex] = { x: screen.x || 0, y: screen.y || 0, visible: !!screen.visible };

            const entry = pool[seatIndex] || createLabel(seatIndex);
            const root = entry.root;

            // Position
            const visible = !!screen.visible && L.state !== 'EMPTY';
            root.style.transform = 'translate(' + Math.round(screen.x || 0) + 'px,' + Math.round(screen.y || 0) + 'px)';
            root.style.opacity   = visible ? '' : '0';

            // State styling
            applyStateClass(root, L.state || 'EMPTY');

            // Active ring
            root.classList.toggle('is-turn', seatIndex === activeSeatIndex && L.state === 'ACTIVE');

            // Contents
            entry.elName.textContent  = L.name || '';
            entry.elStack.textContent = (typeof L.stack === 'number') ? '$' + fmt(L.stack) : '';
            if (L.posTag) {
                entry.elPos.textContent = L.posTag;
                entry.elPos.style.display = '';
            } else {
                entry.elPos.textContent = '';
                entry.elPos.style.display = 'none';
            }
            if (L.bet && L.bet > 0) {
                entry.elBet.textContent = '$' + fmt(L.bet);
                entry.elBet.style.display = '';
            } else {
                entry.elBet.textContent = '';
                entry.elBet.style.display = 'none';
            }

            // State line (only for special states)
            let stateText = '';
            if (L.state === 'FOLDED') stateText = (typeof t === 'function' ? t('actionFold') : 'Fold');
            else if (L.state === 'ALL_IN') stateText = (typeof t === 'function' ? t('actionAllIn') : 'All-in');
            entry.elState.textContent = stateText;
            entry.elState.style.display = stateText ? '' : 'none';
        }

        // Hide pool entries that weren't in this frame (seat left / empty).
        for (const k in pool) {
            if (!seen[k]) {
                pool[k].root.style.opacity = '0';
                pool[k].root.classList.remove('is-turn');
            }
        }
    }

    function setActive(seatIndex) {
        activeSeatIndex = (typeof seatIndex === 'number') ? seatIndex : -1;
        for (const k in pool) {
            const idx = Number(k);
            const el = pool[k].root;
            el.classList.toggle('is-turn', idx === activeSeatIndex && el.classList.contains('is-active'));
        }
    }

    function getSeatScreen(seatIndex) {
        return seatCoords[seatIndex] || null;
    }

    window.HUD = window.HUD || { modules: {} };
    window.HUD.modules = window.HUD.modules || {};
    window.HUD.modules.labels = {
        update:        update,
        setActive:     setActive,
        getSeatScreen: getSeatScreen,
    };
})();
