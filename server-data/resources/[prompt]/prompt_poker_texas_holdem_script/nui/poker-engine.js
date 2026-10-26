/**
 * poker-engine.js
 * Complete JavaScript port of the Lua poker server logic.
 * Self-contained, no external dependencies.
 * Runs in the browser for NUI testing with multiple tabs as players.
 *
 * Direct port of:
 *   server/game.lua    — deck, shuffle, hand evaluation, side pots, winner determination
 *   server/betting.lua — round flow, action processing, phase advancement
 *   server/main.lua    — table state, seat management, queue
 */

var PokerEngine = (function () {
    'use strict';

    // ---------------------------------------------------------------
    // Event system
    // ---------------------------------------------------------------
    var _listeners = {};

    function on(event, fn) {
        if (!_listeners[event]) _listeners[event] = [];
        _listeners[event].push(fn);
    }

    function off(event, fn) {
        if (!_listeners[event]) return;
        if (!fn) { _listeners[event] = []; return; }
        _listeners[event] = _listeners[event].filter(function (f) { return f !== fn; });
    }

    function emit(event) {
        if (!_listeners[event]) return;
        var args = Array.prototype.slice.call(arguments, 1);
        for (var i = 0; i < _listeners[event].length; i++) {
            try { _listeners[event][i].apply(null, args); } catch (e) { console.error('PokerEngine event error [' + event + ']:', e); }
        }
    }

    // ---------------------------------------------------------------
    // Constants
    // ---------------------------------------------------------------
    var SUITS = ['S', 'H', 'D', 'C'];
    var VALUES = ['2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K', 'A'];

    var VALUE_MAP = {
        '2': 2, '3': 3, '4': 4, '5': 5,
        '6': 6, '7': 7, '8': 8, '9': 9,
        '10': 10, 'J': 11, 'Q': 12, 'K': 13, 'A': 14
    };

    var HAND_NAMES = {
        1: 'High Card',
        2: 'One Pair',
        3: 'Two Pair',
        4: 'Three of a Kind',
        5: 'Straight',
        6: 'Flush',
        7: 'Full House',
        8: 'Four of a Kind',
        9: 'Straight Flush',
        10: 'Royal Flush'
    };

    function cardValueToNumber(value) {
        return VALUE_MAP[value] || 0;
    }

    function getHandName(rank) {
        return HAND_NAMES[rank] || 'Unknown';
    }

    // ---------------------------------------------------------------
    // Deck operations
    // ---------------------------------------------------------------

    function createDeck() {
        var deck = [];
        for (var si = 0; si < SUITS.length; si++) {
            for (var vi = 0; vi < VALUES.length; vi++) {
                deck.push({ value: VALUES[vi], suit: SUITS[si] });
            }
        }
        return deck;
    }

    function shuffleDeck(deck) {
        for (var i = deck.length - 1; i >= 1; i--) {
            var j = Math.floor(Math.random() * (i + 1));
            var tmp = deck[i];
            deck[i] = deck[j];
            deck[j] = tmp;
        }
    }

    function dealCard(deck) {
        if (deck.length === 0) return null;
        return deck.pop();
    }

    // ---------------------------------------------------------------
    // Combination generator: C(7,5) = 21 five-card combos
    // ---------------------------------------------------------------
    function combinations5(cards7) {
        var combos = [];
        var n = cards7.length;
        for (var a = 0; a < n - 4; a++) {
            for (var b = a + 1; b < n - 3; b++) {
                for (var c = b + 1; c < n - 2; c++) {
                    for (var d = c + 1; d < n - 1; d++) {
                        for (var e = d + 1; e < n; e++) {
                            combos.push([cards7[a], cards7[b], cards7[c], cards7[d], cards7[e]]);
                        }
                    }
                }
            }
        }
        return combos;
    }

    // ---------------------------------------------------------------
    // Score a single 5-card hand
    // ---------------------------------------------------------------
    function score5(cards) {
        // Sort descending by value
        var sorted = [];
        for (var i = 0; i < 5; i++) {
            sorted.push({ value: cardValueToNumber(cards[i].value), suit: cards[i].suit, card: cards[i] });
        }
        sorted.sort(function (a, b) { return b.value - a.value; });

        var vals = [];
        var suits = [];
        for (var i = 0; i < 5; i++) {
            vals.push(sorted[i].value);
            suits.push(sorted[i].suit);
        }

        // Flush check
        var isFlush = (suits[0] === suits[1]) && (suits[1] === suits[2]) && (suits[2] === suits[3]) && (suits[3] === suits[4]);

        // Straight check
        var isStraight = false;
        var straightHigh = 0;

        if (vals[0] - vals[4] === 4 &&
            vals[0] !== vals[1] && vals[1] !== vals[2] && vals[2] !== vals[3] && vals[3] !== vals[4]) {
            isStraight = true;
            straightHigh = vals[0];
        }

        // Ace-low straight: A-2-3-4-5 -> values would be 14,5,4,3,2
        if (!isStraight && vals[0] === 14 && vals[1] === 5 && vals[2] === 4 && vals[3] === 3 && vals[4] === 2) {
            isStraight = true;
            straightHigh = 5; // 5-high straight
        }

        // Count value groups
        var counts = {};
        for (var i = 0; i < 5; i++) {
            counts[vals[i]] = (counts[vals[i]] || 0) + 1;
        }

        // Build groups sorted by count desc, then value desc
        var groups = [];
        for (var v in counts) {
            if (counts.hasOwnProperty(v)) {
                groups.push({ value: parseInt(v), count: counts[v] });
            }
        }
        groups.sort(function (a, b) {
            if (a.count !== b.count) return b.count - a.count;
            return b.value - a.value;
        });

        // Determine hand rank and build score
        var handRank = 0;
        var primary = 0;
        var secondary = 0;
        var k1 = 0, k2 = 0, k3 = 0;

        if (isStraight && isFlush) {
            if (straightHigh === 14) {
                handRank = 10; // Royal Flush
                primary = 14;
            } else {
                handRank = 9; // Straight Flush
                primary = straightHigh;
            }
        } else if (groups[0].count === 4) {
            handRank = 8; // Four of a Kind
            primary = groups[0].value;
            k1 = groups[1].value;
        } else if (groups[0].count === 3 && groups[1].count === 2) {
            handRank = 7; // Full House
            primary = groups[0].value;
            secondary = groups[1].value;
        } else if (isFlush) {
            handRank = 6; // Flush
            primary = vals[0];
            secondary = vals[1];
            k1 = vals[2];
            k2 = vals[3];
            k3 = vals[4];
        } else if (isStraight) {
            handRank = 5; // Straight
            primary = straightHigh;
        } else if (groups[0].count === 3) {
            handRank = 4; // Three of a Kind
            primary = groups[0].value;
            k1 = groups[1].value;
            k2 = groups[2].value;
        } else if (groups[0].count === 2 && groups[1].count === 2) {
            handRank = 3; // Two Pair
            primary = groups[0].value;   // higher pair
            secondary = groups[1].value; // lower pair
            k1 = groups[2].value;
        } else if (groups[0].count === 2) {
            handRank = 2; // One Pair
            primary = groups[0].value;
            k1 = groups[1].value;
            k2 = groups[2].value;
            k3 = groups[3].value;
        } else {
            handRank = 1; // High Card
            primary = vals[0];
            secondary = vals[1];
            k1 = vals[2];
            k2 = vals[3];
            k3 = vals[4];
        }

        // Composite score
        // handRank * 10^10 + primary * 10^8 + secondary * 10^6 + k1 * 10^4 + k2 * 10^2 + k3
        var score = handRank * 10000000000
            + primary * 100000000
            + secondary * 1000000
            + k1 * 10000
            + k2 * 100
            + k3;

        var bestCards = [];
        for (var i = 0; i < 5; i++) {
            bestCards.push(sorted[i].card);
        }

        return { score: score, handRank: handRank, bestCards: bestCards };
    }

    // ---------------------------------------------------------------
    // Evaluate best 5-card hand from 7 cards
    // ---------------------------------------------------------------
    function evaluateHand(cards7) {
        if (!cards7 || cards7.length < 5) {
            return { score: 0, handName: 'Invalid', bestCards: [] };
        }

        var combos = combinations5(cards7);
        var bestScore = -1;
        var bestRank = 0;
        var bestCards = [];

        for (var i = 0; i < combos.length; i++) {
            var result = score5(combos[i]);
            if (result.score > bestScore) {
                bestScore = result.score;
                bestRank = result.handRank;
                bestCards = result.bestCards;
            }
        }

        return {
            score: bestScore,
            handName: getHandName(bestRank),
            bestCards: bestCards
        };
    }

    // ---------------------------------------------------------------
    // Side pot calculation
    // ---------------------------------------------------------------
    function calculateSidePots(tableState) {
        // Collect all players who contributed (ACTIVE, ALL_IN, FOLDED with totalBet>0)
        var contributors = [];
        for (var si = 1; si <= tableState.seats.length; si++) {
            var seat = tableState.seats[si - 1];
            if (!seat) continue;
            if (seat.state !== 'EMPTY' && seat.state !== 'QUEUED' && seat.totalBet > 0) {
                contributors.push({
                    seatIndex: si,
                    totalBet: seat.totalBet,
                    state: seat.state
                });
            }
        }

        if (contributors.length === 0) return [];

        // Sort by totalBet ascending
        contributors.sort(function (a, b) { return a.totalBet - b.totalBet; });

        var pots = [];
        var processedBet = 0;

        for (var i = 0; i < contributors.length; i++) {
            var contrib = contributors[i];
            var layerBet = contrib.totalBet - processedBet;
            if (layerBet > 0) {
                // Count how many players contributed at least this much
                var eligible = [];
                var potAmount = 0;
                for (var j = i; j < contributors.length; j++) {
                    potAmount += layerBet;
                    // Only ACTIVE or ALL_IN are eligible to win
                    if (contributors[j].state === 'ACTIVE' || contributors[j].state === 'ALL_IN') {
                        eligible.push(contributors[j].seatIndex);
                    }
                }
                if (potAmount > 0 && eligible.length > 0) {
                    pots.push({ amount: potAmount, eligibleSeats: eligible });
                } else if (potAmount > 0 && eligible.length === 0) {
                    // Dead money from folded players, goes to last pot or new one
                    if (pots.length > 0) {
                        pots[pots.length - 1].amount += potAmount;
                    } else {
                        // Edge case: find any active player
                        var anyEligible = [];
                        for (var k = 0; k < contributors.length; k++) {
                            if (contributors[k].state === 'ACTIVE' || contributors[k].state === 'ALL_IN') {
                                anyEligible.push(contributors[k].seatIndex);
                            }
                        }
                        pots.push({ amount: potAmount, eligibleSeats: anyEligible });
                    }
                }
                processedBet = contrib.totalBet;
            }
        }

        return pots;
    }

    // ---------------------------------------------------------------
    // Determine winners for all pots
    // ---------------------------------------------------------------
    function determineWinners(tableState) {
        // Evaluate hands for all active/all-in players
        var evaluations = {}; // seatIndex -> evaluation
        for (var si = 1; si <= tableState.seats.length; si++) {
            var seat = tableState.seats[si - 1];
            if (!seat) continue;
            if (seat.state === 'ACTIVE' || seat.state === 'ALL_IN') {
                if (seat.hand && seat.hand.length === 2 && tableState.communityCards && tableState.communityCards.length >= 3) {
                    var allCards = [];
                    for (var c = 0; c < seat.hand.length; c++) allCards.push(seat.hand[c]);
                    for (var c = 0; c < tableState.communityCards.length; c++) allCards.push(tableState.communityCards[c]);
                    evaluations[si] = evaluateHand(allCards);
                }
            }
        }

        // Build side pots
        var pots = calculateSidePots(tableState);

        // If no side pots computed, create one main pot
        if (pots.length === 0) {
            var totalPot = tableState.pot || 0;
            var eligible = [];
            for (var si in evaluations) {
                if (evaluations.hasOwnProperty(si)) {
                    eligible.push(parseInt(si));
                }
            }
            if (totalPot > 0 && eligible.length > 0) {
                pots = [{ amount: totalPot, eligibleSeats: eligible }];
            }
        }

        // For each pot, find the winner(s)
        var winnerMap = {}; // seatIndex -> {score, handName, winAmount, bestCards}

        for (var p = 0; p < pots.length; p++) {
            var pot = pots[p];
            // Find best score among eligible
            var bestScore = -1;
            for (var e = 0; e < pot.eligibleSeats.length; e++) {
                var si = pot.eligibleSeats[e];
                if (evaluations[si] && evaluations[si].score > bestScore) {
                    bestScore = evaluations[si].score;
                }
            }

            // Collect all tied winners
            var potWinners = [];
            for (var e = 0; e < pot.eligibleSeats.length; e++) {
                var si = pot.eligibleSeats[e];
                if (evaluations[si] && evaluations[si].score === bestScore) {
                    potWinners.push(si);
                }
            }

            // Split pot evenly using integer division
            if (potWinners.length > 0) {
                var share = Math.floor(pot.amount / potWinners.length);
                var remainder = pot.amount - (share * potWinners.length);

                for (var idx = 0; idx < potWinners.length; idx++) {
                    var si = potWinners[idx];
                    if (!winnerMap[si]) {
                        winnerMap[si] = {
                            seatIndex: si,
                            score: evaluations[si].score,
                            handName: evaluations[si].handName,
                            winAmount: 0,
                            bestCards: evaluations[si].bestCards
                        };
                    }
                    var amt = share;
                    // Give remainder chip(s) to first winner
                    if (idx === 0) {
                        amt += remainder;
                    }
                    winnerMap[si].winAmount += amt;
                }
            }
        }

        // Convert map to array
        var results = [];
        for (var si in winnerMap) {
            if (winnerMap.hasOwnProperty(si)) {
                results.push(winnerMap[si]);
            }
        }

        // Sort by winAmount desc
        results.sort(function (a, b) { return b.winAmount - a.winAmount; });

        return results;
    }

    // ---------------------------------------------------------------
    // Table management
    // ---------------------------------------------------------------
    // Internal registry
    var _tables = {};
    var _playerTable = {};  // playerId -> tableId
    var _playerSeat = {};   // playerId -> seatIndex (1-based)

    // Default config
    var DEFAULT_CONFIG = {
        minPlayers: 2,
        smallBlind: 25,
        bigBlind: 50,
        buyInMin: 500,
        buyInMax: 5000,
        actionTimer: 30,
        startCountdown: 5,
        roundEndDisplay: 5,
        allowRebuy: true,
        seatCount: 6
    };

    function getTableSetting(tableState, key) {
        if (tableState.config && tableState.config[key] !== undefined) {
            return tableState.config[key];
        }
        return DEFAULT_CONFIG[key];
    }

    // ---------------------------------------------------------------
    // Seat helpers (1-based indexing, matching Lua)
    // ---------------------------------------------------------------

    /**
     * Find the next occupied seat clockwise from a given index.
     * Seats are 1-based.
     */
    function nextOccupiedSeat(tableState, fromSeat, filterFn) {
        var totalSeats = tableState.seats.length;
        if (totalSeats === 0) return null;
        for (var offset = 1; offset <= totalSeats; offset++) {
            var si = ((fromSeat - 1 + offset) % totalSeats) + 1;
            var seat = tableState.seats[si - 1];
            if (seat && seat.state !== 'EMPTY' && seat.state !== 'QUEUED' && seat.state !== 'LEAVING') {
                if (!filterFn || filterFn(seat)) {
                    return si;
                }
            }
        }
        return null;
    }

    function nextActiveSeat(tableState, fromSeat) {
        return nextOccupiedSeat(tableState, fromSeat, function (seat) {
            return seat.state === 'ACTIVE';
        });
    }

    function nextInHandSeat(tableState, fromSeat) {
        return nextOccupiedSeat(tableState, fromSeat, function (seat) {
            return seat.state === 'ACTIVE' || seat.state === 'ALL_IN';
        });
    }

    function countActive(tableState) {
        var n = 0;
        for (var i = 0; i < tableState.seats.length; i++) {
            if (tableState.seats[i].state === 'ACTIVE') n++;
        }
        return n;
    }

    function countInHand(tableState) {
        var n = 0;
        for (var i = 0; i < tableState.seats.length; i++) {
            var s = tableState.seats[i].state;
            if (s === 'ACTIVE' || s === 'ALL_IN') n++;
        }
        return n;
    }

    function placeBet(seat, amount) {
        var actual = Math.min(amount, seat.chips);
        seat.chips -= actual;
        seat.bet += actual;
        seat.totalBet += actual;
        if (seat.chips === 0 && actual > 0) {
            seat.state = 'ALL_IN';
        }
        return actual;
    }

    // ---------------------------------------------------------------
    // Public helpers
    // ---------------------------------------------------------------

    function getActiveCount(tableState) {
        return countInHand(tableState);
    }

    function getSeatedCount(tableState) {
        var n = 0;
        for (var i = 0; i < tableState.seats.length; i++) {
            if (tableState.seats[i].state !== 'EMPTY') n++;
        }
        return n;
    }

    function findSeatByPlayerId(tableState, playerId) {
        for (var i = 0; i < tableState.seats.length; i++) {
            if (tableState.seats[i].playerId === playerId) {
                return i + 1; // 1-based
            }
        }
        return null;
    }

    // ---------------------------------------------------------------
    // Create table
    // ---------------------------------------------------------------
    function createTable(tableId, config) {
        config = config || {};
        var seatCount = config.seatCount || DEFAULT_CONFIG.seatCount;

        var seats = [];
        for (var i = 0; i < seatCount; i++) {
            seats.push({
                playerId: null,
                playerName: null,
                state: 'EMPTY',
                chips: 0,
                bet: 0,
                hand: [],
                totalBet: 0,
                leavingAfterRound: false
            });
        }

        var ts = {
            id: tableId,
            phase: 'IDLE',
            seats: seats,
            deck: [],
            communityCards: [],
            pot: 0,
            sidePots: [],
            dealerSeat: 0,
            activeSeat: null,
            currentBet: 0,
            lastRaiseSize: 0,
            hostSrc: null,
            bbActed: false,
            actionStartTime: null,
            config: config
        };

        _tables[tableId] = ts;
        return ts;
    }

    // ---------------------------------------------------------------
    // Add / remove player
    // ---------------------------------------------------------------
    function addPlayer(tableState, playerId, playerName) {
        // Check if player is already at a table
        if (_playerTable[playerId]) return null;

        // Find empty seat
        var seatIdx = null;
        for (var i = 0; i < tableState.seats.length; i++) {
            if (tableState.seats[i].state === 'EMPTY') {
                seatIdx = i + 1; // 1-based
                break;
            }
        }
        if (seatIdx === null) return null;

        var seat = tableState.seats[seatIdx - 1];
        seat.playerId = playerId;
        seat.playerName = playerName;
        seat.state = 'QUEUED';
        seat.chips = 0;
        seat.bet = 0;
        seat.hand = [];
        seat.totalBet = 0;
        seat.leavingAfterRound = false;

        _playerTable[playerId] = tableState.id;
        _playerSeat[playerId] = seatIdx;

        // First player becomes host
        if (!tableState.hostSrc) {
            tableState.hostSrc = playerId;
        }

        emit('seatAssigned', playerId, seatIdx);
        emit('stateUpdate', tableState, getPublicState(tableState));

        return seatIdx;
    }

    function removePlayer(tableState, playerId) {
        var seatIdx = findSeatByPlayerId(tableState, playerId);
        if (seatIdx === null) return;

        var seat = tableState.seats[seatIdx - 1];

        if (seat.state === 'ACTIVE') {
            // If it's their turn, fold
            if (tableState.activeSeat === seatIdx) {
                seat.state = 'FOLDED';
                seat.leavingAfterRound = true;
                emit('playerActed', seatIdx, 'fold', 0);
                // Check if only one left
                if (countInHand(tableState) <= 1) {
                    for (var si = 1; si <= tableState.seats.length; si++) {
                        var s = tableState.seats[si - 1];
                        if (s.state === 'ACTIVE' || s.state === 'ALL_IN') {
                            collectBetsIntoPot(tableState);
                            instantWin(tableState, si);
                            return;
                        }
                    }
                } else {
                    advanceToNextPlayer(tableState);
                }
            } else {
                seat.state = 'FOLDED';
                seat.leavingAfterRound = true;
            }
        } else if (seat.state === 'ALL_IN') {
            seat.leavingAfterRound = true;
        } else if (seat.state === 'FOLDED') {
            seat.leavingAfterRound = true;
        } else {
            // Not in a hand, free immediately
            freeSeat(tableState, seatIdx);
        }
    }

    function freeSeat(tableState, seatIndex) {
        var seat = tableState.seats[seatIndex - 1];
        if (!seat || seat.state === 'EMPTY') return;

        var playerId = seat.playerId;

        // If this player was host, reassign
        if (tableState.hostSrc === playerId) {
            tableState.hostSrc = null;
            for (var si = 1; si <= tableState.seats.length; si++) {
                if (si !== seatIndex) {
                    var s = tableState.seats[si - 1];
                    if (s.state !== 'EMPTY' && s.playerId) {
                        tableState.hostSrc = s.playerId;
                        break;
                    }
                }
            }
        }

        emit('seatCleared', playerId);

        // Clear seat
        seat.playerId = null;
        seat.playerName = null;
        seat.state = 'EMPTY';
        seat.chips = 0;
        seat.bet = 0;
        seat.totalBet = 0;
        seat.hand = [];
        seat.leavingAfterRound = false;

        // Clear player mappings
        if (playerId) {
            delete _playerTable[playerId];
            delete _playerSeat[playerId];
        }

        emit('stateUpdate', tableState, getPublicState(tableState));
    }

    // ---------------------------------------------------------------
    // Buy in
    // ---------------------------------------------------------------
    function buyIn(tableState, playerId, amount) {
        var seatIdx = findSeatByPlayerId(tableState, playerId);
        if (seatIdx === null) return false;

        var seat = tableState.seats[seatIdx - 1];
        if (!seat || seat.playerId !== playerId) return false;

        // Allow buy-in when QUEUED, or rebuy when SITTING_OUT with 0 chips
        if (seat.state === 'QUEUED') {
            amount = Math.floor(amount);
            var minBuy = getTableSetting(tableState, 'buyInMin');
            var maxBuy = getTableSetting(tableState, 'buyInMax');
            if (amount < minBuy || amount > maxBuy) return false;

            seat.chips = amount;
            seat.state = 'SEATED';
            emit('stateUpdate', tableState, getPublicState(tableState));
            return true;
        } else if (seat.state === 'SITTING_OUT' && seat.chips <= 0) {
            if (!getTableSetting(tableState, 'allowRebuy')) return false;
            amount = Math.floor(amount);
            var minBuy = getTableSetting(tableState, 'buyInMin');
            var maxBuy = getTableSetting(tableState, 'buyInMax');
            if (amount < minBuy || amount > maxBuy) return false;

            seat.chips = amount;
            seat.state = 'SEATED';
            emit('stateUpdate', tableState, getPublicState(tableState));
            return true;
        }

        return false;
    }

    // ---------------------------------------------------------------
    // Collect bets into pot helper
    // ---------------------------------------------------------------
    function collectBetsIntoPot(tableState) {
        for (var i = 0; i < tableState.seats.length; i++) {
            var seat = tableState.seats[i];
            if (seat.state !== 'EMPTY') {
                tableState.pot += seat.bet;
                seat.bet = 0;
            }
        }
    }

    // ---------------------------------------------------------------
    // Instant win (last player standing)
    // ---------------------------------------------------------------
    function instantWin(tableState, seatIndex) {
        var seat = tableState.seats[seatIndex - 1];
        if (!seat) return;

        // Calculate total pot
        var totalPot = tableState.pot;
        for (var i = 0; i < tableState.seats.length; i++) {
            if (tableState.seats[i].state !== 'EMPTY') {
                totalPot += tableState.seats[i].bet;
            }
        }

        seat.chips += totalPot;
        tableState.pot = 0;
        // Zero out all bets
        for (var i = 0; i < tableState.seats.length; i++) {
            if (tableState.seats[i].state !== 'EMPTY') {
                tableState.seats[i].bet = 0;
            }
        }

        var winnerData = [{
            seatIndex: seatIndex,
            playerName: seat.playerName,
            winAmount: totalPot,
            handName: null,
            bestCards: null
        }];

        tableState.phase = 'SHOWDOWN';
        emit('roundEnd', winnerData);
        emit('stateUpdate', tableState, getPublicState(tableState));

        // Schedule cleanup
        var displayTime = getTableSetting(tableState, 'roundEndDisplay') * 1000;
        setTimeout(function () {
            finishRound(tableState);
        }, displayTime);
    }

    // ---------------------------------------------------------------
    // Get valid actions
    // ---------------------------------------------------------------
    function getValidActions(tableState, seatIndex) {
        var seat = tableState.seats[seatIndex - 1];
        if (!seat || seat.state !== 'ACTIVE') {
            return { actions: [], callAmount: 0, minRaise: 0, maxRaise: 0 };
        }

        var actions = [];
        var toCall = tableState.currentBet - seat.bet;
        var bigBlind = getTableSetting(tableState, 'bigBlind');
        var minRaiseTo = tableState.currentBet + (tableState.lastRaiseSize || bigBlind);

        // Fold is always available
        actions.push('fold');

        if (toCall <= 0) {
            // No bet to call - can check
            actions.push('check');
        } else {
            // Must call or fold
            if (seat.chips > toCall) {
                actions.push('call');
            }
        }

        // Raise: need chips > toCall and raise must be at least minRaise
        if (seat.chips > toCall) {
            var chipsAfterCall = seat.chips - toCall;
            if (chipsAfterCall > 0) {
                var actualMinRaise = Math.max(minRaiseTo, tableState.currentBet + bigBlind);
                var raiseNeeded = actualMinRaise - seat.bet;
                if (seat.chips >= raiseNeeded) {
                    actions.push('raise');
                }
            }
        }

        // All-in is always available if player has chips
        if (seat.chips > 0) {
            actions.push('allin');
        }

        var callAmount = Math.min(toCall, seat.chips);
        var minRaiseAmt = Math.max(minRaiseTo - seat.bet, 0);
        var maxRaiseAmt = seat.chips;

        return {
            actions: actions,
            callAmount: callAmount,
            minRaise: Math.min(minRaiseAmt, maxRaiseAmt),
            maxRaise: maxRaiseAmt
        };
    }

    // ---------------------------------------------------------------
    // Start round
    // ---------------------------------------------------------------
    function startRound(tableState) {
        tableState.phase = 'DEALING';
        tableState.communityCards = [];
        tableState.pot = 0;
        tableState.sidePots = [];
        tableState.currentBet = 0;
        tableState.lastRaiseSize = 0;
        tableState.bbActed = false;

        // Reset all seated players
        for (var i = 0; i < tableState.seats.length; i++) {
            var seat = tableState.seats[i];
            if (seat.state !== 'EMPTY' && seat.state !== 'QUEUED') {
                if (seat.state === 'LEAVING' || seat.chips <= 0) {
                    seat.state = 'SITTING_OUT';
                } else {
                    seat.state = 'SEATED';
                }
                seat.bet = 0;
                seat.totalBet = 0;
                seat.hand = [];
            }
        }

        // Count eligible players
        var eligible = 0;
        for (var i = 0; i < tableState.seats.length; i++) {
            if (tableState.seats[i].state === 'SEATED' && tableState.seats[i].chips > 0) {
                eligible++;
            }
        }

        var minPlayers = getTableSetting(tableState, 'minPlayers');
        if (eligible < minPlayers) {
            tableState.phase = 'IDLE';
            emit('stateUpdate', tableState, getPublicState(tableState));
            return;
        }

        // Rotate dealer
        var totalSeats = tableState.seats.length;
        if (!tableState.dealerSeat || tableState.dealerSeat === 0) {
            // First hand: find first seated player
            for (var si = 1; si <= totalSeats; si++) {
                if (tableState.seats[si - 1].state === 'SEATED' && tableState.seats[si - 1].chips > 0) {
                    tableState.dealerSeat = si;
                    break;
                }
            }
        } else {
            var nextDealer = nextOccupiedSeat(tableState, tableState.dealerSeat, function (seat) {
                return (seat.state === 'SEATED' || seat.state === 'ACTIVE') && seat.chips > 0;
            });
            if (nextDealer) {
                tableState.dealerSeat = nextDealer;
            }
        }

        // Determine blind positions
        var smallBlindSeat, bigBlindSeat;

        if (eligible === 2) {
            // Heads-up: dealer posts small blind, other posts big blind
            smallBlindSeat = tableState.dealerSeat;
            bigBlindSeat = nextOccupiedSeat(tableState, tableState.dealerSeat, function (s) {
                return s.state === 'SEATED' && s.chips > 0;
            });
        } else {
            smallBlindSeat = nextOccupiedSeat(tableState, tableState.dealerSeat, function (s) {
                return s.state === 'SEATED' && s.chips > 0;
            });
            bigBlindSeat = nextOccupiedSeat(tableState, smallBlindSeat, function (s) {
                return s.state === 'SEATED' && s.chips > 0;
            });
        }

        var sb = getTableSetting(tableState, 'smallBlind');
        var bb = getTableSetting(tableState, 'bigBlind');

        // Create and shuffle deck
        tableState.deck = createDeck();
        shuffleDeck(tableState.deck);

        // Set all eligible players to ACTIVE
        for (var i = 0; i < tableState.seats.length; i++) {
            if (tableState.seats[i].state === 'SEATED' && tableState.seats[i].chips > 0) {
                tableState.seats[i].state = 'ACTIVE';
            }
        }

        // Post blinds
        if (smallBlindSeat && tableState.seats[smallBlindSeat - 1]) {
            placeBet(tableState.seats[smallBlindSeat - 1], sb);
        }

        if (bigBlindSeat && tableState.seats[bigBlindSeat - 1]) {
            placeBet(tableState.seats[bigBlindSeat - 1], bb);
            tableState.currentBet = tableState.seats[bigBlindSeat - 1].bet;
        }

        tableState.lastRaiseSize = bb;

        // Deal 2 hole cards to each active player
        for (var si = 1; si <= tableState.seats.length; si++) {
            var seat = tableState.seats[si - 1];
            if (seat.state === 'ACTIVE' || seat.state === 'ALL_IN') {
                var c1 = dealCard(tableState.deck);
                var c2 = dealCard(tableState.deck);
                if (c1 && c2) {
                    seat.hand = [c1, c2];
                    emit('receiveCards', seat.playerId, c1, c2);
                }
            }
        }

        // Set phase to PREFLOP
        tableState.phase = 'PREFLOP';

        // Determine first actor (UTG)
        var firstActor;
        if (eligible === 2) {
            // Heads-up: small blind (dealer) acts first preflop
            firstActor = smallBlindSeat;
        } else {
            // UTG = next active after big blind
            firstActor = nextActiveSeat(tableState, bigBlindSeat);
        }

        tableState.activeSeat = firstActor;
        tableState.actionStartTime = Date.now();

        var publicState = getPublicState(tableState);
        emit('gameStart', publicState);
        emit('stateUpdate', tableState, publicState);

        // Send yourTurn to first actor
        if (firstActor && tableState.seats[firstActor - 1] && tableState.seats[firstActor - 1].playerId) {
            var va = getValidActions(tableState, firstActor);
            emit('yourTurn', tableState.seats[firstActor - 1].playerId, {
                tableId: tableState.id,
                seatIndex: firstActor,
                actions: va.actions,
                callAmount: va.callAmount,
                minRaise: va.minRaise,
                maxRaise: va.maxRaise,
                timeLimit: getTableSetting(tableState, 'actionTimer')
            });
        }
    }

    // ---------------------------------------------------------------
    // Process player action
    // ---------------------------------------------------------------
    function processAction(tableState, playerId, action, amount) {
        // Validate it's this player's turn
        var seatIndex = tableState.activeSeat;
        if (!seatIndex) return { success: false, error: 'No active seat' };

        var seat = tableState.seats[seatIndex - 1];
        if (!seat || seat.playerId !== playerId) {
            return { success: false, error: 'Not your turn' };
        }

        if (seat.state !== 'ACTIVE') return { success: false, error: 'Seat not active' };

        var va = getValidActions(tableState, seatIndex);
        amount = amount ? Math.floor(amount) : 0;

        // Validate action is legal
        var actionLegal = false;
        for (var i = 0; i < va.actions.length; i++) {
            if (va.actions[i] === action) {
                actionLegal = true;
                break;
            }
        }

        if (!actionLegal) {
            action = 'fold';
        }

        var bb = getTableSetting(tableState, 'bigBlind');
        var broadcastAction = action;
        var broadcastAmount = 0;

        if (action === 'fold') {
            seat.state = 'FOLDED';
            // Check if only one player remains
            if (countInHand(tableState) <= 1) {
                for (var si = 1; si <= tableState.seats.length; si++) {
                    var s = tableState.seats[si - 1];
                    if (s.state === 'ACTIVE' || s.state === 'ALL_IN') {
                        collectBetsIntoPot(tableState);
                        emit('playerActed', seatIndex, broadcastAction, broadcastAmount);
                        instantWin(tableState, si);
                        return { success: true };
                    }
                }
            }

        } else if (action === 'check') {
            var toCall = tableState.currentBet - seat.bet;
            if (toCall > 0) {
                // Invalid check, force fold
                seat.state = 'FOLDED';
                broadcastAction = 'fold';
                if (countInHand(tableState) <= 1) {
                    for (var si = 1; si <= tableState.seats.length; si++) {
                        var s = tableState.seats[si - 1];
                        if (s.state === 'ACTIVE' || s.state === 'ALL_IN') {
                            collectBetsIntoPot(tableState);
                            emit('playerActed', seatIndex, broadcastAction, broadcastAmount);
                            instantWin(tableState, si);
                            return { success: true };
                        }
                    }
                }
            }

        } else if (action === 'call') {
            var toCall = tableState.currentBet - seat.bet;
            if (toCall <= 0) {
                broadcastAction = 'check';
            } else {
                var actual = placeBet(seat, toCall);
                broadcastAmount = actual;
            }

        } else if (action === 'raise') {
            var minRaiseTo = tableState.currentBet + Math.max(tableState.lastRaiseSize, bb);
            var raiseTo = amount;

            if (raiseTo < minRaiseTo) {
                raiseTo = minRaiseTo;
            }

            // Cap at player's total possible
            var maxBet = seat.bet + seat.chips;
            if (raiseTo > maxBet) {
                raiseTo = maxBet;
            }

            var needed = raiseTo - seat.bet;
            if (needed <= 0) {
                var toCall = tableState.currentBet - seat.bet;
                if (toCall > 0) {
                    placeBet(seat, toCall);
                    broadcastAction = 'call';
                    broadcastAmount = toCall;
                } else {
                    broadcastAction = 'check';
                }
            } else {
                tableState.lastRaiseSize = raiseTo - tableState.currentBet;
                var actual = placeBet(seat, needed);
                tableState.currentBet = seat.bet;
                broadcastAmount = actual;
            }

        } else if (action === 'allin') {
            var allInAmount = seat.chips;
            if (allInAmount > 0) {
                var actual = placeBet(seat, allInAmount);
                broadcastAmount = actual;
                // Update current bet if this all-in exceeds it
                if (seat.bet > tableState.currentBet) {
                    var raiseBy = seat.bet - tableState.currentBet;
                    if (raiseBy > tableState.lastRaiseSize) {
                        tableState.lastRaiseSize = raiseBy;
                    }
                    tableState.currentBet = seat.bet;
                }
            }
        }

        // Broadcast the action
        emit('playerActed', seatIndex, broadcastAction, broadcastAmount);

        // Advance
        advanceToNextPlayer(tableState);

        return { success: true };
    }

    // ---------------------------------------------------------------
    // Advance to next player
    // ---------------------------------------------------------------
    function advanceToNextPlayer(tableState) {
        // Check if only one player in hand
        if (countInHand(tableState) <= 1) {
            for (var si = 1; si <= tableState.seats.length; si++) {
                var s = tableState.seats[si - 1];
                if (s.state === 'ACTIVE' || s.state === 'ALL_IN') {
                    collectBetsIntoPot(tableState);
                    instantWin(tableState, si);
                    return;
                }
            }
        }

        // If no active players can act (all folded or all-in), run out the board
        if (countActive(tableState) <= 1) {
            if (countActive(tableState) === 0 || (countActive(tableState) === 1 && countInHand(tableState) <= 1)) {
                advancePhase(tableState);
                return;
            }

            // One active player, but multiple in hand (some all-in)
            var allMatched = true;
            for (var i = 0; i < tableState.seats.length; i++) {
                if (tableState.seats[i].state === 'ACTIVE') {
                    if (tableState.seats[i].bet < tableState.currentBet) {
                        allMatched = false;
                        break;
                    }
                }
            }

            if (allMatched) {
                advancePhase(tableState);
                return;
            }
        }

        // Check if betting round is complete
        var bettingDone = true;
        var activePlayers = 0;
        for (var i = 0; i < tableState.seats.length; i++) {
            if (tableState.seats[i].state === 'ACTIVE') {
                activePlayers++;
                if (tableState.seats[i].bet < tableState.currentBet) {
                    bettingDone = false;
                    break;
                }
            }
        }

        // Find next active player after current
        var nextSeat = nextActiveSeat(tableState, tableState.activeSeat);

        if (nextSeat === null) {
            advancePhase(tableState);
            return;
        }

        if (bettingDone && activePlayers > 0) {
            if (tableState.phase === 'PREFLOP') {
                var bbVal = getTableSetting(tableState, 'bigBlind');
                if (tableState.currentBet === bbVal && nextSeat) {
                    var nextS = tableState.seats[nextSeat - 1];
                    if (nextS && nextS.bet === bbVal && !tableState.bbActed) {
                        // Give BB their option
                        tableState.activeSeat = nextSeat;
                        tableState.actionStartTime = Date.now();
                        tableState.bbActed = true;
                        emit('stateUpdate', tableState, getPublicState(tableState));
                        var va = getValidActions(tableState, nextSeat);
                        emit('yourTurn', nextS.playerId, {
                            tableId: tableState.id,
                            seatIndex: nextSeat,
                            actions: va.actions,
                            callAmount: va.callAmount,
                            minRaise: va.minRaise,
                            maxRaise: va.maxRaise,
                            timeLimit: getTableSetting(tableState, 'actionTimer')
                        });
                        return;
                    }
                }
            }
            advancePhase(tableState);
            return;
        }

        // Move to next active player
        tableState.activeSeat = nextSeat;
        tableState.actionStartTime = Date.now();

        emit('stateUpdate', tableState, getPublicState(tableState));

        var nextS = tableState.seats[nextSeat - 1];
        if (nextS && nextS.playerId) {
            var va = getValidActions(tableState, nextSeat);
            emit('yourTurn', nextS.playerId, {
                tableId: tableState.id,
                seatIndex: nextSeat,
                actions: va.actions,
                callAmount: va.callAmount,
                minRaise: va.minRaise,
                maxRaise: va.maxRaise,
                timeLimit: getTableSetting(tableState, 'actionTimer')
            });
        }
    }

    // ---------------------------------------------------------------
    // Advance phase (deal community cards, or go to showdown)
    // ---------------------------------------------------------------
    function advancePhase(tableState) {
        // Collect bets into pot
        for (var i = 0; i < tableState.seats.length; i++) {
            var seat = tableState.seats[i];
            if (seat.state !== 'EMPTY') {
                tableState.pot += seat.bet;
                seat.bet = 0;
            }
        }
        tableState.currentBet = 0;
        tableState.lastRaiseSize = 0;
        tableState.bbActed = false;

        var phase = tableState.phase;

        if (phase === 'PREFLOP') {
            // Burn 1, deal 3
            dealCard(tableState.deck); // burn
            for (var i = 0; i < 3; i++) {
                var c = dealCard(tableState.deck);
                if (c) tableState.communityCards.push(c);
            }
            tableState.phase = 'FLOP';

        } else if (phase === 'FLOP') {
            dealCard(tableState.deck); // burn
            var c = dealCard(tableState.deck);
            if (c) tableState.communityCards.push(c);
            tableState.phase = 'TURN';

        } else if (phase === 'TURN') {
            dealCard(tableState.deck); // burn
            var c = dealCard(tableState.deck);
            if (c) tableState.communityCards.push(c);
            tableState.phase = 'RIVER';

        } else if (phase === 'RIVER') {
            resolveShowdown(tableState);
            return;
        }

        // If no one can act (all all-in), just advance again with delay
        if (countActive(tableState) <= 1 && countInHand(tableState) > 1) {
            // Run out the board
            emit('stateUpdate', tableState, getPublicState(tableState));
            setTimeout(function () {
                advancePhase(tableState);
            }, 1500);
            return;
        }

        // Find first actor: first active seat left of dealer
        var firstActor = nextActiveSeat(tableState, tableState.dealerSeat);
        tableState.activeSeat = firstActor;
        tableState.actionStartTime = Date.now();

        emit('stateUpdate', tableState, getPublicState(tableState));

        if (firstActor && tableState.seats[firstActor - 1] && tableState.seats[firstActor - 1].playerId) {
            var va = getValidActions(tableState, firstActor);
            emit('yourTurn', tableState.seats[firstActor - 1].playerId, {
                tableId: tableState.id,
                seatIndex: firstActor,
                actions: va.actions,
                callAmount: va.callAmount,
                minRaise: va.minRaise,
                maxRaise: va.maxRaise,
                timeLimit: getTableSetting(tableState, 'actionTimer')
            });
        }
    }

    // ---------------------------------------------------------------
    // Resolve showdown
    // ---------------------------------------------------------------
    function resolveShowdown(tableState) {
        tableState.phase = 'SHOWDOWN';
        tableState.activeSeat = null;

        // Make sure all bets are in the pot
        for (var i = 0; i < tableState.seats.length; i++) {
            var seat = tableState.seats[i];
            if (seat.state !== 'EMPTY') {
                tableState.pot += seat.bet;
                seat.bet = 0;
            }
        }

        var winners = determineWinners(tableState);

        // Award chips to winners
        for (var w = 0; w < winners.length; w++) {
            var seat = tableState.seats[winners[w].seatIndex - 1];
            if (seat) {
                seat.chips += winners[w].winAmount;
            }
        }

        tableState.pot = 0;

        // Build winner data with hand reveals for all active/all-in players
        var winnerData = [];
        for (var w = 0; w < winners.length; w++) {
            var seat = tableState.seats[winners[w].seatIndex - 1];
            winnerData.push({
                seatIndex: winners[w].seatIndex,
                playerName: seat ? seat.playerName : 'Unknown',
                winAmount: winners[w].winAmount,
                handName: winners[w].handName,
                bestCards: winners[w].bestCards,
                holeCards: seat ? seat.hand : []
            });
        }

        // Also include losing hands that were in at showdown (for reveal)
        for (var si = 1; si <= tableState.seats.length; si++) {
            var seat = tableState.seats[si - 1];
            if (seat.state === 'ACTIVE' || seat.state === 'ALL_IN') {
                var found = false;
                for (var w = 0; w < winners.length; w++) {
                    if (winners[w].seatIndex === si) { found = true; break; }
                }
                if (!found && seat.hand && seat.hand.length === 2) {
                    var allCards = [];
                    for (var c = 0; c < seat.hand.length; c++) allCards.push(seat.hand[c]);
                    for (var c = 0; c < tableState.communityCards.length; c++) allCards.push(tableState.communityCards[c]);
                    var eval_ = evaluateHand(allCards);
                    winnerData.push({
                        seatIndex: si,
                        playerName: seat.playerName,
                        winAmount: 0,
                        handName: eval_.handName,
                        bestCards: eval_.bestCards,
                        holeCards: seat.hand
                    });
                }
            }
        }

        emit('roundEnd', winnerData);
        emit('stateUpdate', tableState, getPublicState(tableState));

        // Schedule cleanup
        var displayTime = getTableSetting(tableState, 'roundEndDisplay') * 1000;
        setTimeout(function () {
            finishRound(tableState);
        }, displayTime);
    }

    // ---------------------------------------------------------------
    // Finish round
    // ---------------------------------------------------------------
    function finishRound(tableState) {
        tableState.phase = 'ROUND_END';
        tableState.deck = [];
        tableState.communityCards = [];
        tableState.activeSeat = null;
        tableState.actionStartTime = null;

        // Handle players who need to leave or are busted
        for (var si = 1; si <= tableState.seats.length; si++) {
            var seat = tableState.seats[si - 1];
            if (seat.state === 'LEAVING' || seat.leavingAfterRound) {
                seat.leavingAfterRound = false;
                freeSeat(tableState, si);
            } else if (seat.state !== 'EMPTY' && seat.state !== 'QUEUED') {
                if (seat.chips <= 0) {
                    var allowRebuy = getTableSetting(tableState, 'allowRebuy');
                    if (allowRebuy) {
                        seat.state = 'SITTING_OUT';
                    } else {
                        freeSeat(tableState, si);
                    }
                } else {
                    seat.state = 'SEATED';
                    seat.bet = 0;
                    seat.totalBet = 0;
                    seat.hand = [];
                }
            }
        }

        // Check if enough players for another round
        var seatedWithChips = 0;
        for (var i = 0; i < tableState.seats.length; i++) {
            if (tableState.seats[i].state === 'SEATED' && tableState.seats[i].chips > 0) {
                seatedWithChips++;
            }
        }

        var minPlayers = getTableSetting(tableState, 'minPlayers');

        if (seatedWithChips >= minPlayers) {
            // Auto-start next round after brief delay
            tableState.phase = 'IDLE';
            emit('stateUpdate', tableState, getPublicState(tableState));
            var countdown = getTableSetting(tableState, 'startCountdown') * 1000;
            setTimeout(function () {
                // Re-check
                var stillEnough = 0;
                for (var i = 0; i < tableState.seats.length; i++) {
                    var s = tableState.seats[i].state;
                    if ((s === 'SEATED' || s === 'ACTIVE') && tableState.seats[i].chips > 0) {
                        stillEnough++;
                    }
                }
                if (tableState.phase === 'IDLE' && stillEnough >= minPlayers) {
                    startRound(tableState);
                }
            }, countdown);
        } else {
            tableState.phase = 'IDLE';
            emit('stateUpdate', tableState, getPublicState(tableState));
        }
    }

    // ---------------------------------------------------------------
    // Get public state (sanitized, no hole cards except for forPlayerId)
    // ---------------------------------------------------------------
    function getPublicState(tableState, forPlayerId) {
        var publicSeats = {};
        var mySeatIndex = null;

        for (var si = 1; si <= tableState.seats.length; si++) {
            var seat = tableState.seats[si - 1];
            var seatData = {
                playerId: seat.playerId,
                playerName: seat.playerName,
                state: seat.state,
                chips: seat.chips,
                bet: seat.bet,
                totalBet: seat.totalBet
                // NO hand/cards sent here by default
            };

            // Include hole cards only for the requesting player
            if (forPlayerId && seat.playerId === forPlayerId) {
                seatData.hand = seat.hand;
                mySeatIndex = si - 1; // 0-based for JS consumption
            }

            publicSeats[si - 1] = seatData; // 0-based for JS consumption
        }

        return {
            id: tableState.id,
            phase: tableState.phase,
            seats: publicSeats,
            pot: tableState.pot,
            communityCards: tableState.communityCards || [],
            dealerSeat: tableState.dealerSeat ? tableState.dealerSeat - 1 : null, // 0-based
            activeSeat: tableState.activeSeat ? tableState.activeSeat - 1 : null, // 0-based
            currentBet: tableState.currentBet,
            hostSrc: tableState.hostSrc,
            actionStartTime: tableState.actionStartTime,
            actionTimer: getTableSetting(tableState, 'actionTimer'),
            mySeatIndex: mySeatIndex
        };
    }

    // ---------------------------------------------------------------
    // Public API
    // ---------------------------------------------------------------
    return {
        // Event system
        on: on,
        off: off,
        emit: emit,

        // Deck & Cards
        createDeck: createDeck,
        shuffleDeck: shuffleDeck,
        dealCard: dealCard,
        cardValueToNumber: cardValueToNumber,

        // Hand Evaluation
        evaluateHand: evaluateHand,
        determineWinners: determineWinners,
        calculateSidePots: calculateSidePots,

        // Game Flow
        createTable: createTable,
        addPlayer: addPlayer,
        removePlayer: removePlayer,
        buyIn: buyIn,
        startRound: startRound,
        processAction: processAction,
        getValidActions: getValidActions,
        getPublicState: getPublicState,

        // Helpers
        getActiveCount: getActiveCount,
        getSeatedCount: getSeatedCount,
        findSeatByPlayerId: findSeatByPlayerId,

        // Internal access for testing
        _tables: _tables,
        _playerTable: _playerTable,
        _playerSeat: _playerSeat,

        // Constants
        SUITS: SUITS,
        VALUES: VALUES,
        DEFAULT_CONFIG: DEFAULT_CONFIG
    };
})();
