-- ============================================================================
-- Null adapter — fallback when no supported police script is detected.
-- Every method is a no-op. UI shows "no police system detected" empty states.
-- ============================================================================

if not IsDuplicityVersion() then return end  -- server-side only

RegisterPoliceAdapter({
    id       = 'null',
    label    = 'No police system detected',
    priority = 999,

    detect = function() return true end,  -- always matches as last resort

    capabilities = DefaultCapabilities(),

    -- Reads — all return empty
    getOfficerInfo       = function() return nil end,
    getOnDutyOfficers    = function() return {} end,
    getRoster            = function() return {} end,
    getCitizenByCid      = function() return nil end,
    searchCitizens       = function() return {} end,
    lookupPlate          = function() return nil end,
    getFlaggedPlates     = function() return {} end,
    getImpoundedVehicles = function() return {} end,
    getJailed            = function() return {} end,
    getVehicleStats      = function() return { registered = 0, policeFleet = 0 } end,
    getFleetData         = function() return { ok = false, reason = 'No police adapter loaded' } end,

    -- Writes — all return false with explanation
    issueFine         = function() return false, 'No police adapter loaded' end,
    flagPlate         = function() return false, 'No police adapter loaded' end,
    unflagPlate       = function() return false, 'No police adapter loaded' end,
    grantLicense      = function() return false, 'No police adapter loaded' end,
    revokeLicense     = function() return false, 'No police adapter loaded' end,
    broadcastAlert    = function() return false, 'No police adapter loaded' end,
    requestAnkletLoc  = function() return false, 'No police adapter loaded' end,
    unjailPlayer      = function() return false, 'No police adapter loaded' end,
})
