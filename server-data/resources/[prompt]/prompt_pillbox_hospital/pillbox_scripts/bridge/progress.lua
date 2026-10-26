-- ════════════════════════════════════════════════════════════════════════════
--  PROGRESS BRIDGE   (OPEN FILE — client)
--  Progress.run(label, durationMs) -> true if it completed   (blocks until done)
--  Progress.cancel()                                         (no-op when nothing runs)
--  'auto': ox_lib's progress circle if running, else a native label + bar.
--  Config.progress = 'custom' -> CustomProgress / CustomProgressCancel below.
-- ════════════════════════════════════════════════════════════════════════════
if IsDuplicityVersion() then return end

Progress = {}

local active, cancelled = false, false

local function mode()
    local m = (Config and Config.progress) or 'auto'
    if m ~= 'auto' then return m end
    return PILLBOX.hasOxLib() and 'ox_lib' or 'native'
end

local function native(label, duration)
    active, cancelled = true, false
    local startAt = GetGameTimer()
    while not cancelled do
        local frac = (GetGameTimer() - startAt) / duration
        if frac >= 1.0 then break end
        BeginTextCommandDisplayText('STRING')
        AddTextComponentSubstringPlayerName(label)
        SetTextFont(4)
        SetTextScale(0.40, 0.40)
        SetTextColour(255, 255, 255, 230)
        SetTextCentre(true)
        SetTextOutline()
        EndTextCommandDisplayText(0.5, 0.80)
        DrawRect(0.5, 0.838, 0.16, 0.006, 0, 0, 0, 160)
        DrawRect(0.42 + 0.08 * frac, 0.838, 0.16 * frac, 0.006, 255, 255, 255, 220)
        Wait(0)
    end
    active = false
    return not cancelled
end

function Progress.run(label, duration)
    local m = mode()
    if m == 'custom' and CustomProgress then return CustomProgress(label, duration) end
    if m == 'ox_lib' then
        return exports.ox_lib:progressCircle({
            duration = duration, label = label, useWhileDead = false, canCancel = false,
            disable = { move = true, car = true, combat = true },
        })
    end
    return native(label, duration)
end

function Progress.cancel()
    local m = mode()
    if m == 'custom' then
        if CustomProgressCancel then pcall(CustomProgressCancel) end
    elseif m == 'ox_lib' then
        -- ox_lib's cancelProgress THROWS when no bar is active
        if exports.ox_lib:progressActive() then exports.ox_lib:cancelProgress() end
    elseif active then
        cancelled = true
    end
end

-- ── CUSTOM PROGRESS HOOKS ─────────────────────────────────────────────────────
-- Used when Config.progress = 'custom':
--   function CustomProgress(label, durationMs) return exports.my_ui:Progress(label, durationMs) end
--   function CustomProgressCancel() exports.my_ui:CancelProgress() end
