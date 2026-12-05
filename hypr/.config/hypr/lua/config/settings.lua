-- ~/.config/hypr/lua/config/settings.lua
-- Applies the settings store (lib/settings.lua): versioned defaults in
-- ~/.config/rice/defaults, the user's changes from the shell's Settings
-- window in ~/.config/rice/settings. Hyprland files hold no tunable
-- literals: their values come from here. The shell applies changes live
-- with `hyprctl eval 'require("lib.settings").apply(...)'`.

local settings = require("lib.settings")
local input = require("lib.input")

-- A reload drops the capture submap's Escape bind but not the submap:
-- never stay in it (Settings > Keyboard & Mouse key capture).
require("lib.binds").end_capture()

-- One part failing must not stop the others.
local function guarded(what, f, ...)
    local ok, err = pcall(f, ...)
    if not ok then print("settings.lua: " .. what .. ": " .. tostring(err)) end
end

-- decoration.blur.enabled/size and decoration.shadow.enabled are owned by
-- the appearance domain (Settings > Appearance: blur, shadows), not by
-- defaults/hyprland.json; appearance is applied after hyprland.
for _, domain in ipairs({ "hyprland", "appearance", "network" }) do
    guarded(domain, settings.apply, domain)
end
-- Game Mode keeps the effects off across reloads.
guarded("game mode", require("lib.gamemode").apply_if_on)
-- Keyboard, pointer, touchpad, devices and the 3-finger swipe; then the
-- saved shortcut overrides over config/binds.lua. Load time only: the
-- shell changes both live through lib/input.lua and lib/binds.lua.
guarded("input", input.apply_all)
guarded("shortcuts", input.apply_shortcuts, settings.load("shortcuts"))
-- The last display profile (Settings > Displays), by description; the
-- shell applies the full profile for the connected screens after start.
guarded("displays", require("lib.displays").apply_active)
