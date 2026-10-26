/* =============================================
   Texas Hold'em Poker NUI — Game Controller
   ============================================= */

// ── State ────────────────────────────────────────
let currentState = null;
let currentHand = [];
let timerInterval = null;
let timerTotal = 0;
let timerRemaining = 0;
let currentRaiseMin = 0;
let currentRaiseMax = 0;
let currentRaiseAmount = 0;
let currentBetStep = 0;
let buyinMin = 0;
let buyinMax = 0;
let notifTimeout = null;
let isMockMode = false;
let isReady = false;
let profileEnabled = false;

// Locale strings pushed once by Lua on boot (poker:setLocale). Every
// render reads from window.L. If a key is missing we fall back to the
// key name so nothing silently breaks.
window.L = window.L || {};
window.KEYS = window.KEYS || {};
function t(key, ...args) {
    let s = window.L[key];
    if (s === undefined) return key;
    if (args.length === 0) return s;
    // Lua-style %s / %d → JS replace, in order
    let i = 0;
    return s.replace(/%[sd]/g, () => (args[i++] !== undefined ? String(args[i - 1]) : ''));
}

// ── Suit/Card Helpers ────────────────────────────
const SUIT_SYMBOLS = { S: '\u2660', H: '\u2665', D: '\u2666', C: '\u2663' };
const SUIT_COLORS  = { S: 'white', H: 'red', D: 'red', C: 'white' };
const VALUE_DISPLAY = {
    '2':'2','3':'3','4':'4','5':'5','6':'6','7':'7','8':'8','9':'9',
    '10':'10','J':'J','Q':'Q','K':'K','A':'A'
};

// ── DOM Refs ─────────────────────────────────────
const app            = document.getElementById('poker-app');
const gameView       = document.getElementById('game-view');
const tableInfo      = document.getElementById('table-info');
const buyinDialog    = document.getElementById('buyin-dialog');
const actionPanel    = document.getElementById('action-panel');
const resultOverlay  = document.getElementById('result-overlay');
const notification   = document.getElementById('notification');
const potAmount      = document.getElementById('pot-amount');
const gamePhase      = document.getElementById('game-phase');
const timerBar       = document.getElementById('timer-bar');
const communityCards = document.getElementById('community-cards');
const playerHand     = document.getElementById('player-hand');

// ── NUI Communication ────────────────────────────
// In FiveM: POST to the resource's NUI callback.
// In a browser (test.html host): relay to the parent window so the
// multi-player harness can react to player actions.
function _getTestPid() {
    try {
        var qs = new URLSearchParams(window.location.search);
        return qs.get('pid') || '';
    } catch (e) { return ''; }
}

function sendToGame(endpoint, data) {
    if (typeof GetParentResourceName === 'function') {
        fetch('https://' + GetParentResourceName() + '/' + endpoint, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(data || {})
        }).catch(function() {});
        return;
    }
    // Browser test mode
    console.log('[MOCK] ->', endpoint, data);
    if (window.parent && window.parent !== window) {
        try {
            window.parent.postMessage({
                _fromPlayer: true,
                pid: _getTestPid(),
                endpoint: endpoint,
                data: data || {}
            }, '*');
        } catch (e) { /* cross-origin — ignore */ }
    }
}

function openPlayerProfile(serverId) {
    if (!serverId) return;
    sendToGame('profile:viewPlayer', { serverId: serverId });
}

// Toggle scripted camera focus between overview (behind player) and close-up
var camFocused = false;
function toggleCamFocus() {
    camFocused = !camFocused;
    var btn = document.getElementById('btn-focus');
    if (btn) btn.classList.toggle('is-active', camFocused);
    sendToGame('toggleCamFocus', {});
}

// Seated NUI uses mouse-only focus so chat/voice/map keys still work.
// Number inputs request keyboard on focus and release on blur so users can type.
function wireKeyboardFocus(id) {
    var el = document.getElementById(id);
    if (!el) return;
    el.addEventListener('focus', function() { sendToGame('setKeyboardFocus', { on: true }); });
    el.addEventListener('blur',  function() { sendToGame('setKeyboardFocus', { on: false }); });
}
document.addEventListener('DOMContentLoaded', function() {
    wireKeyboardFocus('raise-input');
    wireKeyboardFocus('buyin-amount');
});

// ── Sound Player ─────────────────────────────────
var soundCache = {};

function playSoundFile(file) {
    var path = '../mp3/' + file + '.mp3';
    if (!soundCache[file]) {
        soundCache[file] = new Audio(path);
        soundCache[file].volume = 0.5;
    }
    var audio = soundCache[file];
    audio.currentTime = 0;
    audio.play().catch(function() {});
}

function playSound(type) {
    // placeholder for NUI-side sound triggers (native sounds handled in Lua)
}

// ── Message Handler ──────────────────────────────
window.addEventListener('message', function(event) {
    var data = event.data;
    if (!data || !data.action) return;

    switch (data.action) {
        case 'poker:setLocale':
            if (data.strings && typeof data.strings === 'object') {
                window.L = data.strings;
            }
            break;
        case 'poker:config':
            profileEnabled = data.profileEnabled === true;
            if (data.keys && typeof data.keys === 'object') {
                window.KEYS = data.keys;
            }
            break;
        case 'poker:show':
            showApp();
            break;
        case 'poker:hide':
            hideApp();
            break;
        case 'poker:setHand':
            setHand(data.cards);
            break;
        case 'poker:clearHand':
            clearHand();
            break;
        case 'poker:stateUpdate':
            handleStateUpdate(data.state);
            break;
        case 'poker:yourTurn':
            showActionPanel(data);
            break;
        case 'poker:roundEnd':
            showResults(data);
            break;
        case 'poker:playerActed':
            var actorName = 'Player';
            if (currentState && currentState.players) {
                for (var p = 0; p < currentState.players.length; p++) {
                    if (currentState.players[p].seatIndex === data.seatIndex) {
                        actorName = currentState.players[p].name;
                        break;
                    }
                }
            }
            showNotification(actorName + ' ' + formatAction(data.playerAction, data.amount));
            playSound(data.playerAction);
            break;
        case 'poker:gameStart':
            if (data.state) handleStateUpdate(data.state);
            showNotification('New hand starting...');
            playSound('deal');
            break;
        case 'poker:tableInfo':
            showTableInfo(data);
            break;
        case 'poker:playSound':
            if (data.file) playSoundFile(data.file);
            break;
        case 'poker:notification':
            showNotification(data.text);
            break;
        case 'poker:legacyToggle':
            document.body.classList.toggle('legacy-hidden');
            legacyUserForced = document.body.classList.contains('legacy-hidden') ? false : true;
            break;
    }
});

// Auto-hide policy for the legacy table panel. During active play the
// panel obstructs the table view — the immersive hole-cards + action
// strip are sufficient. On IDLE/ROUND_END we bring it back so the
// player can use the ready button / see the lobby roster.
var legacyUserForced = false; // true = player pressed TAB to force visible
function applyLegacyAutoHide(phase) {
    // Server never sets 'ROUND_END' — it uses 'SHOWDOWN' for the reveal
    // phase. Include SHOWDOWN in the auto-show list so the result overlay
    // (which lives inside the legacy panel) is reachable.
    if (phase === 'IDLE' || phase === 'ROUND_END' || phase === 'SHOWDOWN' || !phase) {
        document.body.classList.remove('legacy-hidden');
        legacyUserForced = false;
    } else if (!legacyUserForced) {
        document.body.classList.add('legacy-hidden');
    }
}

// ── Key binding: ESC to close ────────────────────
window.addEventListener('keydown', function(e) {
    if (e.key === 'Escape') {
        hideApp();
        sendToGame('closeUI', {});
    }
});

// ── Show / Hide ──────────────────────────────────
function showApp() {
    app.style.display = 'block';
    tableInfo.style.display = 'none';
    buyinDialog.style.display = 'none';
    gameView.style.display = 'block';
}

function hideApp() {
    app.style.display = 'none';
    hideActionPanel();
    resultOverlay.style.display = 'none';
    // Clear stale card displays
    clearHand();
    renderCommunityCards([]);
}

// ── Table Info (Lobby) ───────────────────────────
function showTableInfo(data) {
    app.style.display = 'block';
    gameView.style.display = 'none';
    tableInfo.style.display = 'block';

    document.getElementById('info-table-name').textContent = data.tableName || 'Table 1';
    document.getElementById('info-blinds').textContent = '$' + (data.smallBlind || 10) + ' / $' + (data.bigBlind || 20);
    document.getElementById('info-buyin').textContent = '$' + (data.minBuyin || 200) + ' - $' + (data.maxBuyin || 2000);
    document.getElementById('info-players').textContent = (data.playerCount || 0) + ' / ' + (data.maxPlayers || 8);

    buyinMin = data.minBuyin || 200;
    buyinMax = data.maxBuyin || 2000;
    buyinStep = data.buyInStep || 500;
}

function onJoinTable() {
    showBuyinDialog(buyinMin, buyinMax, buyinStep);
}

// ── Buy-in Dialog ────────────────────────────────
var buyinStep = 500;

function snapToStep(val, step, min, max) {
    if (!step || step <= 0) return clamp(val, min, max);
    var snapped = Math.round(val / step) * step;
    if (snapped < min) snapped = min;
    if (snapped > max) snapped = max;
    return snapped;
}

function showBuyinDialog(min, max, step) {
    buyinMin = min;
    buyinMax = max;
    buyinStep = step || 500;
    buyinDialog.style.display = 'flex';

    document.getElementById('buyin-min').textContent = min;
    document.getElementById('buyin-max').textContent = max;

    var slider = document.getElementById('buyin-slider');
    slider.min = min;
    slider.max = max;
    slider.step = buyinStep;
    slider.value = snapToStep(Math.floor((min + max) / 2), buyinStep, min, max);

    document.getElementById('buyin-amount').value = slider.value;
}

function closeBuyin() {
    buyinDialog.style.display = 'none';
}

function onBuyinSlider(val) {
    var snapped = snapToStep(parseInt(val) || buyinMin, buyinStep, buyinMin, buyinMax);
    document.getElementById('buyin-slider').value = snapped;
    document.getElementById('buyin-amount').value = snapped;
}

function onBuyinInput(val) {
    var snapped = snapToStep(parseInt(val) || buyinMin, buyinStep, buyinMin, buyinMax);
    document.getElementById('buyin-slider').value = snapped;
    document.getElementById('buyin-amount').value = snapped;
}

function setBuyinMin() {
    document.getElementById('buyin-slider').value = buyinMin;
    document.getElementById('buyin-amount').value = buyinMin;
}

function setBuyinMax() {
    document.getElementById('buyin-slider').value = buyinMax;
    document.getElementById('buyin-amount').value = buyinMax;
}

function confirmBuyin() {
    var amount = parseInt(document.getElementById('buyin-amount').value) || buyinMin;
    amount = snapToStep(amount, buyinStep, buyinMin, buyinMax);
    sendToGame('buyIn', { amount: amount });
    closeBuyin();
    tableInfo.style.display = 'none';
    gameView.style.display = 'block';
}

// ── State Update ─────────────────────────────────
function handleStateUpdate(state) {
    if (!state) return;
    currentState = state;

    applyLegacyAutoHide(state.phase);

    gamePhase.textContent = formatPhase(state.phase);
    renderPot(state.pot || 0);
    renderCommunityCards(state.communityCards || []);
    renderPlayers(state.players || [], state.dealerSeat, state.activeSeat, state.mySeatIndex, state.totalSeats);

    if (state.phase === 'IDLE' || state.phase === 'ROUND_END') {
        hideActionPanel();
    }

    // Show/hide Ready button (IDLE phase only)
    var readyBtn = document.getElementById('btn-ready');
    if (readyBtn) {
        if (state.phase === 'IDLE') {
            readyBtn.style.display = 'inline-block';
            updateReadyButton();
        } else {
            readyBtn.style.display = 'none';
            // Reset ready state when game starts
            if (state.phase !== 'IDLE') {
                isReady = false;
            }
        }
    }
}

function formatPhase(phase) {
    var map = {
        IDLE: 'Waiting', STARTING: 'Starting', DEALING: 'Dealing',
        PREFLOP: 'Pre-Flop', FLOP: 'Flop', TURN: 'Turn',
        RIVER: 'River', SHOWDOWN: 'Showdown', ROUND_END: 'Round End'
    };
    return map[phase] || phase || '';
}

// ── Ready System ────────────────────────────────
function toggleReady() {
    isReady = !isReady;
    if (isReady) {
        sendToGame('readyUp', {});
    } else {
        sendToGame('unready', {});
    }
    updateReadyButton();
}

function updateReadyButton() {
    var btn = document.getElementById('btn-ready');
    if (!btn) return;
    if (isReady) {
        btn.textContent = 'Not Ready';
        btn.classList.remove('btn-gold');
        btn.classList.add('btn-secondary');
    } else {
        btn.textContent = 'Ready';
        btn.classList.remove('btn-secondary');
        btn.classList.add('btn-gold');
    }
}

// ── Pot ──────────────────────────────────────────
function renderPot(amount) {
    potAmount.textContent = '$' + formatNumber(amount);
}

// ── Community Cards ──────────────────────────────
function renderCommunityCards(cards) {
    for (var i = 0; i < 5; i++) {
        var slot = document.getElementById('cc-' + i);
        slot.innerHTML = '';
        if (cards && i < cards.length && cards[i]) {
            var cardEl = createCardElement(cards[i], false);
            cardEl.classList.add('card-deal');
            slot.appendChild(cardEl);
        }
    }
}

// ── Player Hand ──────────────────────────────────
function setHand(cards) {
    currentHand = cards || [];
    renderHand(currentHand);
    if (cards && cards.length > 0) playSound('deal');
}

function renderHand(cards) {
    for (var i = 0; i < 2; i++) {
        var slot = document.getElementById('hand-' + i);
        slot.innerHTML = '';
        if (cards && i < cards.length && cards[i]) {
            var cardEl = createCardElement(cards[i], false);
            cardEl.classList.add('card-deal');
            slot.appendChild(cardEl);
        }
    }
}

function clearHand() {
    currentHand = [];
    renderHand([]);
}

// ── Players ──────────────────────────────────────
function renderPlayers(players, dealerSeat, activeSeat, mySeatIndex, totalSeats) {
    // Build lookup by seatIndex
    var seatMap = {};
    for (var p = 0; p < players.length; p++) {
        seatMap[players[p].seatIndex] = players[p];
    }

    var maxSeats = totalSeats || 8;

    for (var i = 0; i < 8; i++) {
        var seatEl = document.getElementById('seat-' + i);
        seatEl.innerHTML = '';

        // Hide seats beyond the table's actual seat count
        if (i >= maxSeats) {
            seatEl.style.display = 'none';
            continue;
        }
        seatEl.style.display = '';

        var player = seatMap[i];

        if (!player || player.state === 'EMPTY') {
            seatEl.innerHTML = '<div class="empty-seat"><div class="empty-seat-label">Empty</div></div>';
            continue;
        }

        var box = document.createElement('div');
        box.className = 'player-box';

        if (player.state === 'FOLDED') box.classList.add('is-folded');
        if (player.state === 'ALL_IN') box.classList.add('is-allin');
        if (i === activeSeat) box.classList.add('is-active');
        if (i === mySeatIndex) box.classList.add('is-self');

        // Profile click: only for other players when profile system is enabled
        if (profileEnabled && i !== mySeatIndex && player.playerId) {
            box.classList.add('is-clickable');
            box.title = 'View profile';
            (function(targetId) {
                box.addEventListener('click', function() {
                    openPlayerProfile(targetId);
                });
            })(player.playerId);
        }

        // Badge
        if (i === dealerSeat) {
            box.innerHTML += '<div class="player-badge badge-dealer">D</div>';
        }
        // Find SB/BB: dealer+1 = SB, dealer+2 = BB (simplified)
        var sbSeat = findNextOccupiedSeat(seatMap, dealerSeat, 1);
        var bbSeat = findNextOccupiedSeat(seatMap, dealerSeat, 2);
        if (i === sbSeat && i !== dealerSeat) {
            box.innerHTML += '<div class="player-badge badge-sb">SB</div>';
        } else if (i === bbSeat && i !== dealerSeat) {
            box.innerHTML += '<div class="player-badge badge-bb">BB</div>';
        }

        // Name
        var nameEl = document.createElement('div');
        nameEl.className = 'player-name';
        nameEl.textContent = player.name || 'Player';
        box.appendChild(nameEl);

        // Chips
        var chipsEl = document.createElement('div');
        chipsEl.className = 'player-chips';
        chipsEl.textContent = '$' + formatNumber(player.chips || 0);
        box.appendChild(chipsEl);

        // Bet
        var betEl = document.createElement('div');
        betEl.className = 'player-bet';
        betEl.textContent = (player.bet && player.bet > 0) ? 'Bet: $' + formatNumber(player.bet) : '';
        box.appendChild(betEl);

        // State label / ready indicator
        if (player.state === 'FOLDED' || player.state === 'ALL_IN' || player.state === 'SITTING_OUT') {
            var stateEl = document.createElement('div');
            stateEl.className = 'player-state-label';
            if (player.state === 'FOLDED') { stateEl.classList.add('folded'); stateEl.textContent = 'Folded'; }
            if (player.state === 'ALL_IN') { stateEl.classList.add('allin'); stateEl.textContent = 'All-In'; }
            if (player.state === 'SITTING_OUT') { stateEl.textContent = 'Sitting Out'; }
            box.appendChild(stateEl);
        } else if (currentState && currentState.phase === 'IDLE' && player.state === 'SEATED') {
            var readyEl = document.createElement('div');
            readyEl.className = 'player-state-label';
            if (player.ready) {
                readyEl.classList.add('ready');
                readyEl.textContent = 'Ready';
            } else {
                readyEl.textContent = 'Not Ready';
            }
            box.appendChild(readyEl);
        }

        seatEl.appendChild(box);
    }
}

function findNextOccupiedSeat(seatMap, fromSeat, steps) {
    var seat = fromSeat;
    var count = 0;
    for (var s = 0; s < 16; s++) {
        seat = (seat + 1) % 8;
        if (seatMap[seat] && seatMap[seat].state !== 'EMPTY') {
            count++;
            if (count === steps) return seat;
        }
    }
    return -1;
}

// ── Action Panel ─────────────────────────────────
function showActionPanel(data) {
    var validActions = data.validActions || [];
    var callAmount = data.callAmount || 0;
    var minRaise = data.minRaise || 0;
    var maxRaise = data.maxRaise || 0;
    var timer = data.timer || 30;

    currentRaiseMin = minRaise;
    currentRaiseMax = maxRaise;
    currentRaiseAmount = minRaise;
    currentBetStep = data.betStep || 0;

    // Fold
    document.getElementById('btn-fold').style.display = validActions.indexOf('fold') >= 0 ? '' : 'none';

    // Check
    document.getElementById('btn-check').style.display = validActions.indexOf('check') >= 0 ? '' : 'none';

    // Call
    var btnCall = document.getElementById('btn-call');
    if (validActions.indexOf('call') >= 0) {
        btnCall.style.display = '';
        document.getElementById('call-amount').textContent = '$' + formatNumber(callAmount);
    } else {
        btnCall.style.display = 'none';
    }

    // Raise
    var btnRaise = document.getElementById('btn-raise');
    var raiseControls = document.getElementById('raise-controls');
    if (validActions.indexOf('raise') >= 0) {
        btnRaise.style.display = '';
        raiseControls.style.display = 'flex';
        var slider = document.getElementById('raise-slider');
        slider.min = minRaise;
        slider.max = maxRaise;
        if (currentBetStep > 0) slider.step = currentBetStep;
        var initRaise = snapToStep(minRaise, currentBetStep, minRaise, maxRaise);
        slider.value = initRaise;
        currentRaiseAmount = initRaise;
        document.getElementById('raise-input').value = initRaise;
        document.getElementById('raise-display-amount').textContent = '$' + formatNumber(initRaise);
    } else {
        btnRaise.style.display = 'none';
        raiseControls.style.display = 'none';
    }

    actionPanel.style.display = 'block';
    startTimer(timer);
    playSound('timer_warning');
}

function hideActionPanel() {
    actionPanel.style.display = 'none';
    stopTimer();
}

function doAction(action) {
    var data = { action: action };
    if (action === 'raise') {
        data.amount = currentRaiseAmount;
    }
    sendToGame('playerAction', data);
    hideActionPanel();
    playSound(action);
}

// Raise slider/input
function onRaiseSlider(val) {
    currentRaiseAmount = snapToStep(parseInt(val) || currentRaiseMin, currentBetStep, currentRaiseMin, currentRaiseMax);
    document.getElementById('raise-input').value = currentRaiseAmount;
    document.getElementById('raise-display-amount').textContent = '$' + formatNumber(currentRaiseAmount);
}

function onRaiseInput(val) {
    currentRaiseAmount = snapToStep(parseInt(val) || currentRaiseMin, currentBetStep, currentRaiseMin, currentRaiseMax);
    document.getElementById('raise-slider').value = currentRaiseAmount;
    document.getElementById('raise-display-amount').textContent = '$' + formatNumber(currentRaiseAmount);
}

function setRaiseMin() {
    currentRaiseAmount = currentRaiseMin;
    document.getElementById('raise-slider').value = currentRaiseMin;
    document.getElementById('raise-input').value = currentRaiseMin;
    document.getElementById('raise-display-amount').textContent = '$' + formatNumber(currentRaiseMin);
}

function setRaiseMax() {
    currentRaiseAmount = currentRaiseMax;
    document.getElementById('raise-slider').value = currentRaiseMax;
    document.getElementById('raise-input').value = currentRaiseMax;
    document.getElementById('raise-display-amount').textContent = '$' + formatNumber(currentRaiseMax);
}

// ── Timer ────────────────────────────────────────
function startTimer(seconds) {
    stopTimer();
    timerTotal = seconds;
    timerRemaining = seconds;
    timerBar.style.width = '100%';
    timerBar.classList.remove('timer-warning');

    timerInterval = setInterval(function() {
        timerRemaining -= 0.1;
        if (timerRemaining <= 0) {
            timerRemaining = 0;
            stopTimer();
            // Auto-fold on timeout
            doAction('fold');
            return;
        }

        var pct = (timerRemaining / timerTotal) * 100;
        timerBar.style.width = pct + '%';

        if (timerRemaining <= 5 && !timerBar.classList.contains('timer-warning')) {
            timerBar.classList.add('timer-warning');
            playSound('timer_warning');
        }
    }, 100);
}

function stopTimer() {
    if (timerInterval) {
        clearInterval(timerInterval);
        timerInterval = null;
    }
}

// ── Results ──────────────────────────────────────
function showResults(data) {
    // Force the legacy panel visible — the result overlay lives inside it.
    document.body.classList.remove('legacy-hidden');
    legacyUserForced = false;
    app.style.display = 'block';

    var winnersDiv = document.getElementById('result-winners');
    winnersDiv.innerHTML = '';

    // Server sends both winners and losing showdown hands (for transparency).
    // Split them so the Winner overlay doesn't overflow: winners get the big
    // card render, losers go in a compact "Also shown" row below.
    var allEntries = data.winners || [];
    var winners = [];
    var losers  = [];
    for (var wi = 0; wi < allEntries.length; wi++) {
        var ent = allEntries[wi];
        if ((ent.amount || ent.winAmount || 0) > 0) winners.push(ent);
        else losers.push(ent);
    }
    if (winners.length === 0) { winners = allEntries; losers = []; }

    for (var i = 0; i < winners.length; i++) {
        var w = winners[i];
        var entry = document.createElement('div');
        entry.className = 'result-winner-entry';

        entry.innerHTML =
            '<div class="result-winner-name">' + escapeHtml(w.name) + '</div>' +
            '<div class="result-winner-hand">' + escapeHtml(w.hand || '') + '</div>' +
            '<div class="result-winner-amount">+$' + formatNumber(w.amount || 0) + '</div>';

        if (w.cards && w.cards.length > 0) {
            var cardsDiv = document.createElement('div');
            cardsDiv.className = 'result-winner-cards';
            for (var c = 0; c < w.cards.length; c++) {
                var cardEl = createCardElement(w.cards[c], false);
                cardEl.classList.add('card-winner');
                cardsDiv.appendChild(cardEl);
            }
            entry.appendChild(cardsDiv);
        }

        winnersDiv.appendChild(entry);
    }

    if (losers.length > 0) {
        var losersWrap = document.createElement('div');
        losersWrap.className = 'result-losers';
        losersWrap.innerHTML = '<div class="result-losers-title">Also shown</div>';

        var losersList = document.createElement('div');
        losersList.className = 'result-losers-list';

        for (var li = 0; li < losers.length; li++) {
            var l = losers[li];
            var row = document.createElement('div');
            row.className = 'result-loser-row';

            var miniCards = '';
            var loserCards = l.holeCards || l.cards || [];
            if (loserCards.length > 0) {
                for (var lc = 0; lc < loserCards.length; lc++) {
                    var card = loserCards[lc];
                    var suit = card && card.suit ? card.suit : '';
                    var val  = card && card.value ? (VALUE_DISPLAY[card.value] || card.value) : '?';
                    var sym  = SUIT_SYMBOLS[suit] || '?';
                    var redC = (suit === 'H' || suit === 'D') ? ' loser-mini-red' : '';
                    miniCards +=
                        '<span class="result-loser-mini' + redC + '">' +
                            escapeHtml(val) + sym +
                        '</span>';
                }
            }

            row.innerHTML =
                '<span class="result-loser-name">' + escapeHtml(l.name) + '</span>' +
                '<span class="result-loser-cards">' + miniCards + '</span>' +
                '<span class="result-loser-hand">' + escapeHtml(l.hand || '') + '</span>';
            losersList.appendChild(row);
        }
        losersWrap.appendChild(losersList);
        winnersDiv.appendChild(losersWrap);
    }

    resultOverlay.style.display = 'flex';
    playSound('win');
}

function dismissResults() {
    resultOverlay.style.display = 'none';
}

// ── Notifications ────────────────────────────────
function showNotification(text) {
    notification.textContent = text;
    notification.style.display = 'block';
    if (notifTimeout) clearTimeout(notifTimeout);
    notifTimeout = setTimeout(function() {
        notification.style.display = 'none';
    }, 2500);
}

function formatAction(action, amount) {
    switch (action) {
        case 'fold':  return 'folded';
        case 'check': return 'checked';
        case 'call':  return 'called $' + formatNumber(amount || 0);
        case 'raise': return 'raised to $' + formatNumber(amount || 0);
        case 'allin': return 'went all-in for $' + formatNumber(amount || 0);
        default:      return action || '';
    }
}

// ── Card Element Factory ─────────────────────────
function createCardElement(card, faceDown) {
    var el = document.createElement('div');
    el.className = 'card';

    if (faceDown || !card) {
        el.classList.add('card-back');
        return el;
    }

    el.classList.add('card-face');
    var colorClass = (card.suit === 'H' || card.suit === 'D') ? 'card-red' : 'card-white';
    el.classList.add(colorClass);

    var val = VALUE_DISPLAY[card.value] || card.value || '?';
    var suitSym = SUIT_SYMBOLS[card.suit] || '?';

    // Top-left corner
    el.innerHTML =
        '<div class="card-corner card-corner-tl"><span>' + val + '</span><span>' + suitSym + '</span></div>' +
        '<div class="card-value">' + val + '</div>' +
        '<div class="card-suit">' + suitSym + '</div>' +
        '<div class="card-corner card-corner-br"><span>' + val + '</span><span>' + suitSym + '</span></div>';

    return el;
}

// ── Utility ──────────────────────────────────────
function formatNumber(n) {
    if (n === null || n === undefined) return '0';
    return n.toString().replace(/\B(?=(\d{3})+(?!\d))/g, ',');
}

function clamp(v, min, max) {
    return Math.max(min, Math.min(max, v));
}

function escapeHtml(str) {
    var d = document.createElement('div');
    d.textContent = str;
    return d.innerHTML;
}

function randomCard() {
    var values = ['2','3','4','5','6','7','8','9','10','J','Q','K','A'];
    var suits = ['S','H','D','C'];
    return { value: values[Math.floor(Math.random() * values.length)], suit: suits[Math.floor(Math.random() * suits.length)] };
}

function randomName() {
    var names = ['James','Maria','Carlos','Yuki','Alex','Sofia','Marcus','Luna','Ravi','Elena','Tobias','Nadia'];
    return names[Math.floor(Math.random() * names.length)];
}


/* =============================================
   Mock Test System (browser only)
   ============================================= */
(function initMock() {
    if (typeof GetParentResourceName === 'function') return;
    // Skip mock panel in iframe mode (test.html manages the game)
    if (window.parent !== window) return;
    isMockMode = true;

    var mockPanel = document.getElementById('mock-panel');
    mockPanel.style.display = 'block';

    // Adjust app position for mock panel
    app.style.right = '260px';
    app.style.left = 'auto';
    app.style.transform = 'none';
    app.style.bottom = '24px';
})();

var mockPlayers = [];
var mockCommunity = [];
var mockPot = 0;
var mockDealer = 0;
var mockActive = -1;
var mockMySeat = 6;

function toggleMockPanel() {
    document.getElementById('mock-panel').classList.toggle('collapsed');
}

function sendMockMessage(data) {
    window.postMessage(data, '*');
}

function mockShow() {
    sendMockMessage({ action: 'poker:show' });
}

function mockHide() {
    sendMockMessage({ action: 'poker:hide' });
}

function mockTableInfo() {
    sendMockMessage({
        action: 'poker:tableInfo',
        tableName: 'High Roller Table',
        smallBlind: 25,
        bigBlind: 50,
        minBuyin: 500,
        maxBuyin: 5000,
        playerCount: 3,
        maxPlayers: 8
    });
}

function mockBuyin() {
    showApp();
    showBuyinDialog(500, 5000);
}

function mockPhase(phase) {
    mockUpdateState(phase);
}

function mockAddPlayers(count) {
    mockPlayers = [];
    var states = ['ACTIVE','ACTIVE','ACTIVE','ACTIVE','ACTIVE','FOLDED','ALL_IN','ACTIVE'];
    for (var i = 0; i < count && i < 8; i++) {
        var seatIdx = Math.floor(i * 8 / count);
        mockPlayers.push({
            name: randomName(),
            chips: Math.floor(Math.random() * 4000) + 500,
            bet: Math.floor(Math.random() * 200),
            state: states[i % states.length],
            seatIndex: seatIdx
        });
    }
    // Ensure local player is always present
    var hasMySeat = false;
    for (var j = 0; j < mockPlayers.length; j++) {
        if (mockPlayers[j].seatIndex === mockMySeat) { hasMySeat = true; break; }
    }
    if (!hasMySeat && mockPlayers.length > 0) {
        mockPlayers[mockPlayers.length - 1].seatIndex = mockMySeat;
        mockPlayers[mockPlayers.length - 1].name = 'You';
    }

    mockDealer = mockPlayers[0].seatIndex;
    if (mockPlayers.length > 1) mockActive = mockPlayers[1].seatIndex;
    mockPot = Math.floor(Math.random() * 2000) + 100;
    mockUpdateState('PREFLOP');
}

function mockClearPlayers() {
    mockPlayers = [];
    mockCommunity = [];
    mockPot = 0;
    mockUpdateState('IDLE');
}

function mockDealHand() {
    sendMockMessage({ action: 'poker:setHand', cards: [randomCard(), randomCard()] });
}

function mockClearHand() {
    sendMockMessage({ action: 'poker:setHand', cards: [] });
}

function mockDealFlop() {
    mockCommunity = [randomCard(), randomCard(), randomCard()];
    mockUpdateState('FLOP');
}

function mockDealTurn() {
    if (mockCommunity.length < 3) mockCommunity = [randomCard(), randomCard(), randomCard()];
    if (mockCommunity.length < 4) mockCommunity.push(randomCard());
    mockUpdateState('TURN');
}

function mockDealRiver() {
    if (mockCommunity.length < 3) mockCommunity = [randomCard(), randomCard(), randomCard()];
    if (mockCommunity.length < 4) mockCommunity.push(randomCard());
    if (mockCommunity.length < 5) mockCommunity.push(randomCard());
    mockUpdateState('RIVER');
}

function mockUpdateState(phase) {
    showApp();
    sendMockMessage({
        action: 'poker:stateUpdate',
        state: {
            phase: phase,
            pot: mockPot,
            communityCards: mockCommunity,
            players: mockPlayers,
            activeSeat: mockActive,
            dealerSeat: mockDealer,
            mySeatIndex: mockMySeat
        }
    });
}

function mockYourTurn(type) {
    showApp();
    var data = { action: 'poker:yourTurn', timer: 30 };
    if (type === 'all') {
        data.validActions = ['fold', 'call', 'raise'];
        data.callAmount = 200;
        data.minRaise = 400;
        data.maxRaise = 3000;
    } else if (type === 'fold-call') {
        data.validActions = ['fold', 'call'];
        data.callAmount = 500;
        data.minRaise = 0;
        data.maxRaise = 0;
    } else if (type === 'check') {
        data.validActions = ['fold', 'check', 'raise'];
        data.callAmount = 0;
        data.minRaise = 100;
        data.maxRaise = 2000;
    }
    sendMockMessage(data);
}

function mockPlayerActed() {
    var actions = ['fold', 'call', 'raise', 'check'];
    var act = actions[Math.floor(Math.random() * actions.length)];
    sendMockMessage({
        action: 'poker:playerActed',
        playerName: randomName(),
        playerAction: act,
        amount: act === 'raise' ? Math.floor(Math.random() * 1000) + 100 : (act === 'call' ? 200 : 0)
    });
}

function mockRoundEnd() {
    sendMockMessage({
        action: 'poker:roundEnd',
        winners: [{
            name: 'You',
            hand: 'Full House',
            amount: mockPot || 1500,
            cards: [randomCard(), randomCard(), randomCard(), randomCard(), randomCard()]
        }]
    });
}

function mockRoundEndMulti() {
    sendMockMessage({
        action: 'poker:roundEnd',
        winners: [
            { name: 'You', hand: 'Two Pair', amount: 800, cards: [randomCard(), randomCard()] },
            { name: randomName(), hand: 'Two Pair', amount: 800, cards: [randomCard(), randomCard()] }
        ]
    });
}

function mockAutoPlay() {
    var delay = 0;
    var step = function(fn, ms) { setTimeout(fn, delay); delay += ms; };

    step(function() { mockAddPlayers(5); }, 0);
    step(function() { mockDealHand(); }, 800);
    step(function() { mockUpdateState('PREFLOP'); }, 500);
    step(function() { mockYourTurn('all'); }, 1500);
    step(function() {
        hideActionPanel();
        mockPlayerActed();
    }, 2000);
    step(function() { mockDealFlop(); mockPot += 400; mockUpdateState('FLOP'); }, 1200);
    step(function() { mockYourTurn('check'); }, 1500);
    step(function() {
        hideActionPanel();
        mockPlayerActed();
    }, 2000);
    step(function() { mockDealTurn(); mockPot += 600; mockUpdateState('TURN'); }, 1200);
    step(function() { mockPlayerActed(); }, 1000);
    step(function() { mockDealRiver(); mockPot += 800; mockUpdateState('RIVER'); }, 1200);
    step(function() { mockUpdateState('SHOWDOWN'); }, 1500);
    step(function() { mockRoundEnd(); }, 1500);
}
