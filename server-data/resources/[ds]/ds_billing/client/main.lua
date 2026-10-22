local function notify(msg, kind)
    lib.notify({ title = 'Rechnungen', description = msg, type = kind or 'inform', duration = 8000 })
end

local function formatMoney(amount)
    return ('$%s'):format(lib.math.groupdigits(amount, '.'))
end

---@return table? jobConfig
local function getBillingJob()
    local job = exports.qbx_core:GetPlayerData()?.job
    local jobConfig = job and Config.Jobs[job.name]
    if not jobConfig or not job.onduty then return nil end
    return jobConfig
end

---------------------------------------------------------------------------
-- Ausstellen
---------------------------------------------------------------------------

---@param targetId number
---@param jobConfig table
---@param preset? { label: string, amount: integer }
local function openBillDialog(targetId, jobConfig, preset)
    local label = Config.Labels[jobConfig.typ]
    local input = lib.inputDialog(('%s ausstellen'):format(label), {
        { type = 'number', label = 'Betrag ($)', required = true, icon = 'dollar-sign', min = 1, max = jobConfig.maxAmount, default = preset and preset.amount },
        { type = 'input', label = 'Grund', required = true, icon = 'pen', min = 3, max = 200, default = preset and preset.label },
    }, { allowCancel = true })
    if not input then return end

    local ok, err = lib.callback.await('ds_billing:server:create', false, targetId, { amount = input[1], reason = input[2] })
    notify(ok and ('%s über %s ausgestellt.'):format(label, formatMoney(input[1])) or err, ok and 'success' or 'error')
end

---@param targetId number
local function startBilling(targetId)
    local jobConfig = getBillingJob()
    if not jobConfig then return end

    local katalog = jobConfig.katalog and Config.Kataloge[jobConfig.katalog]
    if not katalog then return openBillDialog(targetId, jobConfig) end

    local options = {
        { title = 'Freier Betrag', icon = 'pen-to-square', onSelect = function() openBillDialog(targetId, jobConfig) end },
    }
    for _, entry in ipairs(katalog) do
        options[#options + 1] = {
            title = entry.label,
            description = formatMoney(entry.amount),
            icon = 'list',
            onSelect = function() openBillDialog(targetId, jobConfig, entry) end,
        }
    end

    lib.registerContext({ id = 'ds_billing_katalog', title = ('%s – Vorlage wählen'):format(Config.Labels[jobConfig.typ]), options = options })
    lib.showContext('ds_billing_katalog')
end

exports.ox_target:addGlobalPlayer({
    {
        name = 'ds_billing_create',
        icon = 'fa-solid fa-file-invoice-dollar',
        label = 'Rechnung / Bußgeld ausstellen',
        distance = Config.Distance,
        canInteract = function() return getBillingJob() ~= nil end,
        onSelect = function(data)
            startBilling(GetPlayerServerId(NetworkGetPlayerIndexFromPed(data.entity)))
        end,
    },
})

---------------------------------------------------------------------------
-- Eigene Rechnungen / Firmenrechnungen
---------------------------------------------------------------------------

local openMenu

local function openIssuedMenu()
    local bills, myCitizenId, isBoss = lib.callback.await('ds_billing:server:getIssued', false)
    if not bills then return notify('Deine Firma stellt keine Rechnungen aus.', 'error') end

    local options = {}
    for _, bill in ipairs(bills) do
        local canCancel = bill.aussteller == myCitizenId or isBoss
        options[#options + 1] = {
            title = ('#%d · %s · %s'):format(bill.id, formatMoney(bill.betrag), bill.empfaenger_name),
            description = ('%s\nvon %s am %s'):format(bill.grund, bill.aussteller_name, bill.datum),
            icon = 'file-invoice',
            disabled = not canCancel,
            onSelect = function()
                local confirm = lib.alertDialog({
                    header = ('#%d stornieren?'):format(bill.id),
                    content = ('%s an %s: %s'):format(formatMoney(bill.betrag), bill.empfaenger_name, bill.grund),
                    centered = true,
                    cancel = true,
                    labels = { confirm = 'Stornieren', cancel = 'Abbrechen' },
                })
                if confirm == 'confirm' then
                    local ok = lib.callback.await('ds_billing:server:cancel', false, bill.id)
                    notify(ok and 'Storniert.' or 'Stornieren nicht möglich.', ok and 'success' or 'error')
                end
                openIssuedMenu()
            end,
        }
    end
    if #options == 0 then
        options[1] = { title = 'Keine offenen Rechnungen', disabled = true }
    end

    lib.registerContext({ id = 'ds_billing_issued', title = 'Offene Rechnungen der Firma', menu = 'ds_billing_main', options = options })
    lib.showContext('ds_billing_issued')
end

openMenu = function()
    local bills = lib.callback.await('ds_billing:server:getMine', false)
    local total = 0
    local options = {}

    for _, bill in ipairs(bills) do
        total = total + bill.betrag
        options[#options + 1] = {
            title = ('%s · %s'):format(Config.Labels[bill.typ] or 'Rechnung', formatMoney(bill.betrag)),
            description = ('%s\n%s (%s) am %s'):format(bill.grund, bill.job_label, bill.aussteller_name, bill.datum),
            icon = bill.typ == 'bussgeld' and 'scale-balanced' or 'file-invoice-dollar',
            onSelect = function()
                local confirm = lib.alertDialog({
                    header = ('%s #%d bezahlen?'):format(Config.Labels[bill.typ] or 'Rechnung', bill.id),
                    content = ('**%s** an %s vom Bankkonto überweisen.\n\n%s'):format(formatMoney(bill.betrag), bill.job_label, bill.grund),
                    centered = true,
                    cancel = true,
                    labels = { confirm = 'Bezahlen', cancel = 'Abbrechen' },
                })
                if confirm == 'confirm' then
                    local ok, err = lib.callback.await('ds_billing:server:pay', false, bill.id)
                    notify(ok and 'Bezahlt.' or err, ok and 'success' or 'error')
                end
                openMenu()
            end,
        }
    end

    if #options == 0 then
        options[1] = { title = 'Keine offenen Rechnungen', icon = 'check', disabled = true }
    end

    local job = exports.qbx_core:GetPlayerData()?.job
    if job and Config.Jobs[job.name] then
        options[#options + 1] = { title = ('Rechnungen von %s verwalten'):format(job.label), icon = 'building', arrow = true, onSelect = openIssuedMenu }
    end

    lib.registerContext({
        id = 'ds_billing_main',
        title = total > 0 and ('Meine Rechnungen – offen: %s'):format(formatMoney(total)) or 'Meine Rechnungen',
        options = options,
    })
    lib.showContext('ds_billing_main')
end

RegisterCommand(Config.Command, function()
    if not LocalPlayer.state.isLoggedIn then return end
    openMenu()
end, false)
TriggerEvent('chat:addSuggestion', '/' .. Config.Command, 'Eigene Rechnungen und Bußgelder anzeigen und bezahlen')
