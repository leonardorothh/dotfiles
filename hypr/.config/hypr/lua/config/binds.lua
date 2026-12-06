-- ~/.config/hypr/lua/config/keybinds.lua
-- Every bind goes through lib/binds.lua: B.bind(id, name, category, keys,
-- dispatcher, opts, meta). The id is how the Settings window refers to a
-- bind (overrides in ~/.config/rice/settings/shortcuts.json), so keep ids stable when editing.
local vars = require("config.vars")
local B    = require("lib.binds")
local mod  = vars.mainMod

local function exec(cmd) return hl.dsp.exec_cmd(cmd) end
local function run(cmd) return { action = cmd } end
local fixed = { editable = false }

-- Apps
B.bind("app.terminal", "Open terminal", "Apps", mod .. " + T", exec(vars.terminal), nil, run(vars.terminal))
B.bind("app.files", "Open file manager", "Apps", mod .. " + E", exec(vars.fileManager), nil, run(vars.fileManager))
B.bind("shell.launcher", "Launcher", "Shell", mod .. " + R", exec(vars.menu), nil, run(vars.menu))
B.bind("app.browser", "Open browser", "Apps", mod .. " + B", exec(vars.browser), nil, run(vars.browser))
B.bind("shell.lock", "Lock screen", "Shell", mod .. " + L", exec(vars.lock), nil, run(vars.lock))
B.bind("shell.settings", "Settings", "Shell", mod .. " + I", exec("qs ipc call settings toggle"), nil,
    run("qs ipc call settings toggle"))
-- Projection popup (Mirror / Extend / External only / Laptop only).
B.bind("shell.displays", "Display mode", "Shell", mod .. " + P", exec("qs ipc call displays popup"), nil,
    run("qs ipc call displays popup"))
-- Undo a display change waiting for Keep (resolution, scale, rotation...)
-- without the mouse; also works while the session is locked.
B.bind("shell.displays_revert", "Revert display change", "Shell", mod .. " + Escape",
    exec("qs ipc call displays revert"), { locked = true }, run("qs ipc call displays revert"))

-- Wallpaper and theme carousel in the island.
B.bind("shell.wallpaper_switcher", "Wallpaper switcher", "Shell", mod .. " + W",
    exec("qs ipc call switcher toggle wallpaper"), nil, run("qs ipc call switcher toggle wallpaper"))
B.bind("shell.theme_switcher", "Theme switcher", "Shell", mod .. " + SHIFT + W",
    exec("qs ipc call switcher toggle theme"), nil, run("qs ipc call switcher toggle theme"))

-- Screenshot and recording (the shell's capture tool).
local function capture(call) return exec("qs ipc call capture " .. call), nil, run("qs ipc call capture " .. call) end
B.bind("screenshot.region", "Screenshot region", "Screenshot", "Print", capture("open shot region"))
B.bind("screenshot.edit", "Screenshot region and edit", "Screenshot", "SHIFT + Print", capture("edit"))
B.bind("screenshot.window", "Screenshot window", "Screenshot", "SUPER + Print", capture("open shot window"))
B.bind("screenshot.screen", "Screenshot screen", "Screenshot", "CTRL + Print", capture("screen"))
B.bind("capture.record", "Record screen / stop recording", "Screenshot", mod .. " + SHIFT + R", capture("record"))

-- Window manager
B.bind("window.close", "Close window", "Windows", mod .. " + C", hl.dsp.window.close(), nil, run("Close window"))
B.bind("window.float", "Toggle floating", "Windows", mod .. " + V", hl.dsp.window.float({ action = "toggle" }), nil,
    run("Toggle floating"))
B.bind("window.pseudo", "Toggle pseudotile", "Windows", mod .. " + SHIFT + P", hl.dsp.window.pseudo(), nil,
    run("Toggle pseudotile"))
B.bind("window.split", "Toggle split", "Windows", mod .. " + J", hl.dsp.layout("togglesplit"), nil,
    run("Toggle split direction"))
B.bind("session.exit", "Exit Hyprland", "Windows", mod .. " + SHIFT + M",
    exec("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"), nil,
    run("Exit Hyprland"))

-- Keyboard layout: the island shows the new one.
B.bind("keyboard.nextLayout", "Next keyboard layout", "Windows", mod .. " + M",
    exec("qs ipc call input nextLayout"), nil, run("qs ipc call input nextLayout"))

-- Focus
for _, dir in ipairs({ "left", "right", "up", "down" }) do
    B.bind("focus." .. dir, "Focus " .. dir, "Focus", mod .. " + " .. dir, hl.dsp.focus({ direction = dir }), nil,
        run("Move focus " .. dir))
end

-- Workspaces
B.group("workspace.focus", "Go to workspace 1–10", "Workspaces", mod .. " + 1…0", "Focus workspace N")
B.group("workspace.move", "Move window to workspace 1–10", "Workspaces", mod .. " + SHIFT + 1…0",
    "Move window to workspace N")
for i = 1, 10 do
    local key = i % 10
    B.bind("workspace.focus." .. i, "Go to workspace " .. i, "Workspaces", mod .. " + " .. key,
        hl.dsp.focus({ workspace = i }), nil, { group = "workspace.focus" })
    B.bind("workspace.move." .. i, "Move window to workspace " .. i, "Workspaces", mod .. " + SHIFT + " .. key,
        hl.dsp.window.move({ workspace = i }), nil, { group = "workspace.move" })
end

-- Scratchpad and Mouse
B.bind("scratchpad.toggle", "Toggle scratchpad", "Workspaces", mod .. " + S",
    hl.dsp.workspace.toggle_special("magic"), nil, run("Toggle special workspace"))
B.bind("scratchpad.move", "Move window to scratchpad", "Workspaces", mod .. " + SHIFT + S",
    hl.dsp.window.move({ workspace = "special:magic" }), nil, run("Move window to special workspace"))
B.bind("workspace.next", "Next workspace", "Mouse", mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }), nil,
    { action = "Scroll to next workspace", editable = false })
B.bind("workspace.prev", "Previous workspace", "Mouse", mod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }), nil,
    { action = "Scroll to previous workspace", editable = false })
B.bind("mouse.drag", "Drag window", "Mouse", mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true },
    { action = "Drag window", editable = false })
B.bind("mouse.resize", "Resize window", "Mouse", mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true },
    { action = "Resize window", editable = false })

-- Others
-- Volume and brightness steps (percent) from the settings store (input.json).
local settings = require("lib.settings")
local function step(key)
    local v = tonumber(settings.get("input." .. key)) or 5
    return tostring(math.max(1, math.min(50, math.floor(v))))
end
local volume, brightness = step("volumeStep"), step("brightnessStep")
local media = { locked = true, repeating = true }
B.bind("media.volume_up", "Volume up", "Media", "XF86AudioRaiseVolume",
    exec("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ " .. volume .. "%+"), media, fixed)
B.bind("media.volume_down", "Volume down", "Media", "XF86AudioLowerVolume",
    exec("wpctl set-volume @DEFAULT_AUDIO_SINK@ " .. volume .. "%-"), media, fixed)
B.bind("media.mute", "Mute", "Media", "XF86AudioMute",
    exec("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), media, fixed)
B.bind("media.mic_mute", "Mute microphone", "Media", "XF86AudioMicMute",
    exec("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), media, fixed)
B.bind("brightness.up", "Brightness up", "Media", "XF86MonBrightnessUp",
    exec("~/.config/quickshell/scripts/brightness-step.sh +" .. brightness), media, fixed)
B.bind("brightness.down", "Brightness down", "Media", "XF86MonBrightnessDown",
    exec("~/.config/quickshell/scripts/brightness-step.sh -" .. brightness), media, fixed)
B.bind("media.next", "Next track", "Media", "XF86AudioNext", exec("playerctl next"), { locked = true }, fixed)
B.bind("media.pause", "Play / pause", "Media", "XF86AudioPause", exec("playerctl play-pause"), { locked = true }, fixed)
B.bind("media.play", "Play / pause", "Media", "XF86AudioPlay", exec("playerctl play-pause"), { locked = true }, fixed)
B.bind("media.prev", "Previous track", "Media", "XF86AudioPrev", exec("playerctl previous"), { locked = true }, fixed)

-- Lid and power button: the shell holds the logind inhibitor and runs the
-- action chosen in the settings (services/PowerButtons.qml).
B.bind("power.lid_closed", "Lid closed", "System", "switch:on:Lid Switch", exec("qs ipc call power lid closed"),
    { locked = true }, fixed)
B.bind("power.lid_open", "Lid opened", "System", "switch:off:Lid Switch", exec("qs ipc call power lid open"),
    { locked = true }, fixed)
B.bind("power.button", "Power button", "System", "XF86PowerOff", exec("qs ipc call power button"), { locked = true },
    fixed)

B.export()
