/* =============================================
   Multi-Tab Game Coordinator
   Enables multiple browser tabs to play poker
   together via BroadcastChannel API.
   ============================================= */

var MultiTab = (function () {
    'use strict';

    // ── Early exit in FiveM ─────────────────────
    if (typeof GetParentResourceName === 'function') {
        return {
            init: function () {},
            isHost: function () { return false; },
            getPlayerId: function () { return ''; },
            getPlayerName: function () { return ''; },
            sendAction: function () {}
        };
    }

    // ── Config ──────────────────────────────────
    var BROWSER_CONFIG = {
        minPlayers: 2,
        smallBlind: 25,
        bigBlind: 50,
        buyInMin: 500,
        buyInMax: 5000,
        actionTimer: 30,
        startCountdown: 3,
        roundEndDisplay: 3,
        allowRebuy: true
    };

    var CHANNEL_NAME = 'poker-game';
    var HOST_TIMEOUT = 500;
    var HEARTBEAT_INTERVAL = 2000;
    var HEARTBEAT_TIMEOUT = 5000;

    // ── State ───────────────────────────────────
    var channel = null;
    var playerId = 'player_' + Math.random().toString(36).substr(2, 6);
    var playerName = '';
    var hostId = null;
    var isHostTab = false;
    var playerCount = 0;
    var mySeatIndex = -1;
    var discoveryTimer = null;
    var heartbeatTimer = null;
    var lastHostHeartbeat = 0;
    var indicatorEl = null;

    // ── Host-only state ─────────────────────────
    var engine = null;
    var connectedPlayers = {};   // playerId -> { name, seatIndex, chips, inGame }
    var nextPlayerNumber = 1;
    var gameStartTimer = null;
    var roundEndTimer = null;
    var turnTimers = {};         // seatIndex -> timer id
    var actionTimerStarts = {};  // seatIndex -> start timestamp

    // ── Minimal Card Deck ───────────────────────
    var SUITS = ['S', 'H', 'D', 'C'];
    var VALUES = ['2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K', 'A'];
    var VALUE_RANK = { '2': 2, '3': 3, '4': 4, '5': 5, '6': 6, '7': 7, '8': 8, '9': 9, '10': 10, 'J': 11, 'Q': 12, 'K': 13, 'A': 14 };

    function createDeck() {
        var deck = [];
        for (var s = 0; s < SUITS.length; s++) {
            for (var v = 0; v < VALUES.length; v++) {
                deck.push({ suit: SUITS[s], value: VALUES[v] });
            }
        }
        return deck;
    }

    function shuffleDeck(deck) {
        for (var i = deck.length - 1; i > 0; i--) {
            var j = Math.floor(Math.random() * (i + 1));
            var tmp = deck[i]; deck[i] = deck[j]; deck[j] = tmp;
        }
        return deck;
    }

    // ── Hand Evaluator (simplified 5-card) ──────
    function evaluateHand(cards) {
        // Returns { rank: number, name: string, kickers: [] }
        // rank: 1=high card ... 10=royal flush
        if (!cards || cards.length < 5) return { rank: 0, name: 'None', kickers: [] };

        // Generate all 5-card combos from available cards
        var bestResult = null;
        var combos = getCombinations(cards, 5);
        for (var c = 0; c < combos.length; c++) {
            var r = evaluate5(combos[c]);
            if (!bestResult || compareHandResult(r, bestResult) > 0) {
                bestResult = r;
            }
        }
        return bestResult || { rank: 0, name: 'None', kickers: [] };
    }

    function getCombinations(arr, k) {
        if (k === 0) return [[]];
        if (arr.length < k) return [];
        var results = [];
        var first = arr[0];
        var rest = arr.slice(1);
        var combsWithFirst = getCombinations(rest, k - 1);
        for (var i = 0; i < combsWithFirst.length; i++) {
            results.push([first].concat(combsWithFirst[i]));
        }
        var combsWithoutFirst = getCombinations(rest, k);
        for (var j = 0; j < combsWithoutFirst.length; j++) {
            results.push(combsWithoutFirst[j]);
        }
        return results;
    }

    function evaluate5(cards) {
        var ranks = [];
        var suits = {};
        for (var i = 0; i < 5; i++) {
            var r = VALUE_RANK[cards[i].value];
            ranks.push(r);
            suits[cards[i].suit] = (suits[cards[i].suit] || 0) + 1;
        }
        ranks.sort(function (a, b) { return b - a; });

        var isFlush = false;
        for (var s in suits) { if (suits[s] === 5) isFlush = true; }

        var isStraight = false;
        var straightHigh = 0;
        if (ranks[0] - ranks[4] === 4 && new Set(ranks).size === 5) {
            isStraight = true;
            straightHigh = ranks[0];
        }
        // Ace-low straight (A-2-3-4-5)
        if (ranks[0] === 14 && ranks[1] === 5 && ranks[2] === 4 && ranks[3] === 3 && ranks[4] === 2) {
            isStraight = true;
            straightHigh = 5;
        }

        // Count groups
        var counts = {};
        for (var ri = 0; ri < ranks.length; ri++) {
            counts[ranks[ri]] = (counts[ranks[ri]] || 0) + 1;
        }
        var groups = [];
        for (var val in counts) {
            groups.push({ rank: parseInt(val), count: counts[val] });
        }
        groups.sort(function (a, b) {
            if (b.count !== a.count) return b.count - a.count;
            return b.rank - a.rank;
        });

        if (isFlush && isStraight && straightHigh === 14) {
            return { rank: 10, name: 'Royal Flush', kickers: [14] };
        }
        if (isFlush && isStraight) {
            return { rank: 9, name: 'Straight Flush', kickers: [straightHigh] };
        }
        if (groups[0].count === 4) {
            return { rank: 8, name: 'Four of a Kind', kickers: [groups[0].rank, groups[1].rank] };
        }
        if (groups[0].count === 3 && groups[1].count === 2) {
            return { rank: 7, name: 'Full House', kickers: [groups[0].rank, groups[1].rank] };
        }
        if (isFlush) {
            return { rank: 6, name: 'Flush', kickers: ranks.slice() };
        }
        if (isStraight) {
            return { rank: 5, name: 'Straight', kickers: [straightHigh] };
        }
        if (groups[0].count === 3) {
            return { rank: 4, name: 'Three of a Kind', kickers: [groups[0].rank, groups[1].rank, groups[2].rank] };
        }
        if (groups[0].count === 2 && groups[1].count === 2) {
            return { rank: 3, name: 'Two Pair', kickers: [groups[0].rank, groups[1].rank, groups[2].rank] };
        }
        if (groups[0].count === 2) {
            return { rank: 2, name: 'One Pair', kickers: [groups[0].rank, groups[1].rank, groups[2].rank, groups[3].rank] };
        }
        return { rank: 1, name: 'High Card', kickers: ranks.slice() };
    }

    function compareHandResult(a, b) {
        if (a.rank !== b.rank) return a.rank - b.rank;
        for (var i = 0; i < Math.min(a.kickers.length, b.kickers.length); i++) {
            if (a.kickers[i] !== b.kickers[i]) return a.kickers[i] - b.kickers[i];
        }
        return 0;
    }

    // ── Inline Poker Engine ─────────────────────
    // A complete Texas Hold'em engine for browser multi-tab play
    function createEngine(config) {
        var seats = [];       // array of 8 seat objects
        var deck = [];
        var communityCards = [];
        var pot = 0;
        var sidePots = [];
        var phase = 'IDLE';   // IDLE, PREFLOP, FLOP, TURN, RIVER, SHOWDOWN, ROUND_END
        var dealerSeat = -1;
        var activeSeat = -1;
        var lastRaiser = -1;
        var currentBet = 0;
        var minRaise = 0;
        var roundActors = 0;
        var betsSettled = false;

        // Init 8 empty seats
        for (var i = 0; i < 8; i++) {
            seats[i] = { state: 'EMPTY', name: '', chips: 0, bet: 0, totalBet: 0, cards: [], playerId: null };
        }

        function getOccupiedSeats() {
            var list = [];
            for (var i = 0; i < 8; i++) {
                if (seats[i].state !== 'EMPTY') list.push(i);
            }
            return list;
        }

        function getActiveSeats() {
            var list = [];
            for (var i = 0; i < 8; i++) {
                if (seats[i].state === 'ACTIVE' || seats[i].state === 'ALL_IN') list.push(i);
            }
            return list;
        }

        function getActionableSeats() {
            var list = [];
            for (var i = 0; i < 8; i++) {
                if (seats[i].state === 'ACTIVE') list.push(i);
            }
            return list;
        }

        function nextOccupied(from, activeOnly) {
            for (var n = 1; n <= 8; n++) {
                var idx = (from + n) % 8;
                if (activeOnly) {
                    if (seats[idx].state === 'ACTIVE') return idx;
                } else {
                    if (seats[idx].state !== 'EMPTY' && seats[idx].state !== 'SITTING_OUT') return idx;
                }
            }
            return -1;
        }

        function addPlayer(pid, name) {
            // Find first empty seat
            for (var i = 0; i < 8; i++) {
                if (seats[i].state === 'EMPTY') {
                    seats[i] = { state: 'WAITING', name: name, chips: 0, bet: 0, totalBet: 0, cards: [], playerId: pid };
                    return i;
                }
            }
            return -1; // table full
        }

        function removePlayer(pid) {
            for (var i = 0; i < 8; i++) {
                if (seats[i].playerId === pid) {
                    var wasActive = (seats[i].state === 'ACTIVE');
                    var wasCurrentTurn = (activeSeat === i);
                    seats[i] = { state: 'EMPTY', name: '', chips: 0, bet: 0, totalBet: 0, cards: [], playerId: null };
                    if (wasCurrentTurn && phase !== 'IDLE' && phase !== 'ROUND_END') {
                        advanceAction();
                    }
                    return i;
                }
            }
            return -1;
        }

        function buyIn(pid, amount) {
            for (var i = 0; i < 8; i++) {
                if (seats[i].playerId === pid) {
                    seats[i].chips += amount;
                    if (seats[i].state === 'WAITING') seats[i].state = 'SITTING_OUT';
                    return true;
                }
            }
            return false;
        }

        function startHand() {
            // Reset seats for new hand
            var playing = [];
            for (var i = 0; i < 8; i++) {
                if (seats[i].state !== 'EMPTY' && seats[i].chips > 0) {
                    seats[i].state = 'ACTIVE';
                    seats[i].bet = 0;
                    seats[i].totalBet = 0;
                    seats[i].cards = [];
                    playing.push(i);
                } else if (seats[i].state !== 'EMPTY') {
                    seats[i].state = 'SITTING_OUT';
                    seats[i].bet = 0;
                    seats[i].totalBet = 0;
                    seats[i].cards = [];
                }
            }
            if (playing.length < config.minPlayers) return false;

            // Move dealer
            if (dealerSeat < 0) {
                dealerSeat = playing[0];
            } else {
                dealerSeat = nextOccupied(dealerSeat, false);
                // Make sure dealer is actually playing
                while (dealerSeat >= 0 && seats[dealerSeat].state !== 'ACTIVE') {
                    dealerSeat = nextOccupied(dealerSeat, false);
                }
            }
            if (dealerSeat < 0) return false;

            // Shuffle deck and deal
            deck = shuffleDeck(createDeck());
            communityCards = [];
            pot = 0;
            sidePots = [];
            currentBet = 0;
            minRaise = config.bigBlind;
            roundActors = 0;
            lastRaiser = -1;

            // Post blinds
            var sbSeat = nextOccupied(dealerSeat, true);
            var bbSeat = nextOccupied(sbSeat, true);

            // Heads-up special: dealer is SB
            if (playing.length === 2) {
                sbSeat = dealerSeat;
                bbSeat = nextOccupied(dealerSeat, true);
            }

            postBlind(sbSeat, config.smallBlind);
            postBlind(bbSeat, config.bigBlind);
            currentBet = config.bigBlind;

            // Deal 2 cards to each active player
            for (var round = 0; round < 2; round++) {
                for (var p = 0; p < playing.length; p++) {
                    seats[playing[p]].cards.push(deck.pop());
                }
            }

            phase = 'PREFLOP';
            // Action starts left of BB (UTG)
            activeSeat = nextOccupied(bbSeat, true);
            // Set lastRaiser to UTG so BB gets option to check/raise preflop
            lastRaiser = activeSeat;

            return true;
        }

        function postBlind(seatIdx, amount) {
            var seat = seats[seatIdx];
            var actual = Math.min(amount, seat.chips);
            seat.chips -= actual;
            seat.bet += actual;
            seat.totalBet += actual;
            pot += actual;
            if (seat.chips <= 0) {
                seat.state = 'ALL_IN';
            }
        }

        function processAction(seatIdx, action, amount) {
            if (seatIdx !== activeSeat) return { valid: false, reason: 'Not your turn' };
            if (phase === 'IDLE' || phase === 'ROUND_END' || phase === 'SHOWDOWN') {
                return { valid: false, reason: 'No active hand' };
            }

            var seat = seats[seatIdx];
            if (seat.state !== 'ACTIVE') return { valid: false, reason: 'Not active' };

            var toCall = currentBet - seat.bet;

            switch (action) {
                case 'fold':
                    seat.state = 'FOLDED';
                    break;

                case 'check':
                    if (toCall > 0) return { valid: false, reason: 'Cannot check, must call or fold' };
                    break;

                case 'call':
                    if (toCall <= 0) return { valid: false, reason: 'Nothing to call' };
                    var callAmt = Math.min(toCall, seat.chips);
                    seat.chips -= callAmt;
                    seat.bet += callAmt;
                    seat.totalBet += callAmt;
                    pot += callAmt;
                    if (seat.chips <= 0) seat.state = 'ALL_IN';
                    break;

                case 'raise':
                    var raiseTotal = amount || (currentBet + minRaise);
                    if (raiseTotal < currentBet + minRaise && raiseTotal < seat.chips + seat.bet) {
                        return { valid: false, reason: 'Raise too small' };
                    }
                    var raiseCost = raiseTotal - seat.bet;
                    if (raiseCost > seat.chips) raiseCost = seat.chips; // all-in raise
                    var oldBet = currentBet;
                    seat.chips -= raiseCost;
                    seat.bet += raiseCost;
                    seat.totalBet += raiseCost;
                    pot += raiseCost;
                    if (seat.bet > currentBet) {
                        minRaise = seat.bet - currentBet;
                        currentBet = seat.bet;
                        lastRaiser = seatIdx;
                    }
                    if (seat.chips <= 0) seat.state = 'ALL_IN';
                    action = seat.chips <= 0 ? 'allin' : 'raise';
                    break;

                case 'allin':
                    var allAmt = seat.chips;
                    seat.chips = 0;
                    seat.bet += allAmt;
                    seat.totalBet += allAmt;
                    pot += allAmt;
                    if (seat.bet > currentBet) {
                        minRaise = Math.max(minRaise, seat.bet - currentBet);
                        currentBet = seat.bet;
                        lastRaiser = seatIdx;
                    }
                    seat.state = 'ALL_IN';
                    break;

                default:
                    return { valid: false, reason: 'Unknown action' };
            }

            return { valid: true, action: action, amount: seat.bet };
        }

        function advanceAction() {
            // Check if only one player left
            var activeList = getActiveSeats();
            if (activeList.length <= 1) {
                // If only all-in and one active, or one left total
                var totalRemaining = 0;
                for (var i = 0; i < 8; i++) {
                    if (seats[i].state === 'ACTIVE' || seats[i].state === 'ALL_IN') totalRemaining++;
                }
                if (totalRemaining <= 1) {
                    // Last player standing wins
                    endHandEarly();
                    return 'ROUND_END';
                }
                if (activeList.length <= 1) {
                    // Everyone is all-in or folded, run out the board
                    runOutBoard();
                    return phase;
                }
            }

            // Find next active player
            var next = nextOccupied(activeSeat, true);
            if (next === -1 || next === lastRaiser) {
                // Betting round complete
                return advancePhase();
            }

            // Check if we've gone all the way around
            if (next === lastRaiser) {
                return advancePhase();
            }

            activeSeat = next;
            return phase;
        }

        function advancePhase() {
            // Reset bets for next street
            for (var i = 0; i < 8; i++) {
                seats[i].bet = 0;
            }
            currentBet = 0;
            lastRaiser = -1;

            switch (phase) {
                case 'PREFLOP':
                    phase = 'FLOP';
                    communityCards.push(deck.pop(), deck.pop(), deck.pop());
                    break;
                case 'FLOP':
                    phase = 'TURN';
                    communityCards.push(deck.pop());
                    break;
                case 'TURN':
                    phase = 'RIVER';
                    communityCards.push(deck.pop());
                    break;
                case 'RIVER':
                    phase = 'SHOWDOWN';
                    resolveShowdown();
                    return phase;
            }

            // Set action to first active player after dealer
            var firstActor = nextOccupied(dealerSeat, true);
            if (firstActor >= 0) {
                activeSeat = firstActor;
                lastRaiser = firstActor;
            } else {
                // All players are all-in
                runOutBoard();
            }

            return phase;
        }

        function runOutBoard() {
            while (communityCards.length < 5) {
                communityCards.push(deck.pop());
            }
            phase = 'SHOWDOWN';
            resolveShowdown();
        }

        function endHandEarly() {
            // Find the last remaining player
            var winnerId = -1;
            for (var i = 0; i < 8; i++) {
                if (seats[i].state === 'ACTIVE' || seats[i].state === 'ALL_IN') {
                    winnerId = i;
                    break;
                }
            }
            if (winnerId >= 0) {
                seats[winnerId].chips += pot;
                phase = 'ROUND_END';
                engine._lastWinners = [{
                    seatIndex: winnerId,
                    name: seats[winnerId].name,
                    amount: pot,
                    hand: 'Last Standing',
                    cards: []
                }];
            }
            pot = 0;
        }

        function resolveShowdown() {
            // Evaluate hands for all remaining players
            var contenders = [];
            for (var i = 0; i < 8; i++) {
                if (seats[i].state === 'ACTIVE' || seats[i].state === 'ALL_IN') {
                    var allCards = seats[i].cards.concat(communityCards);
                    var result = evaluateHand(allCards);
                    contenders.push({ seatIndex: i, handResult: result, totalBet: seats[i].totalBet });
                }
            }

            // Sort by hand strength (best first)
            contenders.sort(function (a, b) { return compareHandResult(b.handResult, a.handResult); });

            // Simple pot distribution (no side pots for simplicity)
            var winners = [];
            if (contenders.length > 0) {
                var bestRank = contenders[0].handResult;
                var winnerList = [];
                for (var w = 0; w < contenders.length; w++) {
                    if (compareHandResult(contenders[w].handResult, bestRank) === 0) {
                        winnerList.push(contenders[w]);
                    }
                }
                var share = Math.floor(pot / winnerList.length);
                var remainder = pot - (share * winnerList.length);
                for (var wi = 0; wi < winnerList.length; wi++) {
                    var winAmount = share + (wi === 0 ? remainder : 0);
                    seats[winnerList[wi].seatIndex].chips += winAmount;
                    winners.push({
                        seatIndex: winnerList[wi].seatIndex,
                        name: seats[winnerList[wi].seatIndex].name,
                        amount: winAmount,
                        hand: winnerList[wi].handResult.name,
                        cards: seats[winnerList[wi].seatIndex].cards.slice()
                    });
                }
            }

            engine._lastWinners = winners;
            pot = 0;
            phase = 'ROUND_END';
        }

        function getPublicState(forPlayerId) {
            var players = [];
            var mySeatIdx = -1;
            for (var i = 0; i < 8; i++) {
                var s = seats[i];
                if (s.state === 'EMPTY') continue;
                var pData = {
                    seatIndex: i,
                    name: s.name,
                    chips: s.chips,
                    bet: s.bet,
                    state: s.state,
                    playerId: s.playerId
                };
                players.push(pData);
                if (s.playerId === forPlayerId) mySeatIdx = i;
            }
            return {
                phase: phase,
                pot: pot,
                communityCards: communityCards.slice(),
                players: players,
                dealerSeat: dealerSeat,
                activeSeat: activeSeat,
                mySeatIndex: mySeatIdx,
                hostSrc: (forPlayerId === hostId)
            };
        }

        function getValidActions(seatIdx) {
            var seat = seats[seatIdx];
            if (!seat || seat.state !== 'ACTIVE') return { validActions: [] };

            var toCall = currentBet - seat.bet;
            var actions = ['fold'];

            if (toCall <= 0) {
                actions.push('check');
            } else {
                actions.push('call');
            }

            // Can raise if has enough chips
            var raiseMin = currentBet + minRaise;
            if (seat.chips + seat.bet > currentBet) {
                actions.push('raise');
            }

            return {
                validActions: actions,
                callAmount: Math.min(toCall, seat.chips),
                minRaise: Math.min(raiseMin, seat.chips + seat.bet),
                maxRaise: seat.chips + seat.bet
            };
        }

        function getSeatByPlayerId(pid) {
            for (var i = 0; i < 8; i++) {
                if (seats[i].playerId === pid) return i;
            }
            return -1;
        }

        engine = {
            addPlayer: addPlayer,
            removePlayer: removePlayer,
            buyIn: buyIn,
            startHand: startHand,
            processAction: processAction,
            advanceAction: advanceAction,
            getPublicState: getPublicState,
            getValidActions: getValidActions,
            getSeatByPlayerId: getSeatByPlayerId,
            getOccupiedSeats: getOccupiedSeats,
            getActiveSeats: getActiveSeats,
            seats: seats,
            config: config,
            _lastWinners: [],
            getPhase: function () { return phase; },
            getCommunityCards: function () { return communityCards.slice(); }
        };

        return engine;
    }

    // ── Channel Communication ───────────────────
    function broadcast(msg) {
        if (channel) {
            try { channel.postMessage(msg); } catch (e) {}
        }
    }

    function sendToHost(msg) {
        msg._fromId = playerId;
        broadcast(msg);
    }

    function sendToPlayer(targetId, msg) {
        msg._targetId = targetId;
        broadcast(msg);
    }

    function sendToAll(msg) {
        msg._targetId = 'all';
        broadcast(msg);
    }

    // ── NUI Bridge ──────────────────────────────
    function postNUI(data) {
        window.postMessage(data, '*');
    }

    // ── Host Logic ──────────────────────────────
    function hostHandleMessage(msg) {
        switch (msg.type) {
            case 'ping':
                broadcast({ type: 'pong', hostId: playerId });
                break;

            case 'join':
                hostHandleJoin(msg);
                break;

            case 'buyIn':
                hostHandleBuyIn(msg);
                break;

            case 'startGame':
                hostHandleStartGame(msg);
                break;

            case 'action':
                hostHandleAction(msg);
                break;

            case 'leave':
                hostHandleLeave(msg.playerId);
                break;

            case 'heartbeat_ack':
                // Player is alive
                break;
        }
    }

    function hostHandleJoin(msg) {
        if (connectedPlayers[msg.playerId]) return; // already joined

        var assignedName = 'Player ' + nextPlayerNumber;
        nextPlayerNumber++;

        var seatIdx = engine.addPlayer(msg.playerId, assignedName);
        if (seatIdx < 0) {
            sendToPlayer(msg.playerId, { type: 'notification', text: 'Table is full!', playerId: msg.playerId });
            return;
        }

        connectedPlayers[msg.playerId] = {
            name: assignedName,
            seatIndex: seatIdx,
            alive: true
        };

        playerCount = Object.keys(connectedPlayers).length;

        // Send seat assignment
        sendToPlayer(msg.playerId, {
            type: 'seatAssigned',
            playerId: msg.playerId,
            seatIndex: seatIdx,
            seatData: { name: assignedName, seatIndex: seatIdx },
            playerName: assignedName
        });

        // Send table info
        sendToPlayer(msg.playerId, {
            type: 'tableInfo',
            info: {
                tableName: 'Browser Table',
                smallBlind: BROWSER_CONFIG.smallBlind,
                bigBlind: BROWSER_CONFIG.bigBlind,
                minBuyin: BROWSER_CONFIG.buyInMin,
                maxBuyin: BROWSER_CONFIG.buyInMax,
                playerCount: playerCount,
                maxPlayers: 8
            }
        });

        // Notify all players
        sendToAll({ type: 'notification', text: assignedName + ' joined the table', playerId: 'all' });

        // Send updated state to all
        hostBroadcastState();
        updateIndicator();
    }

    function hostHandleBuyIn(msg) {
        var pid = msg.playerId;
        var amount = Math.max(BROWSER_CONFIG.buyInMin, Math.min(BROWSER_CONFIG.buyInMax, msg.amount || BROWSER_CONFIG.buyInMin));

        engine.buyIn(pid, amount);

        if (connectedPlayers[pid]) {
            connectedPlayers[pid].chips = amount;
        }

        sendToPlayer(pid, { type: 'notification', text: 'Bought in for $' + amount, playerId: pid });
        hostBroadcastState();
    }

    function hostHandleStartGame(msg) {
        if (engine.getPhase() !== 'IDLE' && engine.getPhase() !== 'ROUND_END') return;

        var occupied = engine.getOccupiedSeats();
        var ready = 0;
        for (var i = 0; i < occupied.length; i++) {
            if (engine.seats[occupied[i]].chips > 0) ready++;
        }

        if (ready < BROWSER_CONFIG.minPlayers) {
            sendToPlayer(msg.playerId, {
                type: 'notification',
                text: 'Need at least ' + BROWSER_CONFIG.minPlayers + ' players with chips to start',
                playerId: msg.playerId
            });
            return;
        }

        sendToAll({ type: 'notification', text: 'Game starting in ' + BROWSER_CONFIG.startCountdown + 's...', playerId: 'all' });

        if (gameStartTimer) clearTimeout(gameStartTimer);
        gameStartTimer = setTimeout(function () {
            hostStartHand();
        }, BROWSER_CONFIG.startCountdown * 1000);
    }

    function hostStartHand() {
        var success = engine.startHand();
        if (!success) {
            sendToAll({ type: 'notification', text: 'Cannot start hand — not enough players', playerId: 'all' });
            return;
        }

        // Send gameStart
        sendToAll({ type: 'gameStart', state: engine.getPublicState(null) });

        // Send private cards to each player
        for (var pid in connectedPlayers) {
            var seatIdx = engine.getSeatByPlayerId(pid);
            if (seatIdx >= 0 && engine.seats[seatIdx].cards.length > 0) {
                sendToPlayer(pid, {
                    type: 'receiveCards',
                    playerId: pid,
                    cards: engine.seats[seatIdx].cards.slice()
                });
            }
        }

        // Send state updates to each player (with their mySeatIndex)
        hostBroadcastState();

        // Notify active player of their turn
        hostNotifyTurn();
    }

    function hostHandleAction(msg) {
        var seatIdx = engine.getSeatByPlayerId(msg.playerId);
        if (seatIdx < 0) return;

        // Clear turn timer
        clearTurnTimer(seatIdx);

        var result = engine.processAction(seatIdx, msg.action, msg.amount);
        if (!result.valid) {
            sendToPlayer(msg.playerId, {
                type: 'notification',
                text: 'Invalid action: ' + result.reason,
                playerId: msg.playerId
            });
            return;
        }

        // Broadcast the action to all
        sendToAll({
            type: 'playerActed',
            seatIndex: seatIdx,
            action: result.action,
            amount: result.amount,
            playerName: connectedPlayers[msg.playerId] ? connectedPlayers[msg.playerId].name : 'Unknown'
        });

        // Advance game
        var newPhase = engine.advanceAction();

        // Broadcast state
        hostBroadcastState();

        if (newPhase === 'SHOWDOWN' || newPhase === 'ROUND_END') {
            // Send round end with winners
            sendToAll({
                type: 'roundEnd',
                winners: engine._lastWinners || []
            });

            // Auto-start next hand after delay
            if (roundEndTimer) clearTimeout(roundEndTimer);
            roundEndTimer = setTimeout(function () {
                // Check if enough players
                var ready = 0;
                var occupied = engine.getOccupiedSeats();
                for (var i = 0; i < occupied.length; i++) {
                    if (engine.seats[occupied[i]].chips > 0) ready++;
                }
                if (ready >= BROWSER_CONFIG.minPlayers) {
                    hostStartHand();
                } else {
                    hostBroadcastState();
                    sendToAll({ type: 'notification', text: 'Waiting for more players...', playerId: 'all' });
                }
            }, BROWSER_CONFIG.roundEndDisplay * 1000);
        } else {
            // Notify next player of their turn
            hostNotifyTurn();
        }
    }

    function hostNotifyTurn() {
        var phase = engine.getPhase();
        if (phase === 'IDLE' || phase === 'ROUND_END' || phase === 'SHOWDOWN') return;

        var state = engine.getPublicState(null);
        var seatIdx = state.activeSeat;
        if (seatIdx < 0) return;

        var seat = engine.seats[seatIdx];
        if (!seat || seat.state !== 'ACTIVE') return;

        var actions = engine.getValidActions(seatIdx);

        sendToPlayer(seat.playerId, {
            type: 'yourTurn',
            playerId: seat.playerId,
            data: {
                validActions: actions.validActions,
                callAmount: actions.callAmount,
                minRaise: actions.minRaise,
                maxRaise: actions.maxRaise,
                timer: BROWSER_CONFIG.actionTimer
            }
        });

        // Start turn timer
        startTurnTimer(seatIdx, seat.playerId);
    }

    function startTurnTimer(seatIdx, pid) {
        clearTurnTimer(seatIdx);
        actionTimerStarts[seatIdx] = Date.now();
        turnTimers[seatIdx] = setTimeout(function () {
            // Auto-fold on timeout
            hostHandleAction({ playerId: pid, action: 'fold', amount: 0 });
        }, BROWSER_CONFIG.actionTimer * 1000);
    }

    function clearTurnTimer(seatIdx) {
        if (turnTimers[seatIdx]) {
            clearTimeout(turnTimers[seatIdx]);
            delete turnTimers[seatIdx];
            delete actionTimerStarts[seatIdx];
        }
    }

    function hostHandleLeave(pid) {
        var seatIdx = engine.removePlayer(pid);
        if (connectedPlayers[pid]) {
            var leaverName = connectedPlayers[pid].name;
            delete connectedPlayers[pid];
            playerCount = Object.keys(connectedPlayers).length;
            sendToAll({ type: 'notification', text: leaverName + ' left the table', playerId: 'all' });
        }
        clearTurnTimer(seatIdx);
        hostBroadcastState();
        updateIndicator();
    }

    function hostBroadcastState() {
        // Send personalized state to each connected player
        for (var pid in connectedPlayers) {
            var state = engine.getPublicState(pid);
            state.hostSrc = (pid === hostId);
            sendToPlayer(pid, { type: 'stateUpdate', state: state, forPlayerId: pid });
        }
    }

    // ── Player Logic ────────────────────────────
    function playerHandleMessage(msg) {
        // Filter messages not intended for us
        if (msg._targetId && msg._targetId !== 'all' && msg._targetId !== playerId) return;

        switch (msg.type) {
            case 'pong':
                // Host responded to our ping
                break;

            case 'seatAssigned':
                if (msg.playerId !== playerId) return;
                mySeatIndex = msg.seatIndex;
                playerName = msg.playerName || msg.seatData.name;
                updateIndicator();
                // Show the UI
                postNUI({ action: 'poker:show' });
                // Show buy-in dialog
                setTimeout(function () {
                    if (typeof showBuyinDialog === 'function') {
                        showBuyinDialog(BROWSER_CONFIG.buyInMin, BROWSER_CONFIG.buyInMax);
                    }
                }, 200);
                break;

            case 'tableInfo':
                postNUI({
                    action: 'poker:tableInfo',
                    tableName: msg.info.tableName,
                    smallBlind: msg.info.smallBlind,
                    bigBlind: msg.info.bigBlind,
                    minBuyin: msg.info.minBuyin,
                    maxBuyin: msg.info.maxBuyin,
                    playerCount: msg.info.playerCount,
                    maxPlayers: msg.info.maxPlayers
                });
                break;

            case 'stateUpdate':
                if (msg.forPlayerId !== playerId && msg.forPlayerId !== 'all') return;
                postNUI({ action: 'poker:stateUpdate', state: msg.state });
                break;

            case 'receiveCards':
                if (msg.playerId !== playerId) return;
                postNUI({ action: 'poker:setHand', cards: msg.cards });
                break;

            case 'yourTurn':
                if (msg.playerId !== playerId) return;
                postNUI({
                    action: 'poker:yourTurn',
                    validActions: msg.data.validActions,
                    callAmount: msg.data.callAmount,
                    minRaise: msg.data.minRaise,
                    maxRaise: msg.data.maxRaise,
                    timer: msg.data.timer
                });
                break;

            case 'playerActed':
                postNUI({
                    action: 'poker:playerActed',
                    seatIndex: msg.seatIndex,
                    playerAction: msg.action,
                    amount: msg.amount,
                    playerName: msg.playerName
                });
                break;

            case 'roundEnd':
                postNUI({ action: 'poker:roundEnd', winners: msg.winners });
                break;

            case 'gameStart':
                postNUI({ action: 'poker:gameStart', state: msg.state });
                break;

            case 'notification':
                if (msg.playerId !== 'all' && msg.playerId !== playerId) return;
                if (typeof showNotification === 'function') {
                    showNotification(msg.text);
                }
                break;

            case 'hostDisconnected':
                handleHostDisconnected();
                break;

            case 'heartbeat':
                lastHostHeartbeat = Date.now();
                broadcast({ type: 'heartbeat_ack', playerId: playerId });
                break;
        }
    }

    function handleHostDisconnected() {
        if (typeof showNotification === 'function') {
            showNotification('Host disconnected. Resetting...');
        }
        setTimeout(function () {
            if (typeof hideApp === 'function') hideApp();
            // Reset state and try to become host
            isHostTab = false;
            hostId = null;
            mySeatIndex = -1;
            playerName = '';
            connectedPlayers = {};
            playerCount = 0;
            updateIndicator();
            // Restart discovery
            startDiscovery();
        }, 2000);
    }

    // ── Host Self-Play (host is also a player) ──
    function hostSelfJoin() {
        var assignedName = 'Player ' + nextPlayerNumber;
        nextPlayerNumber++;

        var seatIdx = engine.addPlayer(playerId, assignedName);
        if (seatIdx < 0) return;

        connectedPlayers[playerId] = {
            name: assignedName,
            seatIndex: seatIdx,
            alive: true
        };

        playerName = assignedName;
        mySeatIndex = seatIdx;
        playerCount = Object.keys(connectedPlayers).length;

        // Show UI for host
        postNUI({ action: 'poker:show' });
        setTimeout(function () {
            if (typeof showBuyinDialog === 'function') {
                showBuyinDialog(BROWSER_CONFIG.buyInMin, BROWSER_CONFIG.buyInMax);
            }
        }, 200);
    }

    // ── Host receives its own NUI messages ──────
    function hostSelfHandleMessage(msg) {
        if (msg._targetId && msg._targetId !== 'all' && msg._targetId !== playerId) return;

        switch (msg.type) {
            case 'stateUpdate':
                if (msg.forPlayerId !== playerId && msg.forPlayerId !== 'all') return;
                postNUI({ action: 'poker:stateUpdate', state: msg.state });
                break;
            case 'receiveCards':
                if (msg.playerId !== playerId) return;
                postNUI({ action: 'poker:setHand', cards: msg.cards });
                break;
            case 'yourTurn':
                if (msg.playerId !== playerId) return;
                postNUI({
                    action: 'poker:yourTurn',
                    validActions: msg.data.validActions,
                    callAmount: msg.data.callAmount,
                    minRaise: msg.data.minRaise,
                    maxRaise: msg.data.maxRaise,
                    timer: msg.data.timer
                });
                break;
            case 'playerActed':
                postNUI({
                    action: 'poker:playerActed',
                    seatIndex: msg.seatIndex,
                    playerAction: msg.action,
                    amount: msg.amount,
                    playerName: msg.playerName
                });
                break;
            case 'roundEnd':
                postNUI({ action: 'poker:roundEnd', winners: msg.winners });
                break;
            case 'gameStart':
                postNUI({ action: 'poker:gameStart', state: msg.state });
                break;
            case 'notification':
                if (msg.playerId !== 'all' && msg.playerId !== playerId) return;
                if (typeof showNotification === 'function') showNotification(msg.text);
                break;
        }
    }

    // ── Intercept sendToGame ────────────────────
    function interceptSendToGame() {
        // Replace the global sendToGame with our routing version
        var originalSendToGame = window.sendToGame;

        window.sendToGame = function (endpoint, data) {
            // If in FiveM, use original
            if (typeof GetParentResourceName === 'function') {
                if (originalSendToGame) originalSendToGame(endpoint, data);
                return;
            }

            // Route through multi-tab
            data = data || {};
            data.playerId = playerId;

            switch (endpoint) {
                case 'buyIn':
                    if (isHostTab) {
                        hostHandleBuyIn({ playerId: playerId, amount: data.amount });
                    } else {
                        sendToHost({ type: 'buyIn', playerId: playerId, amount: data.amount });
                    }
                    break;

                case 'playerAction':
                    if (isHostTab) {
                        hostHandleAction({ playerId: playerId, action: data.action, amount: data.amount || 0 });
                    } else {
                        sendToHost({ type: 'action', playerId: playerId, action: data.action, amount: data.amount || 0 });
                    }
                    break;

                case 'startGame':
                    if (isHostTab) {
                        hostHandleStartGame({ playerId: playerId });
                    } else {
                        sendToHost({ type: 'startGame', playerId: playerId });
                    }
                    break;

                case 'leaveTable':
                    if (isHostTab) {
                        // Host can't leave easily, just notify
                        if (typeof showNotification === 'function') showNotification('Host cannot leave');
                    } else {
                        sendToHost({ type: 'leave', playerId: playerId });
                        if (typeof hideApp === 'function') hideApp();
                    }
                    break;

                case 'closeUI':
                    // Don't actually leave, just hide UI
                    break;

                default:
                    console.log('[MultiTab] Unhandled endpoint:', endpoint, data);
            }
        };
    }

    // ── Discovery ───────────────────────────────
    function startDiscovery() {
        broadcast({ type: 'ping' });

        discoveryTimer = setTimeout(function () {
            // No host responded — become host
            becomeHost();
        }, HOST_TIMEOUT);
    }

    function becomeHost() {
        isHostTab = true;
        hostId = playerId;
        engine = createEngine(BROWSER_CONFIG);

        console.log('[MultiTab] This tab is now the HOST (' + playerId + ')');

        // Host joins as the first player
        hostSelfJoin();
        updateIndicator();

        // Start heartbeat
        heartbeatTimer = setInterval(function () {
            broadcast({ type: 'heartbeat', hostId: playerId });
        }, HEARTBEAT_INTERVAL);

        // Hide mock panel when multi-tab takes over
        var mockPanel = document.getElementById('mock-panel');
        if (mockPanel) mockPanel.style.display = 'none';

        // Reset app positioning that mock mode may have set
        var appEl = document.getElementById('poker-app');
        if (appEl) {
            appEl.style.right = '';
            appEl.style.left = '';
            appEl.style.transform = '';
            appEl.style.bottom = '';
        }
    }

    function becomePlayer(remoteHostId) {
        isHostTab = false;
        hostId = remoteHostId;
        lastHostHeartbeat = Date.now();

        console.log('[MultiTab] This tab is a PLAYER (' + playerId + '), host is ' + hostId);

        // Send join request
        sendToHost({ type: 'join', playerId: playerId, playerName: '' });

        // Start heartbeat check
        heartbeatTimer = setInterval(function () {
            if (Date.now() - lastHostHeartbeat > HEARTBEAT_TIMEOUT) {
                console.log('[MultiTab] Host heartbeat lost');
                clearInterval(heartbeatTimer);
                handleHostDisconnected();
            }
        }, HEARTBEAT_INTERVAL);

        // Hide mock panel
        var mockPanel = document.getElementById('mock-panel');
        if (mockPanel) mockPanel.style.display = 'none';

        // Reset app positioning
        var appEl = document.getElementById('poker-app');
        if (appEl) {
            appEl.style.right = '';
            appEl.style.left = '';
            appEl.style.transform = '';
            appEl.style.bottom = '';
        }

        updateIndicator();
    }

    // ── Visual Indicator ────────────────────────
    function createIndicator() {
        indicatorEl = document.createElement('div');
        indicatorEl.id = 'multitab-indicator';
        indicatorEl.style.cssText =
            'position:fixed;top:8px;left:8px;z-index:100000;' +
            'background:rgba(0,0,0,0.85);color:#fff;' +
            'padding:6px 14px;border-radius:6px;' +
            'font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,sans-serif;' +
            'font-size:12px;line-height:1.4;' +
            'border:1px solid rgba(255,255,255,0.15);' +
            'pointer-events:none;user-select:none;';
        document.body.appendChild(indicatorEl);
    }

    function updateIndicator() {
        if (!indicatorEl) return;

        var roleText = isHostTab ? 'HOST' : (playerName || 'Connecting...');
        var roleColor = isHostTab ? '#ffd700' : '#4fc3f7';
        var countText = playerCount > 0 ? (' | ' + playerCount + ' player' + (playerCount !== 1 ? 's' : '')) : '';

        indicatorEl.innerHTML =
            '<span style="color:' + roleColor + ';font-weight:600;">' + escapeIndicatorHtml(roleText) + '</span>' +
            '<span style="color:rgba(255,255,255,0.6);">' + countText + '</span>';
    }

    function escapeIndicatorHtml(str) {
        var d = document.createElement('span');
        d.textContent = str;
        return d.innerHTML;
    }

    // ── Tab Closure Handling ────────────────────
    function setupBeforeUnload() {
        window.addEventListener('beforeunload', function () {
            if (isHostTab) {
                // Notify all players that host is leaving
                broadcast({ type: 'hostDisconnected' });
                // Clean up timers
                for (var key in turnTimers) {
                    clearTimeout(turnTimers[key]);
                }
            } else {
                // Notify host that this player is leaving
                broadcast({ type: 'leave', playerId: playerId, _fromId: playerId });
            }

            if (heartbeatTimer) clearInterval(heartbeatTimer);
            if (channel) channel.close();
        });
    }

    // ── Iframe Mode (embedded in test.html) ────
    function initIframeMode() {
        var params = new URLSearchParams(window.location.search);
        playerId = params.get('pid') || playerId;
        playerName = decodeURIComponent(params.get('name') || 'Player');

        console.log('[MultiTab] Iframe mode, pid=' + playerId);

        // Intercept sendToGame → route to parent frame
        window.sendToGame = function (endpoint, data) {
            data = data || {};
            window.parent.postMessage({
                _fromPlayer: true,
                pid: playerId,
                endpoint: endpoint,
                data: data
            }, '*');
        };

        // NUI messages from parent are handled directly by script.js
        // (they arrive as window 'message' events with action: 'poker:...')
        // No additional handling needed here.

        // Notify parent we're ready
        window.parent.postMessage({
            _fromPlayer: true,
            pid: playerId,
            endpoint: '_ready',
            data: {}
        }, '*');
    }

    // ── Initialization ──────────────────────────
    function init() {
        // Skip in FiveM
        if (typeof GetParentResourceName === 'function') return;

        // Iframe mode: parent page hosts the engine, we're just a UI panel
        if (window.parent !== window) {
            initIframeMode();
            return;
        }

        console.log('[MultiTab] Initializing, playerId=' + playerId);

        // Create broadcast channel
        channel = new BroadcastChannel(CHANNEL_NAME);

        // Listen for messages
        channel.onmessage = function (event) {
            var msg = event.data;
            if (!msg || !msg.type) return;

            // During discovery phase
            if (msg.type === 'pong' && !isHostTab && !hostId) {
                // A host exists — cancel becoming host
                if (discoveryTimer) {
                    clearTimeout(discoveryTimer);
                    discoveryTimer = null;
                }
                becomePlayer(msg.hostId);
                return;
            }

            // Route to appropriate handler
            if (isHostTab) {
                // Host processes incoming messages from players
                if (msg._fromId && msg._fromId !== playerId) {
                    hostHandleMessage(msg);
                }
                // Host also listens to its own broadcasts for self-play
                hostSelfHandleMessage(msg);
            } else {
                // Player processes messages from host
                playerHandleMessage(msg);
            }
        };

        // Create indicator
        createIndicator();

        // Intercept sendToGame
        interceptSendToGame();

        // Set up tab closure handling
        setupBeforeUnload();

        // Start discovery
        startDiscovery();
    }

    // ── Public API ──────────────────────────────
    return {
        init: init,
        isHost: function () { return isHostTab; },
        getPlayerId: function () { return playerId; },
        getPlayerName: function () { return playerName; },
        sendAction: function (endpoint, data) {
            if (typeof window.sendToGame === 'function') {
                window.sendToGame(endpoint, data);
            }
        }
    };
})();

// Auto-initialize when DOM is ready
if (typeof GetParentResourceName !== 'function') {
    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', function () { MultiTab.init(); });
    } else {
        MultiTab.init();
    }
}
