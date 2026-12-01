-- ~/.config/hypr/lua/config/autostart.lua
local vars = require("config.vars")

hl.on("hyprland.start", function()
    hl.exec_cmd("awww-daemon")
    hl.exec_cmd("nm-applet")
    hl.exec_cmd("qs")
    -- Locks before suspend / lid close (idle timers live in the shell).
    hl.exec_cmd("hypridle")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    hl.exec_cmd(vars.terminal)
end)
