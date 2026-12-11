-- Hyprland config of the Atol greeter (tools/greeter/session.sh): one
-- fullscreen Quickshell and nothing else.
local share = os.getenv("ATOL_GREETER_SHARE") or "/usr/share/atol-greeter"
package.path = share .. "/hypr/lua/?.lua;" .. package.path

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

hl.config({
    ecosystem = { no_update_news = true, no_donation_nag = true },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true, force_default_wallpaper = 0 },
    animations = { enabled = false },
})

-- The password is typed in the same layouts as in the user's session.
local ok, err = pcall(function()
    local settings = require("lib.settings")
    local input = require("lib.input").to_hypr(settings.load("input"))
    if input then hl.config({ input = input }) end
end)
if not ok then print("greeter: keyboard: " .. tostring(err)) end

hl.bind("SUPER + space", hl.dsp.exec_cmd("hyprctl switchxkblayout all next"))

hl.on("hyprland.start", function()
    hl.exec_cmd("qs -p " .. share .. "/greeter.qml >\"$HOME/qs.log\" 2>&1; echo $? >\"$HOME/qs-exit\"; "
        .. "hyprctl dispatch 'hl.dsp.exit()'")
end)
