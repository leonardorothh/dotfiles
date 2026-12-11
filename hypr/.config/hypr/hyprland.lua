-- ~/.config/hypr/hyprland.lua
package.path = os.getenv("HOME") .. "/.config/hypr/lua/?.lua;" .. package.path

require("config.env")
require("config.monitors")
require("theme.appearance")
require("rules.windows")
require("rules.layers")
require("config.binds")
require("config.autostart")
-- Values from the settings store (~/.config/rice/defaults + settings).
require("config.settings")
-- Your own additions, kept out of git: ~/.config/rice/user/hyprland.lua is
-- read last, so it can override anything above. An error in it is shown and
-- the rest of the config stays.
local user = os.getenv("HOME") .. "/.config/rice/user/hyprland.lua"
local file = io.open(user, "r")
if file then
    file:close()
    local ok, err = pcall(dofile, user)
    if not ok then print("hyprland.lua: " .. tostring(err)) end
end
