-- Disable vanilla Ponsonbys interiors

local vanillaLocations = {
    { coords = vector3(-165.249725,   -304.3988,    38.07126) }, -- Vinewood
    { coords = vector3(-709.811951,      -150.626663, 35.7531166) }, -- Rockford Hills 01
    { coords = vector3(-1448.09985,   -236.842041,      48.15098) }, -- Rockford Hills 02
}

CreateThread(function()
    for _, loc in ipairs(vanillaLocations) do
        local oldinterior = GetInteriorAtCoordsWithType(loc.coords.x, loc.coords.y, loc.coords.z, 'v_clotheshi')
        DisableInterior(oldinterior, true)
        UnpinInterior(oldinterior)
    end
end)