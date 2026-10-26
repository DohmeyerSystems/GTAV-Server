-- Support diagnostic: /pokerdiag
-- Read-only snapshot a player can copy from the F8 console and send to support.
-- Always available (no state changes). Verbose per-action logs live behind Config.Debug.
RegisterCommand('pokerdiag', function()
    local d = lib.callback.await('prompt_poker:diag', false)
    if not d then
        print('[pokerdiag] no response from server (is the resource running?)')
        return
    end

    local out = table.concat({
        '',
        '=== POKER DIAG · v' .. (GetResourceMetadata(cache.resource, 'version', 0) or '?') .. ' ===',
        ('framework: %s   inventory: %s'):format(tostring(d.framework), tostring(d.inventory)),
        ('CurrencyMode(cfg): %s   MoneyType: %s   freePlay: %s'):format(tostring(d.currencyModeCfg), tostring(d.moneyType), tostring(d.freePlay)),
        ('resolved currency: %s   your balance: %s'):format(tostring(d.resolved), tostring(d.balance)),
        ('casino running: %s   usingChips: %s   currency: %s'):format(tostring(d.casinoRunning), tostring(d.casinoUsingChips), tostring(d.casinoCurrency)),
        ('ChairAnim: %s   ox_lib: %s'):format(tostring(d.chairAnim), GetResourceMetadata('ox_lib', 'version', 0) or '?'),
        'need more? set Config.Debug = true, reproduce, then send the F8 console.',
        '=========================',
    }, '\n')
    print(out)
end, false)
