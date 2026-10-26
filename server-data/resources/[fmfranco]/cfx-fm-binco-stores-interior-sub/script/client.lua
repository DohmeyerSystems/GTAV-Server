-- Disable vanilla Binco Stores interiors

local vanillaLocations = {
    { coords = vector3(-1101.90662,   2709.70752,    17.9284725) }, -- Zancudo
    { coords = vector3(5.263491,      6513.293, 30.6984558) }, -- Paleto
    { coords = vector3(1693.45923,   4823.674,      40.8837166) }, -- Grapeseed
    { coords = vector3(425.244934,    -805.33136,  28.3117485)  }, -- Legion Square
    { coords = vector3(-823.0248,    -1074.29822,  10.14872)  }, -- Little Seoul
    { coords = vector3(1195.75842,    2709.89478,  37.043232)  }, -- Sandy Shores
    { coords = vector3(75.7078857,    -1393.81848,  28.19675)  }, -- South Side
}

CreateThread(function()
    for _, loc in ipairs(vanillaLocations) do
        local oldinterior = GetInteriorAtCoordsWithType(loc.coords.x, loc.coords.y, loc.coords.z, 'v_clotheslo')
        DisableInterior(oldinterior, true)
        UnpinInterior(oldinterior)
    end
end)