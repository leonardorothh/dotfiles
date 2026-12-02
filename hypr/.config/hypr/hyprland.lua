-- ~/.config/hypr/hyprland.lua
package.path = os.getenv("HOME") .. "/.config/hypr/lua/?.lua;" .. package.path

require("config.env")
require("config.monitors")
require("theme.appearance")
require("theme.animations")
require("config.input")
require("rules.windows")
require("rules.layers")
require("config.binds")
require("config.autostart")
-- Values from the settings store (~/.config/rice/defaults + settings).
require("config.settings")
-- Settings saved from the shell's Settings window (overrides the above).
require("config.rice")