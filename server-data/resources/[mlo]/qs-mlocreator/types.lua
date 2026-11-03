---@meta

---@class ClientFramework
---@field getPlayerData fun(self: ClientFramework): table
---@field getIdentifier fun(self: ClientFramework): string|nil
---@field getJobName fun(self: ClientFramework): string
---@field getJobGrade fun(self: ClientFramework): number
---@field reloadSkin fun(self: ClientFramework)

---@class ServerFramework
---@field getPlayerFromId fun(self: ServerFramework, source: number): table|nil
---@field getIdentifier fun(self: ServerFramework, source: number): string|nil
---@field playerIsAdmin fun(self: ServerFramework, source: number): boolean
