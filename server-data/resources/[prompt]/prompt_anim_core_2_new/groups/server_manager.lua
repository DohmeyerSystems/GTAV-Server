--[[
    ═══════════════════════════════════════════════════════════════════════════
    PROP GROUP MANAGER - SERVER SIDE
    ═══════════════════════════════════════════════════════════════════════════
    
    Handles:
    - Group creation/loading/editing/deleting (auto-persisted to file)
    - File persistence (groups/saved_groups.json)
    - Permission checks (ACE + creator license)
    - Auto-loading groups on server start
    
    ═══════════════════════════════════════════════════════════════════════════
]]--

local config = require 'config.config_s'
local cconfig = require 'config.config_c'
local mapreg = require 'server.map_registry'

-- Active group editing sessions (per player source)
local activeSessions = {}

-- Loaded groups (currently spawned) - maps groupName -> list of instanceNames
local loadedGroups = {}

-- File path for saved groups
local GROUPS_FILE = "groups/saved_groups.json"

--[[
    ═══════════════════════════════════════════════════════════════════════════
    UTILITY FUNCTIONS
    ═══════════════════════════════════════════════════════════════════════════
]]--

--- Get player license identifier (framework-agnostic)
---@param source number Player server ID
---@return string? license
local function GetPlayerLicense(source)
    local license = GetPlayerIdentifierByType(source, 'license')
    if not license then
        for _, id in ipairs(GetPlayerIdentifiers(source)) do
            if string.find(id, 'license:') then
                license = id
                break
            end
        end
    end
    return license
end

--- Check if a player has permission for a group action
---@param source number Player server ID
---@param groupData? table Group data (for creator check)
---@param action 'create'|'edit'|'delete'|'load'|'unload'|'autoload'
---@return boolean hasPermission
local function HasGroupPermission(source, groupData, action)
    local aceGroup = config.gymCreator.restricted
    local isAdmin = false

    if aceGroup and aceGroup ~= false then
        isAdmin = IsPlayerAceAllowed(source, 'command.gymcreator')
    else
        isAdmin = true -- No restriction set, everyone has access
    end

    -- Admin always has full access
    if isAdmin then return true end

    -- Creator-based permissions
    if groupData and groupData.creatorLicense then
        local playerLicense = GetPlayerLicense(source)
        if playerLicense and playerLicense == groupData.creatorLicense then
            if action == 'edit' and config.groups.creatorCanEdit then
                return true
            end
            if action == 'delete' and config.groups.creatorCanDelete then
                return true
            end
        end
    end

    return false
end

--[[
    ═══════════════════════════════════════════════════════════════════════════
    FILE OPERATIONS
    ═══════════════════════════════════════════════════════════════════════════
]]--

local function LoadGroupsFromFile()
    local file = LoadResourceFile(GetCurrentResourceName(), GROUPS_FILE)

    if not file then
        lib.print.debug("[GROUP MANAGER] No saved groups file found")
        return {}
    end

    local success, groups = pcall(json.decode, file)

    if not success then
        lib.print.error("[GROUP MANAGER] Failed to parse saved_groups.json")
        return {}
    end

    return groups or {}
end

local function SaveGroupsToFile(groups)
    local json_data = json.encode(groups, {indent = true})

    if not json_data then
        lib.print.error("[GROUP MANAGER] Failed to encode groups to JSON")
        return false
    end

    SaveResourceFile(GetCurrentResourceName(), GROUPS_FILE, json_data, -1)
    return true
end

--[[
    ═══════════════════════════════════════════════════════════════════════════
    GROUP LOADING / UNLOADING (using existing exports)
    ═══════════════════════════════════════════════════════════════════════════
]]--

--- Build a location config from group data and load it via CreateGymLocation
---@param groupName string
---@param groupData table
---@return boolean success
local function LoadGroupLocation(groupName, groupData)
    local props = groupData.props
    if not props or #props == 0 then
        lib.print.warn(string.format("[GROUP MANAGER] Group '%s' has no props to load", groupName))
        return false
    end

    -- Calculate center coords from all props
    local sumX, sumY, sumZ = 0, 0, 0
    for _, prop in ipairs(props) do
        local c = prop.coords
        sumX = sumX + c.x
        sumY = sumY + c.y
        sumZ = sumZ + c.z
    end
    local count = #props
    local centerCoords = vector3(sumX / count, sumY / count, sumZ / count)

    -- Build props table grouped by equipment type
    local propsTable = {}
    for _, prop in ipairs(props) do
        if not propsTable[prop.equipmentType] then
            propsTable[prop.equipmentType] = {}
        end
        if prop.bar then
            table.insert(propsTable[prop.equipmentType], {
                coords = vector4(prop.coords.x, prop.coords.y, prop.coords.z, prop.coords.w),
                bar = vector4(prop.bar.x, prop.bar.y, prop.bar.z, prop.bar.w)
            })
        else
            table.insert(propsTable[prop.equipmentType], vector4(prop.coords.x, prop.coords.y, prop.coords.z, prop.coords.w))
        end
    end

    local locationName = "group_" .. groupName

    local locationData = {
        coords = centerCoords,
        props = propsTable,
        -- Explicit per-location membership flag (group toggle) — flows through
        -- CreateGymLocation so the membership gate reads it directly.
        requireMembership = groupData.requireMembership == true,
        -- Per-location blip opt-out (default on); forwarded so the group's map
        -- blip honours the create-time / toggle flag.
        blip = groupData.blip ~= false,
    }

    local success, err = exports[cache.resource]:CreateGymLocation(locationName, locationData)
    if not success then
        lib.print.error(string.format("[GROUP MANAGER] Failed to create location for group '%s': %s", groupName, err or "unknown"))
        return false
    end

    -- Track loaded group (including despawn data for late-joiner sync)
    loadedGroups[groupName] = {
        locationName = locationName,
        propCount = count,
        despawnedEntities = groupData.despawnedEntities or {},
    }

    -- Notify clients about despawned entities
    local despawnedEntities = groupData.despawnedEntities
    if despawnedEntities and #despawnedEntities > 0 then
        TriggerClientEvent('gym_group:despawnEntities', -1, locationName, despawnedEntities)
        lib.print.info(string.format("[GROUP MANAGER] Sent despawn request for group '%s' (%d entities)", groupName, #despawnedEntities))
    end

    lib.print.info(string.format("[GROUP MANAGER] Loaded group '%s' as location '%s' (%d props, %d despawned)", groupName, locationName, count, despawnedEntities and #despawnedEntities or 0))
    return true
end

--- Push a group's CURRENT despawn list to every client so marks apply live
--- instead of only at group load. No-op when the group isn't loaded (there is no
--- location for clients to key the data against yet — it applies on load).
--- An empty list must go out as respawnEntities: the despawnEntities handler
--- early-returns on an empty table and would leave stale data monitoring.
---@param groupName string
---@param entities table[]? current despawnedEntities for the group
local function BroadcastDespawnState(groupName, entities)
    local loaded = loadedGroups[groupName]
    if not loaded then return end

    local locationName = loaded.locationName
    loaded.despawnedEntities = entities or {}

    if entities and #entities > 0 then
        TriggerClientEvent('gym_group:despawnEntities', -1, locationName, entities)
    else
        TriggerClientEvent('gym_group:respawnEntities', -1, locationName)
    end
end

--- Unload a group by removing its gym location
---@param groupName string
---@return boolean success
local function UnloadGroupLocation(groupName)
    if not loadedGroups[groupName] then
        return false
    end

    local locationName = loadedGroups[groupName].locationName

    -- Notify clients to stop despawn monitoring and respawn entities
    TriggerClientEvent('gym_group:respawnEntities', -1, locationName)

    exports[cache.resource]:RemoveGymLocation(locationName)

    loadedGroups[groupName] = nil

    lib.print.info(string.format("[GROUP MANAGER] Unloaded group '%s'", groupName))
    return true
end

--- Flatten a location's props table into a display list for the NUI.
---@param propsTable table<string, (vector4|table)[]>
---@return table[] list of { type, x, y, z, w }
local function SummarizeProps(propsTable)
    local out = {}
    for equipmentType, list in pairs(propsTable or {}) do
        for _, c in ipairs(list) do
            local v = (type(c) == 'table' and c.coords) and c.coords or c
            out[#out+1] = { type = equipmentType, x = v.x, y = v.y, z = v.z, w = v.w or 0.0 }
        end
    end
    return out
end

--- Flatten a GROUP's flat prop array into the NUI display list, preserving the
--- exact insertion order of the stored/session `props` array and stamping each
--- entry with its 1-based `index`. This index is what the NUI posts back for
--- move/delete and what `gym_group:removeProp`/`updateProp` index into
--- `activeSessions[src].props`, so it MUST match that flat array — never regroup
--- a group's props by equipment type here (that reorders and breaks the index).
---@param props table[] flat list of { equipmentType, coords{ x,y,z,w }, bar? }
---@return table[] list of { type, x, y, z, w, index }
local function FlattenGroupProps(props)
    local out = {}
    for i, p in ipairs(props or {}) do
        local c = p.coords or p
        out[#out+1] = { type = p.equipmentType, x = c.x, y = c.y, z = c.z, w = c.w or 0.0, index = i }
    end
    return out
end

--- Same contract as FlattenGroupProps for the world props a group deletes on
--- load: the emitted `index` must match `activeSessions[src].despawnedEntities`,
--- which is what gym_group:removeDespawnEntity indexes into.
---@param entities table[] list of { model, coords{ x,y,z }, heading? }
---@return table[] list of { model, x, y, z, index }
local function FlattenDespawned(entities)
    local out = {}
    for i, e in ipairs(entities or {}) do
        local c = e.coords or e
        out[#out+1] = { model = e.model, x = c.x, y = c.y, z = c.z, index = i }
    end
    return out
end

--[[
    ═══════════════════════════════════════════════════════════════════════════
    CALLBACKS FOR MENU
    ═══════════════════════════════════════════════════════════════════════════
]]--

lib.callback.register('gym_group:checkPermission', function(source)
    return HasGroupPermission(source, nil, 'create')
end)

--- Unified location list for the gym builder NUI, grouped by origin:
--- editable groups (saved_groups.json), read-only config locations, and
--- read-only locations created by external scripts (keyed by resource name).
lib.callback.register('gym_builder:getLocations', function(source)
    if not HasGroupPermission(source, nil, 'create') then return nil end

    local registry = PGym.modules['server.registry']
    local overrides = PGym.modules['groups.server_overrides']
    local playerLicense = GetPlayerLicense(source)

    -- Groups (editable) from saved_groups.json. When THIS player has an active
    -- editing session for a group, its live session prop array (which
    -- move/delete/removeProp mutate) is the source of truth for the display —
    -- the file lags until save — so the 1-based indices the NUI shows always
    -- line up with `activeSessions[source].props`. Props are emitted flat, in
    -- insertion order, NEVER regrouped by equipment type (that would reorder
    -- them and desync the index).
    local session = activeSessions[source]
    local groups = {}
    for _, g in ipairs(LoadGroupsFromFile()) do
        local editing = session ~= nil and session.name == g.name
        groups[#groups+1] = {
            name = g.name, source = 'group',
            loaded = loadedGroups[g.name] ~= nil,
            autoload = g.autoload == true,
            requireMembership = g.requireMembership == true,
            blip = g.blip ~= false,
            mine = playerLicense ~= nil and g.creatorLicense == playerLicense or false,
            canEdit = HasGroupPermission(source, g, 'edit'),
            canDelete = HasGroupPermission(source, g, 'delete'),
            props = FlattenGroupProps(editing and session.props or g.props),
            despawned = FlattenDespawned(editing and session.despawnedEntities or g.despawnedEntities),
        }
    end

    -- Config + external (read-only) from the live location tables. Uses
    -- GetAllLocationRecords (config.locations + dynamic gymLocations) rather
    -- than the deprecated GetAllLocations, which only covers config.locations
    -- and would leave `scripts` empty for export/group-created locations.
    local config = {}
    local scripts = {}
    for name, loc in pairs(exports[cache.resource]:GetAllLocationRecords()) do
        local flags = registry and registry.getLocationFlags(name) or {}
        local src = flags.source or (loc._createdBy) or 'config'
        if src ~= 'group' then
            local ov = overrides and overrides.get(name) or nil
            -- Precedence: stored UI override > live value. Config locations only
            -- overlay their override at startup, so surface it here too — the
            -- panel then shows the persisted toggle immediately after flipping it.
            local reqMem = loc.requireMembership == true
            local blip = loc.blip ~= false
            if ov then
                if ov.requireMembership ~= nil then reqMem = ov.requireMembership end
                if ov.blip ~= nil then blip = ov.blip end
            end
            local entry = {
                name = name, source = src, readonly = true,
                loaded = true,
                requireMembership = reqMem,
                blip = blip,
                legacy = (loc.requireMembership == nil and (not ov or ov.blip == nil)) or false,
                props = SummarizeProps(loc.props),
            }
            if src == 'config' then
                config[#config+1] = entry
            else
                scripts[src] = scripts[src] or {}
                scripts[src][#scripts[src]+1] = entry
            end
        end
    end

    return { groups = groups, config = config, scripts = scripts }
end)

--[[
    ═══════════════════════════════════════════════════════════════════════════
    GROUP CRUD CALLBACKS
    ═══════════════════════════════════════════════════════════════════════════
]]--

lib.callback.register('gym_group:createGroup', function(source, groupName)
    if not HasGroupPermission(source, nil, 'create') then
        return false, "Permission denied"
    end

    if not groupName or groupName == "" then
        return false, "Invalid group name"
    end

    -- Check if group already exists
    local savedGroups = LoadGroupsFromFile()
    for _, group in ipairs(savedGroups) do
        if group.name == groupName then
            return false, "Group already exists"
        end
    end

    -- Cancel any existing session
    if activeSessions[source] then
        activeSessions[source] = nil
    end

    -- Create new session. Auto-persist model: the session immediately targets a
    -- persisted group (originalName/isSaved set), so subsequent edits and the
    -- create-form flag setters resolve against the file, not an unsaved stash.
    local createdAt = os.time()
    activeSessions[source] = {
        name = groupName,
        originalName = groupName,
        props = {},
        despawnedEntities = {},
        createdAt = createdAt,
        isSaved = true,
    }

    -- Write the (empty) group to file NOW so it appears in getLocations right
    -- away. Create-time flags default here; the create overlay's
    -- requireMembership/blip are applied by the flag setters the client fires
    -- immediately after this callback (they now take the file-write path since
    -- originalName is set). Do NOT load a location yet — LoadGroupLocation
    -- rejects 0 props; the location spawns lazily on the first prop.
    table.insert(savedGroups, {
        name = groupName,
        props = {},
        despawnedEntities = {},
        createdAt = createdAt,
        createdBy = GetPlayerName(source),
        creatorLicense = GetPlayerLicense(source),
        autoload = true,
        requireMembership = false,
        blip = true,
    })
    SaveGroupsToFile(savedGroups)

    lib.print.info(string.format("[GROUP MANAGER] Player %d created group session '%s'", source, groupName))
    return true, string.format('Group "%s" created', groupName)
end)

lib.callback.register('gym_group:cancelGroup', function(source)
    if activeSessions[source] then
        local groupName = activeSessions[source].name
        activeSessions[source] = nil
        return true, string.format('Cancelled "%s"', groupName)
    end
    return false, "No active group"
end)

lib.callback.register('gym_group:loadGroup', function(source, groupName)
    if not HasGroupPermission(source, nil, 'load') then
        return false, "Permission denied"
    end

    if loadedGroups[groupName] then
        return false, "Already loaded"
    end

    local savedGroups = LoadGroupsFromFile()
    local targetGroup = nil

    for _, group in ipairs(savedGroups) do
        if group.name == groupName then
            targetGroup = group
            break
        end
    end

    if not targetGroup then
        return false, "Group not found"
    end

    if LoadGroupLocation(groupName, targetGroup) then
        return true, string.format('Loaded "%s" (%d props)', groupName, #targetGroup.props)
    else
        return false, "Failed to load group"
    end
end)

lib.callback.register('gym_group:unloadGroup', function(source, groupName)
    if not HasGroupPermission(source, nil, 'unload') then
        return false, "Permission denied"
    end

    if not loadedGroups[groupName] then
        return false, "Not loaded"
    end

    -- Block if someone is editing this group
    for otherSource, otherSession in pairs(activeSessions) do
        if otherSession.originalName == groupName then
            local otherName = GetPlayerName(otherSource) or tostring(otherSource)
            return false, string.format('Cannot unload - being edited by %s', otherName)
        end
    end

    if UnloadGroupLocation(groupName) then
        return true, string.format('Unloaded "%s"', groupName)
    else
        return false, "Failed to unload"
    end
end)

lib.callback.register('gym_group:editGroup', function(source, groupName)
    local savedGroups = LoadGroupsFromFile()
    local targetGroup = nil

    for _, group in ipairs(savedGroups) do
        if group.name == groupName then
            targetGroup = group
            break
        end
    end

    if not targetGroup then
        return false, "Group not found"
    end

    if not HasGroupPermission(source, targetGroup, 'edit') then
        return false, "Permission denied"
    end

    if not loadedGroups[groupName] then
        -- EMPTY groups can never be loaded (LoadGroupLocation rejects 0 props;
        -- their location spawns lazily on the first addProp) — requiring
        -- loaded here would brick every group whose session ended while still
        -- empty. Only groups that HAVE props must be loaded before editing.
        if targetGroup.props and #targetGroup.props > 0 then
            return false, "Group must be loaded to edit"
        end
    end

    -- Check if another player is already editing this group
    for otherSource, otherSession in pairs(activeSessions) do
        if otherSource ~= source and otherSession.originalName == groupName then
            local otherName = GetPlayerName(otherSource) or tostring(otherSource)
            return false, string.format('Already being edited by %s', otherName)
        end
    end

    -- Cancel any existing session for this player
    if activeSessions[source] then
        activeSessions[source] = nil
    end

    -- Create active session from saved group data
    activeSessions[source] = {
        name = groupName,
        originalName = groupName,
        props = json.decode(json.encode(targetGroup.props)),
        despawnedEntities = json.decode(json.encode(targetGroup.despawnedEntities or {})),
        createdAt = targetGroup.createdAt,
        isSaved = true,
    }

    lib.print.info(string.format("[GROUP MANAGER] Player %d editing group '%s'", source, groupName))
    return true, string.format('Editing "%s"', groupName)
end)

lib.callback.register('gym_group:deleteGroup', function(source, groupName)
    local savedGroups = LoadGroupsFromFile()
    local targetGroup = nil

    for _, group in ipairs(savedGroups) do
        if group.name == groupName then
            targetGroup = group
            break
        end
    end

    if not targetGroup then
        return false, "Group not found"
    end

    if not HasGroupPermission(source, targetGroup, 'delete') then
        return false, "Permission denied"
    end

    -- Block if someone is editing this group
    for otherSource, otherSession in pairs(activeSessions) do
        if otherSource ~= source and otherSession.originalName == groupName then
            local otherName = GetPlayerName(otherSource) or tostring(otherSource)
            return false, string.format('Cannot delete - being edited by %s', otherName)
        end
    end

    -- Unload if loaded
    if loadedGroups[groupName] then
        UnloadGroupLocation(groupName)
    end

    -- Remove from saved groups
    local newGroups = {}
    for _, group in ipairs(savedGroups) do
        if group.name ~= groupName then
            table.insert(newGroups, group)
        end
    end

    if SaveGroupsToFile(newGroups) then
        lib.print.info(string.format("[GROUP MANAGER] Group '%s' deleted by player %d", groupName, source))
        return true, string.format('Deleted "%s"', groupName)
    else
        return false, "Failed to save"
    end
end)

lib.callback.register('gym_group:toggleAutoload', function(source, groupName)
    if not HasGroupPermission(source, nil, 'autoload') then
        return false, "Permission denied"
    end

    local savedGroups = LoadGroupsFromFile()
    local found = false
    local newState = false

    for i, group in ipairs(savedGroups) do
        if group.name == groupName then
            savedGroups[i].autoload = not savedGroups[i].autoload
            newState = savedGroups[i].autoload
            found = true
            break
        end
    end

    if not found then
        return false, "Group not found"
    end

    if SaveGroupsToFile(savedGroups) then
        return true, newState
    else
        return false, "Failed to save"
    end
end)

lib.callback.register('gym_group:toggleMembership', function(source, groupName)
    if not HasGroupPermission(source, nil, 'edit') then
        return false, "Permission denied"
    end

    local savedGroups = LoadGroupsFromFile()
    local found = false
    local newState = false

    for i, group in ipairs(savedGroups) do
        if group.name == groupName then
            savedGroups[i].requireMembership = not (savedGroups[i].requireMembership or false)
            newState = savedGroups[i].requireMembership
            found = true
            break
        end
    end

    if not found then
        return false, "Group not found"
    end

    if SaveGroupsToFile(savedGroups) then
        -- Keep the live dynamic-location record in step so the membership
        -- gate never reads a stale flag while the group is loaded.
        if loadedGroups[groupName] then
            exports[cache.resource]:SetLocationMembership('group_' .. groupName, newState)
        end
        return true, newState
    else
        return false, "Failed to save"
    end
end)

--[[
    ═══════════════════════════════════════════════════════════════════════════
    GROUP FLAG SETTERS (blip toggle, explicit create-time flags) + OVERRIDES
    ═══════════════════════════════════════════════════════════════════════════
]]--

--- Boolean group-flag defaults: blip is opt-out (default on), everything else
--- is opt-in (default off). Mirrors the `blip ~= false` defaulting used
--- elsewhere so a missing flag reads as its intended default.
---@param group table
---@param key string
---@return boolean
local function ReadGroupFlag(group, key)
    if key == 'blip' then return group[key] ~= false end
    return group[key] == true
end

--- Toggle a boolean group flag (mirrors `gym_group:toggleMembership`): flips the
--- value, saves, and — when the group is loaded — live-pushes the change to its
--- dynamic location so the gate/blip never read a stale flag. Groups are
--- auto-persisted at create time (createGroup writes the file immediately), so
--- this always resolves against the file.
---@param source number
---@param groupName string
---@param key 'requireMembership'|'blip'
---@return boolean success, boolean|string newStateOrError
local function SetGroupFlag(source, groupName, key)
    if not HasGroupPermission(source, nil, 'edit') then
        return false, "Permission denied"
    end

    local savedGroups = LoadGroupsFromFile()
    local found = false
    local newState = false

    for i, group in ipairs(savedGroups) do
        if group.name == groupName then
            newState = not ReadGroupFlag(savedGroups[i], key)
            savedGroups[i][key] = newState
            found = true
            break
        end
    end

    if not found then
        return false, "Group not found"
    end

    if SaveGroupsToFile(savedGroups) then
        if loadedGroups[groupName] then
            if key == 'requireMembership' then
                exports[cache.resource]:SetLocationMembership('group_' .. groupName, newState)
            elseif key == 'blip' then
                exports[cache.resource]:SetLocationBlip('group_' .. groupName, newState)
            end
        end
        return true, newState
    else
        return false, "Failed to save"
    end
end

--- Set a boolean group flag to an EXPLICIT value (create-time flags). Same
--- persistence/live-push rules as `SetGroupFlag` — resolves against the file,
--- since groups are auto-persisted at create time.
---@param source number
---@param groupName string
---@param key 'requireMembership'|'blip'
---@param value boolean
---@return boolean success, boolean|string valueOrError
local function SetGroupFlagValue(source, groupName, key, value)
    if not HasGroupPermission(source, nil, 'edit') then
        return false, "Permission denied"
    end

    value = value == true

    local savedGroups = LoadGroupsFromFile()
    local found = false

    for i, group in ipairs(savedGroups) do
        if group.name == groupName then
            savedGroups[i][key] = value
            found = true
            break
        end
    end

    if not found then
        return false, "Group not found"
    end

    if SaveGroupsToFile(savedGroups) then
        if loadedGroups[groupName] then
            if key == 'requireMembership' then
                exports[cache.resource]:SetLocationMembership('group_' .. groupName, value)
            elseif key == 'blip' then
                exports[cache.resource]:SetLocationBlip('group_' .. groupName, value)
            end
        end
        return true, value
    else
        return false, "Failed to save"
    end
end

lib.callback.register('gym_group:toggleBlip', function(source, groupName)
    return SetGroupFlag(source, groupName, 'blip') -- toggles, mirrors toggleAutoload/Membership
end)

lib.callback.register('gym_group:toggleMembershipTo', function(source, groupName, value)
    return SetGroupFlagValue(source, groupName, 'requireMembership', value == true)
end)

lib.callback.register('gym_group:toggleBlipTo', function(source, groupName, value)
    return SetGroupFlagValue(source, groupName, 'blip', value == true)
end)

--- Persist + live-push a flag override for a location we do NOT own (config or
--- external script). The override ALWAYS persists (applies next restart for
--- config locations, which have no live record). The live push only runs when a
--- dynamic `gymLocations` record exists — indexing a missing one would be a
--- no-op at best, so we gate on GetDynamicLocation and never let this error.
lib.callback.register('gym_builder:setOverride', function(source, locationName, flag, value)
    if not HasGroupPermission(source, nil, 'edit') then return false end
    if flag ~= 'requireMembership' and flag ~= 'blip' then return false end

    local overrides = PGym.modules['groups.server_overrides']
    overrides.set(locationName, flag, value == true) -- always persist

    if exports[cache.resource]:GetDynamicLocation(locationName) then
        -- Dynamic/script location: push to its live gymLocations record.
        if flag == 'requireMembership' then
            exports[cache.resource]:SetLocationMembership(locationName, value == true)
        else
            exports[cache.resource]:SetLocationBlip(locationName, value == true)
        end
    elseif cconfig.locations and cconfig.locations[locationName] then
        -- Config location: no gymLocations record. Keep the server's own config
        -- copy in step, then push the flag to the replicated map registry — the
        -- membership gate reads the resolved requirement from there and every
        -- client re-diffs the blip from GlobalState. The persisted override still
        -- re-applies at boot, so this stays in sync across restarts.
        cconfig.locations[locationName][flag] = value == true
        mapreg.setFlag(locationName, flag, value == true)
    end

    return true
end)

--[[
    ═══════════════════════════════════════════════════════════════════════════
    AUTO-PERSIST HELPERS
    ═══════════════════════════════════════════════════════════════════════════
]]--

--- Flush the active session's props/despawn list into its saved group in
--- saved_groups.json (one Load→update→Save; prop edits are human-paced so a
--- per-mutation full-file write is fine — no debounce/polling). Flags are owned
--- by the flag setters (which write the file directly), so we never overwrite
--- them here. The group is written at createGroup time, so the append branch is
--- a safety net that should not normally run.
---@param src number Player server ID
---@return boolean success
local function PersistActiveGroup(src)
    local session = activeSessions[src]
    if not session then return false end

    local targetName = session.originalName or session.name
    local savedGroups = LoadGroupsFromFile()

    for i, group in ipairs(savedGroups) do
        if group.name == targetName then
            savedGroups[i].props = session.props
            savedGroups[i].despawnedEntities = session.despawnedEntities or {}
            return SaveGroupsToFile(savedGroups)
        end
    end

    -- Safety net: group missing from file (should not happen post-createGroup).
    table.insert(savedGroups, {
        name = session.name,
        props = session.props,
        despawnedEntities = session.despawnedEntities or {},
        createdAt = session.createdAt,
        createdBy = GetPlayerName(src),
        creatorLicense = GetPlayerLicense(src),
        autoload = true,
        requireMembership = session.requireMembership == true,
        blip = session.blip ~= false,
    })
    return SaveGroupsToFile(savedGroups)
end

--- Build the coord argument for AddEquipmentToLocation as a SINGLE-ELEMENT ARRAY.
--- AddEquipmentToLocation only accepts a plain table-with-.x or an array — a bare
--- CfxLua vector4 has type 'vector4' (not 'table') and is rejected as "Invalid
--- coords". Wrapping in an array routes through its array branch, which handles
--- both a vec4 item and a bench { coords, bar } item. `bar` presence (not
--- equipment type) decides, matching LoadGroupLocation's `if prop.bar` branch.
---@param coords table { x, y, z, w }
---@param bar table? { x, y, z, w }
---@return table array of one coord item
local function BuildCoordArg(coords, bar)
    local v = vector4(coords.x, coords.y, coords.z, coords.w)
    if bar then
        return { { coords = v, bar = vector4(bar.x, bar.y, bar.z, bar.w) } }
    end
    return { v }
end

--[[
    ═══════════════════════════════════════════════════════════════════════════
    ADD/REMOVE PROPS FROM ACTIVE GROUP
    ═══════════════════════════════════════════════════════════════════════════
]]--

RegisterNetEvent('gym_group:addProp')
AddEventHandler('gym_group:addProp', function(propData)
    local src = source

    if not activeSessions[src] then return end

    -- Guard: the prop must target the group whose session is active, so a stale
    -- session can never absorb props meant for the panel's selected group.
    if propData.groupName and activeSessions[src].name ~= propData.groupName then
        lib.print.warn(string.format("[GROUP MANAGER] Player %d addProp targeted '%s' but active session is '%s' — ignoring", src, tostring(propData.groupName), tostring(activeSessions[src].name)))
        return
    end

    -- Validate equipment type exists in config
    if not propData.equipmentType or not cconfig.props[propData.equipmentType] then
        lib.print.warn(string.format("[GROUP MANAGER] Player %d sent invalid equipment type: %s", src, tostring(propData.equipmentType)))
        return
    end

    -- Validate coords
    if not propData.coords or not propData.coords.x or not propData.coords.y or not propData.coords.z or not propData.coords.w then
        lib.print.warn(string.format("[GROUP MANAGER] Player %d sent invalid coords for prop", src))
        return
    end

    table.insert(activeSessions[src].props, {
        equipmentType = propData.equipmentType,
        coords = propData.coords,
        bar = propData.bar or nil,
    })

    -- Auto-persist to file, then reflect the change live. The client's placement
    -- engine already deleted its own ghost, so the managed prop comes solely from
    -- the incremental export path below (no double-spawn).
    PersistActiveGroup(src)

    local name = activeSessions[src].name
    if loadedGroups[name] then
        -- Location already loaded: append incrementally (no gym respawn).
        exports[cache.resource]:AddEquipmentToLocation('group_' .. name, propData.equipmentType, BuildCoordArg(propData.coords, propData.bar))
    else
        -- First prop: spawn the location lazily (LoadGroupLocation needs >=1 prop)
        -- so subsequent adds can go through the incremental export.
        local groupData
        for _, g in ipairs(LoadGroupsFromFile()) do
            if g.name == name then groupData = g break end
        end
        if groupData then LoadGroupLocation(name, groupData) end
    end

    TriggerClientEvent('gym_group:propAdded', src, propData, #activeSessions[src].props)
end)

RegisterNetEvent('gym_group:removeProp')
AddEventHandler('gym_group:removeProp', function(propIndex, groupName)
    local src = source

    if not activeSessions[src] then return end

    -- Guard: only mutate props of the group whose session is active.
    if groupName and activeSessions[src].name ~= groupName then
        lib.print.warn(string.format("[GROUP MANAGER] Player %d removeProp targeted '%s' but active session is '%s' — ignoring", src, tostring(groupName), tostring(activeSessions[src].name)))
        return
    end

    if activeSessions[src].props[propIndex] then
        local removed = table.remove(activeSessions[src].props, propIndex)

        -- Auto-persist, then remove the managed prop live. The location renderer
        -- (driven by gym:refreshLocation from the export) is the sole owner of the
        -- world entity, so this is a single remove — no double-handling.
        PersistActiveGroup(src)

        local name = activeSessions[src].name
        if loadedGroups[name] and removed.coords then
            exports[cache.resource]:RemoveEquipmentFromLocation('group_' .. name, removed.equipmentType, vector4(removed.coords.x, removed.coords.y, removed.coords.z, removed.coords.w), 0.25)
        end

        TriggerClientEvent('gym_group:propRemoved', src, removed, #activeSessions[src].props)
    end
end)

RegisterNetEvent('gym_group:updateProp')
AddEventHandler('gym_group:updateProp', function(propIndex, newPropData)
    local src = source

    if not activeSessions[src] then return end

    -- Guard: only mutate props of the group whose session is active.
    if newPropData.groupName and activeSessions[src].name ~= newPropData.groupName then
        lib.print.warn(string.format("[GROUP MANAGER] Player %d updateProp targeted '%s' but active session is '%s' — ignoring", src, tostring(newPropData.groupName), tostring(activeSessions[src].name)))
        return
    end

    local oldProp = activeSessions[src].props[propIndex]
    if oldProp then
        activeSessions[src].props[propIndex] = {
            equipmentType = newPropData.equipmentType,
            coords = newPropData.coords,
            bar = newPropData.bar or nil,
        }

        -- Auto-persist, then reflect the move live incrementally: drop the old
        -- coord and add the new one via the two exports (no gym respawn). The old
        -- coord was captured before the overwrite above.
        PersistActiveGroup(src)

        local name = activeSessions[src].name
        if loadedGroups[name] then
            if oldProp.coords then
                exports[cache.resource]:RemoveEquipmentFromLocation('group_' .. name, oldProp.equipmentType, vector4(oldProp.coords.x, oldProp.coords.y, oldProp.coords.z, oldProp.coords.w), 0.25)
            end
            exports[cache.resource]:AddEquipmentToLocation('group_' .. name, newPropData.equipmentType, BuildCoordArg(newPropData.coords, newPropData.bar))
        end

        lib.print.debug(string.format("[GROUP MANAGER] Updated prop #%d (%s) position in group '%s'",
            propIndex, newPropData.equipmentType, activeSessions[src].name))

        TriggerClientEvent('gym_group:propUpdated', src, propIndex, newPropData)
    end
end)

RegisterNetEvent('gym_group:addDespawnEntity')
AddEventHandler('gym_group:addDespawnEntity', function(entityData)
    local src = source

    if not activeSessions[src] then return end

    -- Validate entity data
    if not entityData.model or not entityData.coords then
        lib.print.warn(string.format("[GROUP MANAGER] Player %d sent invalid despawn entity data", src))
        return
    end

    if not entityData.coords.x or not entityData.coords.y or not entityData.coords.z then
        lib.print.warn(string.format("[GROUP MANAGER] Player %d sent invalid despawn entity coords", src))
        return
    end

    if not activeSessions[src].despawnedEntities then
        activeSessions[src].despawnedEntities = {}
    end

    table.insert(activeSessions[src].despawnedEntities, {
        model = entityData.model,
        coords = {
            x = entityData.coords.x,
            y = entityData.coords.y,
            z = entityData.coords.z
        },
        heading = entityData.heading
    })

    -- Auto-persist, same as addProp: without this the mark lives only in the
    -- session and is lost on disconnect (the old menu relied on its Save button).
    PersistActiveGroup(src)

    -- Apply it NOW when the group is already loaded. LoadGroupLocation used to be
    -- the only sender of this event, so a fresh mark just sat there (prop still
    -- standing, outlined red) until the group was reloaded.
    BroadcastDespawnState(activeSessions[src].name, activeSessions[src].despawnedEntities)

    lib.print.debug(string.format("[GROUP MANAGER] Added despawn entity (model: %s) to group '%s' (%d total)",
        entityData.model, activeSessions[src].name, #activeSessions[src].despawnedEntities))

    TriggerClientEvent('gym_group:despawnEntityAdded', src, entityData, #activeSessions[src].despawnedEntities)
end)

RegisterNetEvent('gym_group:removeDespawnEntity')
AddEventHandler('gym_group:removeDespawnEntity', function(entityIndex)
    local src = source

    if not activeSessions[src] then return end

    if activeSessions[src].despawnedEntities and activeSessions[src].despawnedEntities[entityIndex] then
        local removedEntity = table.remove(activeSessions[src].despawnedEntities, entityIndex)
        PersistActiveGroup(src)
        -- Push the shortened list so the monitor stops re-deleting the unmarked
        -- prop (it returns on its own when the area next streams in).
        BroadcastDespawnState(activeSessions[src].name, activeSessions[src].despawnedEntities)
        TriggerClientEvent('gym_group:despawnEntityRemoved', src, removedEntity, #activeSessions[src].despawnedEntities)
    end
end)

--[[
    ═══════════════════════════════════════════════════════════════════════════
    ACTIVE SESSION QUERY (for client-side checks)
    ═══════════════════════════════════════════════════════════════════════════
]]--

lib.callback.register('gym_group:getActiveSession', function(source)
    return activeSessions[source] or nil
end)

--- Late-joiner sync: returns despawn data for all currently loaded groups
lib.callback.register('gym_group:getDespawnData', function(source)
    local result = {}
    for groupName, groupInfo in pairs(loadedGroups) do
        if groupInfo.despawnedEntities and #groupInfo.despawnedEntities > 0 then
            result[groupInfo.locationName] = groupInfo.despawnedEntities
        end
    end
    return result
end)

--[[
    ═══════════════════════════════════════════════════════════════════════════
    CLEANUP
    ═══════════════════════════════════════════════════════════════════════════
]]--

AddEventHandler('playerDropped', function()
    local src = source
    if activeSessions[src] then
        lib.print.debug(string.format("[GROUP MANAGER] Cleaning up session for disconnected player %d", src))
        activeSessions[src] = nil
    end
end)

--[[
    ═══════════════════════════════════════════════════════════════════════════
    AUTO-LOAD ON SERVER START
    ═══════════════════════════════════════════════════════════════════════════
]]--

CreateThread(function()
    Wait(3000) -- Wait for server to fully initialize and exports to be ready

    local savedGroups = LoadGroupsFromFile()

    if #savedGroups == 0 then
        lib.print.debug("[GROUP MANAGER] No saved groups to auto-load")
        return
    end

    local autoloadCount = 0
    local autoloadAttempted = 0
    local totalCount = #savedGroups

    for _, group in ipairs(savedGroups) do
        if group.autoload then
            autoloadAttempted = autoloadAttempted + 1
            lib.print.info(string.format("[GROUP MANAGER] Auto-loading group '%s' (%d props)", group.name, #group.props))
            if LoadGroupLocation(group.name, group) then
                autoloadCount = autoloadCount + 1
            end
        end
    end

    lib.print.info(string.format("[GROUP MANAGER] Auto-loaded %d/%d groups (total saved: %d)", autoloadCount, autoloadAttempted, totalCount))
end)

lib.print.info("[GROUP MANAGER] Group management system loaded")
