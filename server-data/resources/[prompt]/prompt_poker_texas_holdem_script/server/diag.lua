-- Support diagnostic backend: returns a read-only state snapshot for /pokerdiag.
-- Always available (no state changes). Verbose per-action logs live behind Config.Debug.
lib.callback.register('prompt_poker:diag', function(source)
    local inv = 'none'
    for _, n in ipairs({ 'ox_inventory', 'qs-inventory', 'ps-inventory', 'codem-inventory', 'qb-inventory' }) do
        if GetResourceState(n) == 'started' then inv = n break end
    end

    local okBal, bal = pcall(Framework.GetBalance, source, nil)

    return {
        framework        = (Framework.GetName and Framework.GetName()) or '?',
        inventory        = inv,
        currencyModeCfg  = Config.CurrencyMode,
        moneyType        = Config.MoneyType,
        resolved         = (Framework.ResolveTableCurrency and Framework.ResolveTableCurrency(nil)) or '?',
        balance          = okBal and bal or 'n/a',
        casinoRunning    = GetResourceState('ovr_casino_prompt') == 'started',
        casinoUsingChips = GlobalState.casinoUsingChips,
        casinoCurrency   = GlobalState.casinoCurrency,
        chairAnim        = (Config.ChairAnim and Config.ChairAnim.enabled) or false,
        freePlay         = (Config.Defaults and Config.Defaults.freePlay) or false,
    }
end)
