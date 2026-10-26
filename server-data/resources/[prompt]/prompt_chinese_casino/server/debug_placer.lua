-- ============================================
-- DEBUG DANCER PLACEMENT — SERVER
-- !!! Config.testCommands must be TRUE to use !!!
-- !!! SET Config.testCommands = false BEFORE RELEASE !!!
-- ============================================

if not Config.testCommands then return end

-- Register chat suggestion
TriggerEvent('chat:addSuggestion', '/dancer', 'Open dancer placement tool UI')
