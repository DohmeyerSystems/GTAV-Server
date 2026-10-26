--[[
    server/_debug.lua
    Comprehensive debug logging for poker game logic
    Loads first (underscore sorts before alpha)
]]

local PREFIX = '\27[36m[POKER-DBG]\27[0m'  -- cyan prefix

--- Format a card for logging: "Ah", "Kd", "10c"
---@param card table {suit, value}
---@return string
local function fmtCard(card)
    if not card then return '??' end
    local suitChar = { S = 's', H = 'h', D = 'd', C = 'c' }
    return (card.value or '?') .. (suitChar[card.suit] or '?')
end

--- Format an array of cards
---@param cards table[]
---@return string
local function fmtCards(cards)
    if not cards or #cards == 0 then return '[]' end
    local parts = {}
    for _, c in ipairs(cards) do
        parts[#parts + 1] = fmtCard(c)
    end
    return '[' .. table.concat(parts, ' ') .. ']'
end

--- Format seat states for a table snapshot
---@param ts table TableState
---@return string
local function fmtSeats(ts)
    if not ts or not ts.seats then return '{}' end
    local parts = {}
    for si, seat in pairs(ts.seats) do
        if seat.state ~= 'EMPTY' then
            parts[#parts + 1] = string.format(
                'S%d(%s pid=%s chips=%d bet=%d totBet=%d hand=%s)',
                si,
                seat.state or '?',
                tostring(seat.playerId or '-'),
                seat.chips or 0,
                seat.bet or 0,
                seat.totalBet or 0,
                fmtCards(seat.hand)
            )
        end
    end
    if #parts == 0 then return '{empty}' end
    return table.concat(parts, ', ')
end

--- Format valid actions
---@param va table
---@return string
local function fmtActions(va)
    if not va or not va.actions then return '{}' end
    return string.format('{%s call=%d minR=%d maxR=%d}',
        table.concat(va.actions, '/'),
        va.callAmount or 0,
        va.minRaise or 0,
        va.maxRaise or 0
    )
end

--- Main debug log function
---@param category string short tag: EVENT, ACTION, PHASE, DEAL, BET, WIN, etc.
---@param msg string
---@param ... any format args
function dbg(category, msg, ...)
    if not Config.Debug then return end
    local formatted = string.format(msg, ...)
    print(string.format('%s [%s] %s', PREFIX, category, formatted))
end

--- Log full table state snapshot
---@param tableId integer
---@param label string context label
function dbgSnapshot(tableId, label)
    if not Config.Debug then return end
    local ts = tables and tables[tableId]
    if not ts then
        dbg('SNAP', 'T%d %s — table not found', tableId, label)
        return
    end
    dbg('SNAP', 'T%d %s — phase=%s pot=%d curBet=%d dealer=S%s active=S%s lastRaise=%d',
        tableId, label,
        ts.phase or '?',
        ts.pot or 0,
        ts.currentBet or 0,
        tostring(ts.dealerSeat or '-'),
        tostring(ts.activeSeat or '-'),
        ts.lastRaiseSize or 0
    )
    dbg('SNAP', 'T%d   community=%s', tableId, fmtCards(ts.communityCards))
    dbg('SNAP', 'T%d   seats: %s', tableId, fmtSeats(ts))
end

-- Export helpers for use in other files
_dbgFmtCard = fmtCard
_dbgFmtCards = fmtCards
_dbgFmtSeats = fmtSeats
_dbgFmtActions = fmtActions

-----------------------------------------------------------
-- Economy self-test: /pokertest [buyIn]
-- Simulates a full money cycle (buy-in -> win cash-out -> buy-in -> loss
-- cash-out) through the REAL Framework money functions, so you can verify the
-- casino-chip / cash integration without a second player. Net-zero: it grants a
-- test stake up front and reclaims it at the end, so your balance is unchanged.
-- Only registered when Config.Debug = true.
-----------------------------------------------------------
if Config.Debug then
    RegisterCommand('pokertest', function(source, args)
        local src = source
        if src == 0 then
            print('[pokertest] Run this in-game as a player (needs a source).')
            return
        end

        local buyIn = math.floor(tonumber(args[1]) or 500)
        if buyIn < 1 then buyIn = 500 end

        local function L(msg) print(('\27[35m[POKERTEST]\27[0m %s'):format(msg)) end
        local function curBal() return (Framework.GetBalance(src, nil)) end

        local startBal, mode, label = Framework.GetBalance(src, nil)
        L(('mode=%s (%s)  start balance=%d  buyIn=%d'):format(mode, label, startBal, buyIn))

        if mode == 'free' then
            L('FREE-PLAY mode -> no real currency moves. Start a framework/casino to test chips or cash.')
            return
        end

        L(('grant test stake +%d ...'):format(buyIn))
        Framework.AddMoney(src, buyIn, nil, 'pokertest_grant')

        local can = Framework.HasMoney(src, buyIn, nil)
        L(('BUY-IN  HasMoney(%d) = %s'):format(buyIn, tostring(can)))
        if not can then
            L('ABORT -> HasMoney false right after granting. Currency likely misconfigured (item not registered?). See the [prompt_poker:framework] lines above.')
            return
        end
        Framework.RemoveMoney(src, buyIn, nil, 'pokertest_buyin')
        L(('  bought in    -> balance=%d'):format(curBal()))

        local won = buyIn + math.floor(buyIn * 0.6)
        Framework.AddMoney(src, won, nil, 'pokertest_win')
        L(('WIN cash-out +%d -> balance=%d'):format(won, curBal()))

        Framework.RemoveMoney(src, buyIn, nil, 'pokertest_buyin2')
        L(('BUY-IN #2  -%d -> balance=%d'):format(buyIn, curBal()))

        local lost = math.floor(buyIn * 0.4)
        Framework.AddMoney(src, lost, nil, 'pokertest_loss')
        L(('LOSS cash-out +%d -> balance=%d'):format(lost, curBal()))

        Framework.RemoveMoney(src, buyIn, nil, 'pokertest_reclaim')

        local endBal = curBal()
        local delta = endBal - startBal
        L(('DONE  final=%d  start=%d  net=%d'):format(endBal, startBal, delta))
        if delta == 0 then
            L('\27[32mPASS\27[0m -> buy-in / win / loss / cash-out all moved the right currency and netted to zero.')
        else
            L(('\27[31mCHECK\27[0m -> expected net 0, got %d. A RemoveMoney/AddMoney likely failed (chip item missing/unregistered, or inventory full).'):format(delta))
        end
    end, false)

    print('[prompt_poker] ^2Debug:^0 /pokertest [buyIn] registered (Config.Debug is on)')
end
