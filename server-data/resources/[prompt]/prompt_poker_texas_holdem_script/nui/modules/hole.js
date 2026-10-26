/* ============================================================
   Hole cards — bottom-right, always on screen while seated
   Registers as window.HUD.modules.holeCards = {
     setCards(cards), peek(on)
   }
   Messages: poker:hudHoleCards { cards: [{suit,value}, ...] }
             poker:hudPeek      { on }
   ============================================================ */
(function () {
    'use strict';

    const layer = document.getElementById('hud-hole-cards');
    if (!layer) return;

    layer.classList.add('hole-cards');
    layer.innerHTML =
        '<div class="hole-card" data-slot="1">' +
          '<span class="hole-card-rank"></span>' +
          '<span class="hole-card-suit"></span>' +
        '</div>' +
        '<div class="hole-card" data-slot="2">' +
          '<span class="hole-card-rank"></span>' +
          '<span class="hole-card-suit"></span>' +
        '</div>';

    const slots = [
        layer.querySelector('[data-slot="1"]'),
        layer.querySelector('[data-slot="2"]'),
    ];

    // Accepts short ('H','D','S','C') and long ('hearts',...) suit codes.
    const SUIT_GLYPH = {
        h: '♥', d: '♦', c: '♣', s: '♠',
        hearts: '♥', diamonds: '♦', clubs: '♣', spades: '♠',
    };
    const SUIT_COLOR = {
        h: 'red', d: 'red', c: 'black', s: 'black',
        hearts: 'red', diamonds: 'red', clubs: 'black', spades: 'black',
    };
    const RANK_LABEL  = {
        '2':'2','3':'3','4':'4','5':'5','6':'6','7':'7','8':'8','9':'9','10':'10',
        'J':'J','Q':'Q','K':'K','A':'A',
    };

    function normalizeCard(c) {
        if (!c) return null;
        let suit = (c.suit || '').toLowerCase();
        const rank = String(c.value || c.rank || '').toUpperCase();
        if (!suit || !rank) return null;
        // Single-letter codes win; long names also handled via the map above.
        return { suit: suit, rank: rank };
    }

    function clear() {
        slots.forEach(function (slot) {
            slot.classList.remove('is-filled', 'suit-red', 'suit-black');
            slot.querySelector('.hole-card-rank').textContent = '';
            slot.querySelector('.hole-card-suit').textContent = '';
        });
        layer.classList.remove('is-filled');
    }

    function setCards(cards) {
        cards = cards || [];
        clear();
        if (cards.length === 0) return;
        layer.classList.add('is-filled');
        for (let i = 0; i < 2; i++) {
            const norm = normalizeCard(cards[i]);
            const slot = slots[i];
            if (!norm) continue;
            slot.classList.add('is-filled');
            slot.classList.add('suit-' + (SUIT_COLOR[norm.suit] || 'black'));
            slot.querySelector('.hole-card-rank').textContent = RANK_LABEL[norm.rank] || norm.rank;
            slot.querySelector('.hole-card-suit').textContent = SUIT_GLYPH[norm.suit] || '';
        }
    }

    function peek(on) {
        layer.classList.toggle('is-peek', !!on);
    }

    window.HUD = window.HUD || { modules: {} };
    window.HUD.modules = window.HUD.modules || {};
    window.HUD.modules.holeCards = { setCards: setCards, peek: peek, clear: clear };
})();
