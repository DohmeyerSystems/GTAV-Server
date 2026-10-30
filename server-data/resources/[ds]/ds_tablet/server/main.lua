---@return integer police, integer ems
local function countOnDuty()
    local police, ems = 0, 0
    for _, id in ipairs(GetPlayers()) do
        local player = exports.qbx_core:GetPlayer(tonumber(id))
        local job = player and player.PlayerData.job
        if job and job.onduty then
            if job.type == Config.PoliceJobType then police = police + 1
            elseif job.type == Config.EmsJobType then ems = ems + 1 end
        end
    end
    return police, ems
end

lib.callback.register('ds_tablet:server:getData', function(src)
    local player = exports.qbx_core:GetPlayer(src)
    if not player then return nil end
    local pd = player.PlayerData
    local c = pd.charinfo
    local police, ems = countOnDuty()

    local bills = {}
    if GetResourceState('ds_billing') == 'started' then
        for _, b in ipairs(exports.ds_billing:GetOpenBills(pd.citizenid) or {}) do
            bills[#bills + 1] = { id = b.id, typ = b.typ, job = b.job_label, aussteller = b.aussteller_name, betrag = b.betrag, grund = b.grund }
        end
    end

    local reports = GetPlayerReports(pd.citizenid)

    return {
        server = {
            name = GetConvar('ds:servername', 'Aurelia-Life'),
            website = GetConvar('ds:website', ''),
            discord = GetConvar('ds:discord', ''),
            rules = Config.RulesLink,
            online = #GetPlayers(),
            maxPlayers = GetConvarInt('sv_maxclients', 48),
            police = police,
            ems = ems,
            serverId = src,
        },
        character = {
            name = ('%s %s'):format(c.firstname, c.lastname),
            birthdate = c.birthdate,
            nationality = c.nationality,
            gender = c.gender == 1 and 'Weiblich' or 'Männlich',
            citizenid = pd.citizenid,
            phone = c.phone,
            account = c.account,
            job = { label = pd.job.label, grade = pd.job.grade and pd.job.grade.name, onduty = pd.job.onduty },
            gang = pd.gang and pd.gang.name ~= 'none' and { label = pd.gang.label, grade = pd.gang.grade and pd.gang.grade.name } or nil,
            cash = pd.money.cash or 0,
            bank = pd.money.bank or 0,
            licences = pd.metadata.licences or {},
        },
        bills = bills,
        reports = reports,
        admin = IsPlayerAceAllowed(src, Config.AdminAce),
        reportCategories = Config.Report.categories,
        keybinds = Config.Keybinds,
    }
end)
