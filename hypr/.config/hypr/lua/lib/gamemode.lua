-- ~/.config/hypr/lua/lib/gamemode.lua
-- The shell's Game Mode (services/GameMode.qml) leaves a marker in
-- $XDG_RUNTIME_DIR while it is on. A Hyprland reload (every wallpaper change)
-- reads it, so the effects never come back for a moment.

local settings = require("lib.settings")

local M = {}

-- Turns animations, blur and shadows off when the marker exists. Call after
-- the settings store was applied.
function M.apply_if_on()
    local dir = os.getenv("XDG_RUNTIME_DIR")
    if not dir or dir == "" then return end
    local marker = io.open(dir .. "/rice-game-mode")
    if not marker then return end
    marker:close()
    settings.preview("appearance", { blur = 0, shadows = false })
    settings.preview("hyprland", { animations = { enabled = false } })
end

return M
