-- Disable vanilla Fleeca Bank interiors

local vanillaLocations = {
    { coords = vector3(145.416824,   -1039.277,    28.4378834) }, -- Legion Square
    { coords = vector3(309.74646,      -277.644165, 53.2345963) }, -- Vinewood
    { coords = vector3(-355.435852,   -48.5326,      48.1063843) }, -- Rockford Hills 01
    { coords = vector3(-1216.7616,   -333.000763,      36.85084) }, -- Rockford Hills 02
    { coords = vector3(1179.74475,     2706.985,   37.15784)   }, -- Sandy Shores
}

CreateThread(function()
    for _, loc in ipairs(vanillaLocations) do
        local oldinterior = GetInteriorAtCoordsWithType(loc.coords.x, loc.coords.y, loc.coords.z, 'v_genbank')
        DisableInterior(oldinterior, true)
        UnpinInterior(oldinterior)
    end
end)

CreateThread(function()
    local oldinterior = GetInteriorAtCoordsWithType(-2962.59131,    478.238037,  14.7668953,  'hei_generic_bank_dlc')
    DisableInterior(oldinterior, true)
    UnpinInterior(oldinterior)
end)