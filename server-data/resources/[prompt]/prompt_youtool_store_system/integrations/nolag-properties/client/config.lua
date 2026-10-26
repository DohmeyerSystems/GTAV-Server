--[[
    nolag_properties Integration Configuration
    
    Edit these settings to customize the integration.
]]

return {
    -- Enable/disable the integration
    enabled = true,
    
    -- Show debug messages in console
    debug = false,
    
    -- Delay before syncing catalog to nolag furniture config (ms)
    -- Increase if nolag_properties loads slowly
    syncDelay = 5000,
    
    -- Category name for YouTool items in the nolag furniture menu
    categoryKey = 'youtool',
    categoryLabel = 'YouTool Store',
    categoryIcon = '', -- URL to icon image (leave empty for default)
    
    -- Background color for YouTool items in nolag furniture menu
    -- Uses rgba format for subtle branding
    itemBackground = 'rgba(59, 130, 246, 0.15)',
}
