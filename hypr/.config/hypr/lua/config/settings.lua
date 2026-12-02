-- ~/.config/hypr/lua/config/settings.lua
-- Applies the settings store (lib/settings.lua): versioned defaults in
-- ~/.config/rice/defaults, the user's changes from the shell's Settings
-- window in ~/.config/rice/settings. Hyprland files hold no tunable
-- literals: their values come from here. The shell applies changes live
-- with `hyprctl eval 'require("lib.settings").apply(...)'`.

local settings = require("lib.settings")

-- One domain failing must not stop the others.
for _, domain in ipairs({ "hyprland", "appearance", "network" }) do
    local ok, err = pcall(settings.apply, domain)
    if not ok then print("settings.lua: " .. domain .. ": " .. tostring(err)) end
end
