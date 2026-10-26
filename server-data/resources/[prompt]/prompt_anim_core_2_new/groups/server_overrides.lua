-- Persistent per-location flag overrides (requireMembership / blip) for
-- locations we do NOT own (config + external scripts). Precedence:
-- UI override > value the export/config passed > engine default.
local OVERRIDES_FILE = "groups/location_overrides.json"

local Overrides = { data = {} }

local function load()
    local file = LoadResourceFile(GetCurrentResourceName(), OVERRIDES_FILE)
    if not file then return {} end
    local ok, decoded = pcall(json.decode, file)
    if not ok then
        lib.print.error("[OVERRIDES] Failed to parse location_overrides.json")
        return {}
    end
    return decoded or {}
end

local function save()
    SaveResourceFile(GetCurrentResourceName(), OVERRIDES_FILE, json.encode(Overrides.data, { indent = true }), -1)
end

Overrides.data = load()

---@param locationName string
---@return table? { requireMembership?, blip? }
function Overrides.get(locationName)
    return Overrides.data[locationName]
end

---@param locationName string
---@param key 'requireMembership'|'blip'
---@param value boolean
function Overrides.set(locationName, key, value)
    local rec = Overrides.data[locationName]
    if not rec then rec = {}; Overrides.data[locationName] = rec end
    rec[key] = value
    save()
end

--- Stamp any stored override onto a live location record (UI override wins).
---@param locationName string
---@param record table { requireMembership?, blip? }
function Overrides.apply(locationName, record)
    local ov = Overrides.data[locationName]
    if not ov then return end
    if ov.requireMembership ~= nil then record.requireMembership = ov.requireMembership end
    if ov.blip ~= nil then record.blip = ov.blip end
end

PGym.modules['groups.server_overrides'] = Overrides
lib.print.info("[OVERRIDES] Location override store loaded")
