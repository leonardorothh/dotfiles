-- ~/.config/hypr/lua/config/vars.lua
-- Default apps come from the settings store (domain `apps`, defaults in
-- ~/.config/rice/defaults/apps.json); the fallbacks keep the binds working
-- when the store cannot be read.
local settings = require("lib.settings")

local function app(key, fallback)
    local v = settings.get("apps." .. key)
    if type(v) == "string" and v ~= "" then return v end
    return fallback
end

local M       = {}

M.mainMod     = "SUPER"
M.terminal    = app("terminal", "kitty")
M.fileManager = app("fileManager", "nautilus")
M.browser     = app("browser", "brave-origin")
M.menu        = "qs ipc call launcher toggle"
M.lock        = "qs ipc call lock lock"

return M
