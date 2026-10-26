-- Wird von anderen Resources als shared_script NACH ihrer Config geladen ('@ds_orte/patch.lua').
-- Überschreibt Koordinaten in globalen Tabellen (z. B. Config.Hospitals.1.respawn) mit den Orten aus ds_orte.
-- Quelle: GlobalState.ds_orte (live), sonst data/orte.json (Serverstart, bevor ds_orte läuft).
do
    local res = GetCurrentResourceName()

    local function laden()
        local g = GlobalState.ds_orte
        if type(g) == 'table' then return g end
        local roh = LoadResourceFile('ds_orte', 'data/orte.json')
        local ok, d = pcall(json.decode, roh or '')
        return ok and type(d) == 'table' and d or {}
    end

    local function setzen(pfad, v)
        local t = _G
        local teile = {}
        for teil in pfad:gmatch('[^%.]+') do teile[#teile + 1] = tonumber(teil) or teil end
        for i = 1, #teile - 1 do
            t = t[teile[i]]
            if type(t) ~= 'table' then return false end
        end
        local feld = teile[#teile]
        local alt = t[feld]
        if type(alt) == 'vector4' or (alt == nil and v.w) then
            t[feld] = vec4(v.x, v.y, v.z, v.w or 0.0)
        else
            t[feld] = vec3(v.x, v.y, v.z)
        end
        return true
    end

    for key, v in pairs(laden()) do
        local r, pfad = key:match('^([^:]+):(.+)$')
        if r == res and type(v) == 'table' and v.x then
            if not setzen(pfad, v) then print(('[ds_orte] %s: Pfad %s nicht gefunden'):format(res, pfad)) end
        end
    end
end
