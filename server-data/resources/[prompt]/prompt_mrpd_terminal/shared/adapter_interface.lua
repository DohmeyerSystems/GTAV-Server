-- ============================================================================
-- IPoliceAdapter — the contract every police-script adapter must implement.
-- ============================================================================
-- An adapter wraps an external police job (qb-policejob, esx_policejob,
-- qbx_police, or paid scripts) and exposes a uniform set of methods so the
-- terminal UI can talk to any backend without knowing which one is running.
--
-- Adapters live in adapters/<name>.lua and call RegisterPoliceAdapter().
-- ============================================================================

PoliceAdapters = PoliceAdapters or {}

---@class AdapterCapabilities
---@field criminalRecords boolean  -- script stores a hasRecord flag
---@field mugshots        boolean  -- script stores citizen mugshots
---@field fingerprints    boolean  -- script generates/stores fingerprint IDs
---@field cameras         boolean  -- security camera surveillance
---@field anklet          boolean  -- anklet/tracker system
---@field flagPlates      boolean  -- flag-plate / BOLO system
---@field impound         boolean  -- vehicle impound lot (backs the Impound page)
---@field fines           boolean  -- can issue fines
---@field licenses        boolean  -- grant/revoke driver/weapon licenses
---@field dispatch        boolean  -- broadcast 911 / police alerts
---@field anpr            boolean  -- ANPR / speed-cam hit log (backs the ANPR page)
---@field jail            boolean  -- jail roster + jail/unjail (backs the Jail page)

---@class IPoliceAdapter
---@field id           string                  -- e.g. 'qb_policejob'
---@field label        string                  -- e.g. 'QBCore — qb-policejob'
---@field priority     number                  -- lower = picked first when multiple match
---@field detect       fun(): boolean          -- returns true if this adapter applies
---@field capabilities AdapterCapabilities
---
---@field getOfficerInfo       fun(src:number): table?               -- { cid, firstName, lastName, callsign, grade, gradeLabel, jobName }
---@field getOnDutyOfficers    fun(): table[]                        -- list of { source, cid, callsign, grade, gradeLabel }
---@field getRoster            fun(): table[]                        -- full police roster (online + offline)
---@field getCitizenByCid      fun(cid:string): table?               -- full citizen profile
---@field searchCitizens       fun(query:string): table[]            -- name / CID / phone search
---@field lookupPlate          fun(plate:string): table?             -- { plate, model, hash, owner, state, body, engine, fuel, depotprice, garage, isFlagged, flagReason }
---@field getFlaggedPlates     fun(): table[]                        -- list of currently-flagged plates
---@field getImpoundedVehicles fun(): table[]                        -- list of state=2 vehicles
---@field getJailed            fun(): table[]                        -- list of { cid, firstName, lastName, minutesLeft }
---@field getVehicleStats      fun(): table                          -- { registered:number, policeFleet:number }
---@field getFleetData         fun(src:number): table                -- { ok, fleet:[{model,label,gradeReq}], spawns:[{index,x,y,z,heading}], officerGrade }
---
---@field issueFine         fun(officerSrc:number, targetCid:string, amount:number, reason:string): boolean, string?
---@field flagPlate         fun(officerSrc:number, plate:string, reason:string): boolean, string?
---@field unflagPlate       fun(officerSrc:number, plate:string): boolean, string?
---@field grantLicense      fun(officerSrc:number, targetCid:string, licenseId:string): boolean, string?
---@field revokeLicense     fun(officerSrc:number, targetCid:string, licenseId:string): boolean, string?
---@field broadcastAlert    fun(officerSrc:number, message:string): boolean, string?
---@field requestAnkletLoc  fun(officerSrc:number, targetCid:string): boolean, string?
---@field unjailPlayer      fun(officerSrc:number, targetCid:string): boolean, string?

-- ----------------------------------------------------------------------------
-- Default capabilities — every adapter starts with everything false
-- ----------------------------------------------------------------------------

function DefaultCapabilities()
    return {
        criminalRecords = false,
        mugshots        = false,
        fingerprints    = false,
        cameras         = false,
        anklet          = false,
        flagPlates      = false,
        impound         = false,
        fines           = false,
        licenses        = false,
        dispatch        = false,
        anpr            = false,
        jail            = false,
    }
end

-- ----------------------------------------------------------------------------
-- Registration entry point — each adapters/*.lua calls this.
-- ----------------------------------------------------------------------------

---@param adapter IPoliceAdapter
function RegisterPoliceAdapter(adapter)
    assert(adapter.id, 'adapter must have an id')
    assert(adapter.detect, 'adapter must have a detect() fn')
    PoliceAdapters[adapter.id] = adapter
end
