--[[
    ps-housing Integration Configuration
    
    YouTool sells furniture → Items added to property database → 
    Player places them via ps-housing's Furniture Menu (radial menu)
    
    NOTE: This integration does NOT add items to ps-housing's shop catalog.
    Items are only purchasable from YouTool Store, then placeable via ps-housing.
]]

return {
    -- Enable/disable the integration entirely
    enabled = true,
    
    -- Show debug messages in F8 console
    debug = false,
}
