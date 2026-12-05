-- ~/.config/hypr/lua/config/monitors.lua
-- Catch-all rule: any screen at its preferred mode, placed automatically.
-- Per-screen layouts (resolution, position, scale, mirror...) are display
-- profiles from Settings > Displays, applied by lib/displays.lua (at load
-- from config/settings.lua, live by the shell).

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = 1,
})
