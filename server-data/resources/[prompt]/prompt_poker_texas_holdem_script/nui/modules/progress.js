/* ============================================================
   Progress line — decision timer under hole cards
   Registers as window.HUD.modules.progress = { start(sec), stop() }
   Messages: poker:hudProgressStart { seconds } / poker:hudProgressStop
   ============================================================ */
(function () {
    'use strict';

    const layer = document.getElementById('hud-progress-line');
    if (!layer) return;

    layer.classList.add('progress-line');
    layer.innerHTML =
        '<div class="progress-track">' +
          '<div class="progress-fill"></div>' +
        '</div>';

    const elFill = layer.querySelector('.progress-fill');

    // Warning state timers (so we can cancel cleanly on stop/restart).
    let warnTimer = null;
    let dangerTimer = null;
    let fadeTimer = null;
    let tickTimer = null;       // first urgent-tick (20% remaining)
    let tickRepeatId = null;    // repeating tick interval

    // Shared AudioContext so we don't leak one per timer.
    let audioCtx = null;
    function getCtx() {
        if (audioCtx) return audioCtx;
        const Ctor = window.AudioContext || window.webkitAudioContext;
        if (!Ctor) return null;
        try { audioCtx = new Ctor(); } catch (e) { audioCtx = null; }
        return audioCtx;
    }

    // Short urgent beep via WebAudio — no asset file needed.
    function playTick(freq) {
        const ctx = getCtx();
        if (!ctx) return;
        if (ctx.state === 'suspended') { try { ctx.resume(); } catch (e) {} }
        const osc  = ctx.createOscillator();
        const gain = ctx.createGain();
        osc.type = 'square';
        osc.frequency.value = freq || 880;
        // Attack → decay envelope to avoid click + be audible at low volume.
        const now = ctx.currentTime;
        gain.gain.setValueAtTime(0.0001, now);
        gain.gain.exponentialRampToValueAtTime(0.22, now + 0.01);
        gain.gain.exponentialRampToValueAtTime(0.0001, now + 0.14);
        osc.connect(gain).connect(ctx.destination);
        osc.start(now);
        osc.stop(now + 0.16);
    }

    function clearTimers() {
        if (warnTimer)     { clearTimeout(warnTimer);     warnTimer = null; }
        if (dangerTimer)   { clearTimeout(dangerTimer);   dangerTimer = null; }
        if (fadeTimer)     { clearTimeout(fadeTimer);     fadeTimer = null; }
        if (tickTimer)     { clearTimeout(tickTimer);     tickTimer = null; }
        if (tickRepeatId)  { clearInterval(tickRepeatId); tickRepeatId = null; }
    }

    function start(seconds) {
        const secs = Math.max(0.5, seconds || 30);
        clearTimers();

        // Reset instantly to 100% width with no transition, then start drain.
        elFill.classList.remove('is-warn', 'is-danger');
        elFill.style.transition = 'none';
        elFill.style.width = '100%';
        // Force reflow so the transition below actually animates.
        // eslint-disable-next-line no-unused-expressions
        elFill.offsetWidth;

        elFill.style.transition = 'width ' + secs + 's linear, background 220ms ease-out';
        elFill.style.width = '0%';

        layer.classList.remove('is-hidden');
        layer.classList.add('is-visible');

        // Color state ramps (CSS transitions handle the actual tween).
        const msToHalf   = secs * 1000 * 0.5;
        const msToDanger = secs * 1000 * 0.85;
        const msToTick   = secs * 1000 * 0.80;   // 20% remaining
        warnTimer = setTimeout(function () {
            elFill.classList.add('is-warn');
        }, msToHalf);
        dangerTimer = setTimeout(function () {
            elFill.classList.add('is-danger');
        }, msToDanger);
        tickTimer = setTimeout(function () {
            playTick(880);
            // Keep ticking every second so the urgency escalates until expiry.
            tickRepeatId = setInterval(function () { playTick(1040); }, 1000);
        }, msToTick);
    }

    function stop() {
        clearTimers();
        layer.classList.remove('is-visible');
        layer.classList.add('is-hidden');
        // Fade out then freeze width so we don't see a final snap.
        fadeTimer = setTimeout(function () {
            elFill.style.transition = 'none';
            elFill.style.width = '0%';
            elFill.classList.remove('is-warn', 'is-danger');
        }, 260);
    }

    window.HUD = window.HUD || { modules: {} };
    window.HUD.modules = window.HUD.modules || {};
    window.HUD.modules.progress = { start: start, stop: stop };
})();
