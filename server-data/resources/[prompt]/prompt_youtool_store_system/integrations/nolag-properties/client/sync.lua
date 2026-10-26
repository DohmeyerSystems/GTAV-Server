--[[
    nolag_properties Client Sync (stub)
    
    Unlike qs-housing and ps-housing, nolag_properties does NOT expose
    InsertFurniture / InsertFurnitureCategory as exports. These are internal
    globals only accessible from within nolag's own resource context.
    
    Catalog registration is handled by a separate file that must be placed
    inside nolag_properties:
    
        nolag_properties/custom/furniture/youtool_catalog.lua
    
    This file is shipped at:
        integrations/nolag-properties/nolag_install/youtool_catalog.lua
    
    See the README for installation instructions.
]]

-- Nothing to do here -- registration happens inside nolag's resource
if GetResourceState('nolag_properties') == 'started' then
    print('[YouTool NoLag] Client sync handled by youtool_catalog.lua inside nolag_properties/custom/furniture/')
end
