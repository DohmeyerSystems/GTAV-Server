-- Disable vanilla Suburban interiors

local vanillaLocations = {
    { coords = vector3(-3171.55444,   1048.27844,    20.0418434) }, -- Chumash
    { coords = vector3(124.497406,      -219.317551, 53.7364731) }, -- Vinewood
    { coords = vector3(-1194.53845,   -772.4311,      16.5020618) }, -- Vespucci
    { coords = vector3(617.226,    2759.21631,  41.26674)  }, -- Sandy Shores
}

CreateThread(function()
    for _, loc in ipairs(vanillaLocations) do
        local oldinterior = GetInteriorAtCoordsWithType(loc.coords.x, loc.coords.y, loc.coords.z, 'v_clothesmid')
        DisableInterior(oldinterior, true)
        UnpinInterior(oldinterior)
    end
end)