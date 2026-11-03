-- Discord / external webhooks (filled in later publish/build phases)
Webhooks = Webhooks or {}

---@param name string
---@param payload table
function Webhooks.Send(name, payload)
    local url = Webhooks[name]
    if not url or url == '' then
        return false
    end
    -- Implementation lands with build/publish phases.
    Debug('Webhook stub', name, payload)
    return false
end
