return {
    serverName = 'Server',
    defaultSpawn = vec4(-540.58, -212.02, 37.65, 208.88),
    notifyPosition = 'top-right', -- 'top' | 'top-right' | 'top-left' | 'bottom' | 'bottom-right' | 'bottom-left'
    -- [ds_einreise] Startgegenstände (Ausweis, Handy) vergibt ds_einreise nach der Einreise.
    -- Die Upstream-Einträge setzen qbx_idcard voraus, das nicht installiert ist.
    ---@type { name: string, amount: integer, metadata: fun(source: number): table }[]
    starterItems = {},
}
