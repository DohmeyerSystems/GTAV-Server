-- ============================================
-- CUSTOM ACCESS CHECK
-- ============================================
-- Edit this function to add your own server-side logic.
-- Return true = allowed, false = denied.
-- Enable in config.lua: Config.access.custom.enabled = true
--
-- Examples:
--   Check gang membership
--   Check a database flag
--   Check player level / reputation
--   Check if player owns a nearby property
-- ============================================

---@param source number Player server ID
---@return boolean allowed
function CustomAccessCheck(source)
    return true
end

-- ============================================
-- CUSTOM DANCER PAYMENT
-- ============================================
-- Enable in config.lua: Config.dancers.moneySystem = 'custom'
-- Implement your own payment logic here.
-- Return true = payment successful, false = insufficient funds / denied.
--
-- Examples:
--   Use a custom currency system
--   Use a third-party banking resource
--   Integrate with a casino chip/token system
-- ============================================

---@param source number Player server ID
---@param amount number Amount to charge
---@param moneyType string 'cash' | 'bank'
---@param reason string Description of the charge
---@return boolean success
function CustomDancerPayment(source, amount, moneyType, reason)
    -- Replace with your custom payment logic
    return true
end
