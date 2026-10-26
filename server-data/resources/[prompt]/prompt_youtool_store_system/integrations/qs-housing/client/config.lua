--[[
    qs-housing Integration Configuration
    
    Edit these settings to customize the integration.
]]

return {
    -- Enable/disable the integration
    enabled = true,
    
    -- Show debug messages in console
    debug = false,
    
    -- Delay before syncing catalog (ms)
    -- Increase if qs-housing loads slowly
    syncDelay = 5000,
    
    -- Default category for items that don't match any qs-housing category
    -- Options: 'decals', 'painting', 'plant', etc.
    defaultCategory = 'decals',
    
    -- Image settings
    -- Set to true after copying images to qs-housing/web/images/youtool/
    imagesEnabled = true,
    
    -- Path where images are stored
    -- Default: qs-housing folder (requires copying images)
    -- Alternative: 'https://your-cdn.com/youtool/' for external hosting
    imagePath = 'nui://qs-housing/web/images/youtool/',
}
