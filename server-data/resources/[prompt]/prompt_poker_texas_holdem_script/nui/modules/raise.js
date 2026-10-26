/* ============================================================
   Raise bar — draggable rail + numeric input + quick-bet chips
   Registers as window.HUD.modules.raise = {
     open(min,max,step), close(), nudge(delta)
   }
   Messages: poker:hudRaiseOpen / hudRaiseClose / hudRaiseNudge
   Callback: sendToGame('hudRaiseSet', { amount })
   ============================================================ */
(function () {
    'use strict';

    const layer = document.getElementById('hud-raise-bar');
    if (!layer) return;

    layer.classList.add('raise-bar', 'is-hidden');

    layer.innerHTML =
        '<div class="raise-amount-row">' +
          '<span class="raise-currency">$</span>' +
          '<input class="raise-input" type="number" inputmode="numeric" step="1" min="0" />' +
        '</div>' +
        '<div class="raise-track">' +
          '<span class="raise-edge raise-edge-min"></span>' +
          '<div class="raise-rail">' +
            '<div class="raise-fill"></div>' +
            '<div class="raise-thumb"></div>' +
          '</div>' +
          '<span class="raise-edge raise-edge-max"></span>' +
        '</div>' +
        '<div class="raise-chips">' +
          '<button class="raise-chip" data-chip="min"  type="button"></button>' +
          '<span class="raise-chip-sep">&middot;</span>' +
          '<button class="raise-chip" data-chip="half" type="button"></button>' +
          '<span class="raise-chip-sep">&middot;</span>' +
          '<button class="raise-chip" data-chip="pot"  type="button"></button>' +
          '<span class="raise-chip-sep">&middot;</span>' +
          '<button class="raise-chip" data-chip="max"  type="button"></button>' +
        '</div>';

    const elEdgeMin = layer.querySelector('.raise-edge-min');
    const elEdgeMax = layer.querySelector('.raise-edge-max');
    const elRail    = layer.querySelector('.raise-rail');
    const elFill    = layer.querySelector('.raise-fill');
    const elThumb   = layer.querySelector('.raise-thumb');
    const elInput   = layer.querySelector('.raise-input');
    const chips     = layer.querySelectorAll('.raise-chip');

    const state = { min: 0, max: 0, step: 1, amount: 0, open: false, editing: false };

    function fmt(n) {
        if (n === null || n === undefined) return '0';
        return String(n).replace(/\B(?=(\d{3})+(?!\d))/g, ',');
    }

    function labelFor(chip) {
        if (typeof t !== 'function') {
            return { min: 'Min', half: '½ Pot', pot: 'Pot', max: 'All-in' }[chip] || '';
        }
        switch (chip) {
            case 'min':  return t('actionMinRaise');
            case 'half': return t('actionHalfPot');
            case 'pot':  return t('actionPot');
            case 'max':  return t('actionAllIn');
        }
        return '';
    }

    function clamp(v) {
        if (v < state.min) v = state.min;
        if (v > state.max) v = state.max;
        return v;
    }

    function snap(v) {
        const s = state.step || 1;
        return Math.round(v / s) * s;
    }

    function renderRail() {
        const range = Math.max(1, state.max - state.min);
        const pct = Math.max(0, Math.min(100, ((state.amount - state.min) / range) * 100));
        elFill.style.width = pct + '%';
        elThumb.style.left = pct + '%';
    }

    function renderInput() {
        if (!state.editing) elInput.value = String(state.amount);
    }

    function renderEdges() {
        elEdgeMin.textContent = '$' + fmt(state.min);
        elEdgeMax.textContent = '$' + fmt(state.max);
    }

    function setAmount(v, notify) {
        const next = clamp(snap(v));
        const changed = next !== state.amount;
        state.amount = next;
        renderRail();
        renderInput();
        if (changed && notify && typeof sendToGame === 'function') {
            sendToGame('hudRaiseSet', { amount: state.amount });
        }
    }

    function refreshChipLabels() {
        chips.forEach(function (btn) {
            btn.textContent = labelFor(btn.dataset.chip);
        });
    }

    chips.forEach(function (btn) {
        btn.addEventListener('click', function (ev) {
            ev.preventDefault();
            ev.stopPropagation();
            const chip = btn.dataset.chip;
            let target = state.amount;
            switch (chip) {
                case 'min':  target = state.min; break;
                case 'max':  target = state.max; break;
                case 'half': target = state.min + Math.floor((state.max - state.min) * 0.5); break;
                case 'pot':  target = state.max; break;   // Lua may override with true pot value
            }
            setAmount(target, true);
        });
    });

    /* ── Drag on rail ────────────────────────────────────────── */
    let dragging = false;

    function amountFromClientX(clientX) {
        const rect = elRail.getBoundingClientRect();
        const w = rect.width || 1;
        const ratio = Math.max(0, Math.min(1, (clientX - rect.left) / w));
        const range = state.max - state.min;
        return state.min + ratio * range;
    }

    function onPointerDown(ev) {
        if (!state.open) return;
        if (state.max <= state.min) return;
        dragging = true;
        try { elRail.setPointerCapture(ev.pointerId); } catch (e) {}
        setAmount(amountFromClientX(ev.clientX), true);
        ev.preventDefault();
    }
    function onPointerMove(ev) {
        if (!dragging) return;
        setAmount(amountFromClientX(ev.clientX), true);
    }
    function onPointerUp(ev) {
        if (!dragging) return;
        dragging = false;
        try { elRail.releasePointerCapture(ev.pointerId); } catch (e) {}
    }
    elRail.addEventListener('pointerdown', onPointerDown);
    elRail.addEventListener('pointermove', onPointerMove);
    elRail.addEventListener('pointerup', onPointerUp);
    elRail.addEventListener('pointercancel', onPointerUp);

    /* ── Numeric input ───────────────────────────────────────── */
    elInput.addEventListener('focus', function () { state.editing = true; });
    elInput.addEventListener('blur', function () {
        state.editing = false;
        const v = parseInt(elInput.value, 10);
        if (isFinite(v)) setAmount(v, true);
        else renderInput();
    });
    elInput.addEventListener('input', function () {
        const v = parseInt(elInput.value, 10);
        if (!isFinite(v)) return;
        const next = clamp(snap(v));
        state.amount = next;
        renderRail();
        if (typeof sendToGame === 'function') {
            sendToGame('hudRaiseSet', { amount: state.amount });
        }
    });
    elInput.addEventListener('keydown', function (ev) {
        if (ev.key === 'Enter') { elInput.blur(); }
        else if (ev.key === 'Escape') { elInput.blur(); }
    });
    // Prevent mouse wheel on input from scrolling HUD AND let it nudge
    elInput.addEventListener('wheel', function (ev) {
        if (document.activeElement !== elInput) return;
        ev.preventDefault();
        const delta = ev.deltaY < 0 ? state.step : -state.step;
        setAmount(state.amount + delta, true);
    }, { passive: false });

    function open(min, max, step) {
        state.min    = Math.max(0, min || 0);
        state.max    = Math.max(state.min, max || 0);
        state.step   = Math.max(1, step || 1);
        state.amount = state.min;
        state.open   = true;
        state.editing = false;

        elInput.min = String(state.min);
        elInput.max = String(state.max);
        elInput.step = String(state.step);

        refreshChipLabels();
        renderEdges();
        renderInput();
        renderRail();
        layer.classList.remove('is-hidden');
        layer.classList.add('is-visible');
    }

    function close() {
        state.open = false;
        state.editing = false;
        if (document.activeElement === elInput) elInput.blur();
        layer.classList.remove('is-visible');
        layer.classList.add('is-hidden');
    }

    function nudge(delta) {
        if (!state.open) return;
        setAmount(state.amount + (delta || 0), true);
    }

    window.HUD = window.HUD || { modules: {} };
    window.HUD.modules = window.HUD.modules || {};
    window.HUD.modules.raise = { open: open, close: close, nudge: nudge };
})();
