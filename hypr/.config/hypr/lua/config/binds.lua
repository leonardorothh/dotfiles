-- ~/.config/hypr/lua/config/keybinds.lua
-- Every bind goes through lib/binds.lua: B.bind(id, name, category, keys,
-- dispatcher, opts, meta). The id is how the Settings window refers to a
-- bind (overrides in ~/.config/atol/settings/shortcuts.json), so keep ids stable when editing.
local vars = require("config.vars")
local B    = require("lib.binds")
local WS   = require("lib.workspaces")
local mod  = vars.mainMod

local function exec(cmd) return hl.dsp.exec_cmd(cmd) end
local function run(cmd) return { action = cmd } end
local fixed = { editable = false }

-- A bind that runs `qs ipc call <call>`.
local function ipc(id, name, category, keys, call, opts)
    local cmd = "qs ipc call " .. call
    B.bind(id, name, category, keys, exec(cmd), opts, run(cmd))
end

-- Apps
B.bind("app.terminal", "Open terminal", "Apps", mod .. " + T", exec(vars.terminal), nil, run(vars.terminal))
B.bind("app.files", "Open file manager", "Apps", mod .. " + E", exec(vars.fileManager), nil, run(vars.fileManager))
B.bind("app.browser", "Open browser", "Apps", mod .. " + B", exec(vars.browser), nil, run(vars.browser))
B.bind("shell.launcher", "Launcher", "Shell", mod .. " + R", exec(vars.menu), nil, run(vars.menu))
ipc("app.calculator", "Calculator", "Apps", "XF86Calculator", "launcher open calculator")

-- Shell
B.bind("shell.lock", "Lock screen", "Shell", mod .. " + L", exec(vars.lock), nil, run(vars.lock))
ipc("shell.settings", "Settings", "Shell", mod .. " + I", "settings toggle")
ipc("shell.keybinds", "Keyboard shortcuts", "Shell", mod .. " + K", "keys toggle")
ipc("shell.dashboard", "Dashboard", "Shell", mod .. " + D", "island toggle")
-- Projection popup (Mirror / Extend / External only / Laptop only).
ipc("shell.displays", "Display mode", "Shell", mod .. " + P", "displays popup")
-- Wallpaper and theme carousel in the island.
ipc("shell.wallpaper_switcher", "Wallpaper switcher", "Shell", mod .. " + W", "switcher toggle wallpaper")
ipc("shell.theme_switcher", "Theme switcher", "Shell", mod .. " + SHIFT + W", "switcher toggle theme")
-- Launcher tabs.
ipc("shell.clipboard", "Clipboard history", "Shell", mod .. " + SHIFT + V", "launcher open clipboard")
ipc("shell.emoji", "Emoji picker", "Shell", mod .. " + period", "launcher open emoji")
-- Quick toggles.
ipc("shell.dnd", "Toggle do not disturb", "Shell", mod .. " + N", "notifs dnd")
ipc("shell.gamemode", "Toggle game mode", "Shell", mod .. " + SHIFT + G", "gamemode toggle")
ipc("shell.caffeine", "Toggle caffeine", "Shell", mod .. " + SHIFT + C", "caffeine toggle")
ipc("shell.nightlight", "Toggle night light", "Shell", mod .. " + SHIFT + N", "nightlight toggle")
-- Settings pages, on Omarchy's panel keys.
ipc("settings.network", "Network settings", "Shell", mod .. " + CTRL + N", "settings open network")
ipc("settings.bluetooth", "Bluetooth settings", "Shell", mod .. " + CTRL + B", "settings open bluetooth")
ipc("settings.sound", "Sound settings", "Shell", mod .. " + CTRL + A", "settings open sound")
ipc("settings.displays", "Display settings", "Shell", mod .. " + CTRL + D", "settings open displays")
ipc("settings.power", "Power settings", "Shell", mod .. " + CTRL + P", "settings open power")
-- The launcher's list of actions, and a reminder typed there.
ipc("shell.actions", "Actions menu", "Shell", mod .. " + CTRL + O", "launcher open actions")
ipc("reminder.set", "Set a reminder", "Shell", mod .. " + CTRL + R", "launcher open reminder")
-- Notifications.
-- "equal" is the key printed with + (= alone, + with Shift).
ipc("notifications.clear", "Clear all notifications", "Shell", mod .. " + equal", "notifs clear")
-- Keyboard layout: the island shows the new one.
ipc("keyboard.nextLayout", "Next keyboard layout", "Shell", mod .. " + space", "input nextLayout")
-- The first press asks for a second one within a few seconds.
ipc("session.exit", "Exit Hyprland", "Shell", mod .. " + Escape", "session exit")

-- Screenshot and recording (the shell's capture tool). The overlay picks
-- region, window or screen (1/2/3) and shot or recording (Tab).
ipc("screenshot.region", "Screenshot", "Screenshot", "Print", "capture open shot region")
ipc("capture.record", "Record screen / stop recording", "Screenshot", mod .. " + SHIFT + R", "capture record")
B.bind("tool.color_picker", "Pick a color", "Screenshot", mod .. " + Print", exec("hyprpicker -a"), nil,
    run("hyprpicker -a"))
local extract = "~/.config/quickshell/scripts/capture-extract.sh "
B.bind("tool.ocr", "Copy text from the screen", "Screenshot", mod .. " + CTRL + Print", exec(extract .. "text"), nil,
    run(extract .. "text"))
B.bind("tool.qr", "Read a QR code on the screen", "Screenshot", mod .. " + SHIFT + Print", exec(extract .. "qr"), nil,
    run(extract .. "qr"))

-- Screen zoom around the cursor.
B.bind("zoom.in", "Zoom in", "Shell", mod .. " + CTRL + Z", function()
    local zoom = tonumber(hl.get_config("cursor.zoom_factor")) or 1
    hl.config({ cursor = { zoom_factor = zoom + 1 } })
end, { repeating = true }, run("Zoom in"))
B.bind("zoom.reset", "Reset zoom", "Shell", mod .. " + CTRL + ALT + Z", function()
    hl.config({ cursor = { zoom_factor = 1 } })
end, nil, run("Reset zoom"))

-- Window manager
B.bind("window.close", "Close window", "Windows", mod .. " + Q", hl.dsp.window.close(), nil, run("Close window"))
B.bind("window.close_all", "Close all windows", "Windows", mod .. " + SHIFT + Delete", function()
    for _, w in ipairs(hl.get_windows() or {}) do
        hl.dispatch(hl.dsp.window.close({ window = "address:" .. w.address }))
    end
end, nil, run("Close all windows"))
B.bind("window.float", "Toggle floating", "Windows", mod .. " + V", hl.dsp.window.float({ action = "toggle" }), nil,
    run("Toggle floating"))
B.bind("window.fullscreen", "Toggle fullscreen", "Windows", mod .. " + F", hl.dsp.window.fullscreen(), nil,
    run("Toggle fullscreen"))
B.bind("window.split", "Toggle split", "Windows", mod .. " + J", hl.dsp.layout("togglesplit"), nil,
    run("Toggle split direction"))

-- Pop the focused window out: floating, pinned on every workspace and centered
-- at 60 % of the screen; again puts it back in the tiles.
local function pop_window()
    local w = hl.get_active_window()
    if not w then return end
    local sel = "address:" .. w.address
    if w.pinned then
        hl.dispatch(hl.dsp.window.pin({ window = sel }))
        hl.dispatch(hl.dsp.window.float({ action = "disable", window = sel }))
        return
    end
    local m = w.monitor
    hl.dispatch(hl.dsp.window.float({ action = "enable", window = sel }))
    if m then
        local scale = (m.scale and m.scale > 0) and m.scale or 1
        hl.dispatch(hl.dsp.window.resize({ x = math.floor(m.width / scale * 0.6), y = math.floor(m.height / scale * 0.6), window = sel }))
    end
    hl.dispatch(hl.dsp.window.center({ window = sel }))
    hl.dispatch(hl.dsp.window.pin({ window = sel }))
    hl.dispatch(hl.dsp.window.bring_to_top())
end
-- Also run by the launcher's action (hyprctl eval).
atol_pop_window = pop_window
B.bind("window.pop", "Pop window out (floating, pinned)", "Windows", mod .. " + O", pop_window, nil,
    run("Pop window out"))

-- ALT+Tab / ALT+SHIFT+Tab: next / previous window across every workspace
-- (ordered by workspace, then by age), raised on top. Hyprland's own
-- cycle_next stays inside the current workspace.
local function cycle_windows(step)
    return function()
        local list = {}
        for _, w in ipairs(hl.get_windows() or {}) do
            if w.workspace and w.workspace.id > 0 then list[#list + 1] = w end
        end
        if #list < 2 then return end
        table.sort(list, function(a, b)
            if a.workspace.id ~= b.workspace.id then return a.workspace.id < b.workspace.id end
            return tostring(a.stable_id) < tostring(b.stable_id)
        end)
        local active, at = hl.get_active_window(), 0
        for i, w in ipairs(list) do
            if active and w.address == active.address then at = i end
        end
        if at == 0 then at = step > 0 and #list or 1 end
        local target = list[(at - 1 + step) % #list + 1]
        hl.dispatch(hl.dsp.focus({ window = "address:" .. target.address }))
        hl.dispatch(hl.dsp.window.bring_to_top())
    end
end
B.bind("window.cycle_next", "Next window", "Windows", "ALT + Tab", cycle_windows(1), nil, run("Focus next window"))
B.bind("window.cycle_prev", "Previous window", "Windows", "ALT + SHIFT + Tab", cycle_windows(-1), nil,
    run("Focus previous window"))

-- Focus, move and resize the focused window (resize step in pixels), and
-- send the window or the workspace to the monitor in that direction.
local resize = { left = { -40, 0 }, right = { 40, 0 }, up = { 0, -40 }, down = { 0, 40 } }
local directions = { "left", "right", "up", "down" }
-- One loop per action: the shortcuts page lists them in this order.
for _, dir in ipairs(directions) do
    B.bind("focus." .. dir, "Focus " .. dir, "Focus", mod .. " + " .. dir, hl.dsp.focus({ direction = dir }), nil,
        run("Move focus " .. dir))
end
for _, dir in ipairs(directions) do
    B.bind("window.move." .. dir, "Move window " .. dir, "Windows", mod .. " + SHIFT + " .. dir,
        hl.dsp.window.move({ direction = dir }), nil, run("Move window " .. dir))
end
for _, dir in ipairs(directions) do
    B.bind("window.resize." .. dir, "Resize window " .. dir, "Windows", mod .. " + CTRL + " .. dir,
        hl.dsp.window.resize({ x = resize[dir][1], y = resize[dir][2], relative = true }), { repeating = true },
        run("Resize window " .. dir))
end
for _, dir in ipairs(directions) do
    local d = dir:sub(1, 1)
    -- A move toward no monitor would show an error on screen.
    B.bind("window.monitor." .. dir, "Move window to " .. dir .. " monitor", "Monitors",
        mod .. " + SHIFT + CTRL + " .. dir, function()
            local target = hl.get_monitor(d)
            if target then hl.dispatch(hl.dsp.window.move({ monitor = target.name })) end
        end, nil, run("Move window to the monitor " .. dir))
end
for _, dir in ipairs(directions) do
    B.bind("workspace.monitor." .. dir, "Move workspace to " .. dir .. " monitor", "Monitors",
        mod .. " + SHIFT + ALT + " .. dir, WS.move_to_monitor(dir:sub(1, 1)), nil,
        run("Move workspace to the monitor " .. dir))
end

-- Workspaces
B.group("workspace.focus", "Go to workspace 1–10", "Workspaces", mod .. " + 1…0", "Focus workspace N")
B.group("workspace.move", "Move window to workspace 1–10", "Workspaces", mod .. " + SHIFT + 1…0",
    "Move window to workspace N")
for i = 1, 10 do
    local key = i % 10
    B.bind("workspace.focus." .. i, "Go to workspace " .. i, "Workspaces", mod .. " + " .. key,
        WS.focus(i), nil, { group = "workspace.focus" })
    B.bind("workspace.move." .. i, "Move window to workspace " .. i, "Workspaces", mod .. " + SHIFT + " .. key,
        WS.move_window(i), nil, { group = "workspace.move" })
end

-- Scratchpad and Mouse
-- Back to the workspace you came from (press again to return).
B.bind("workspace.previous", "Previous workspace", "Workspaces", mod .. " + Tab",
    hl.dsp.focus({ workspace = "previous" }), nil, run("Go to the previous workspace"))

B.bind("scratchpad.toggle", "Toggle scratchpad", "Workspaces", mod .. " + S",
    hl.dsp.workspace.toggle_special("magic"), nil, run("Toggle special workspace"))
B.bind("scratchpad.move", "Move window to scratchpad", "Workspaces", mod .. " + SHIFT + S",
    hl.dsp.window.move({ workspace = "special:magic" }), nil, run("Move window to special workspace"))
B.bind("workspace.next", "Next workspace", "Mouse", mod .. " + mouse_down", hl.dsp.focus({ workspace = WS.enabled() and "m+1" or "e+1" }), nil,
    { action = "Scroll to next workspace", editable = false })
B.bind("workspace.prev", "Previous workspace", "Mouse", mod .. " + mouse_up", hl.dsp.focus({ workspace = WS.enabled() and "m-1" or "e-1" }), nil,
    { action = "Scroll to previous workspace", editable = false })
B.bind("mouse.drag", "Drag window", "Mouse", mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true },
    { action = "Drag window", editable = false })
B.bind("mouse.resize", "Resize window", "Mouse", mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true },
    { action = "Resize window", editable = false })

-- Media
-- Volume and brightness steps (percent) from the settings store (input.json);
-- ALT gives 1% steps, SHIFT+brightness jumps to the maximum or minimum.
local settings = require("lib.settings")
local function step(key)
    local v = tonumber(settings.get("input." .. key)) or 5
    return tostring(math.max(1, math.min(50, math.floor(v))))
end
local volume, brightness = step("volumeStep"), step("brightnessStep")
local media = { locked = true, repeating = true }
local brightnessStep = "~/.config/quickshell/scripts/brightness-step.sh "
local kbd = "~/.config/quickshell/scripts/kbd-backlight.sh "
B.bind("media.volume_up", "Volume up", "Media", "XF86AudioRaiseVolume",
    exec("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ " .. volume .. "%+"), media, fixed)
B.bind("media.volume_down", "Volume down", "Media", "XF86AudioLowerVolume",
    exec("wpctl set-volume @DEFAULT_AUDIO_SINK@ " .. volume .. "%-"), media, fixed)
B.bind("media.volume_up_fine", "Volume up 1%", "Media", "ALT + XF86AudioRaiseVolume",
    exec("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 1%+"), media, fixed)
B.bind("media.volume_down_fine", "Volume down 1%", "Media", "ALT + XF86AudioLowerVolume",
    exec("wpctl set-volume @DEFAULT_AUDIO_SINK@ 1%-"), media, fixed)
B.bind("media.mute", "Mute", "Media", "XF86AudioMute",
    exec("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), media, fixed)
B.bind("media.next_output", "Switch audio output", "Media", "SHIFT + XF86AudioMute",
    exec("qs ipc call audio nextOutput"), { locked = true }, fixed)
-- Through the shell so the island says muted or on. qs exits 0 even when the
-- target is missing, so the answer decides: anything else means the shell is
-- down and wpctl does it. No key repeat: holding the key would flip it back.
B.bind("media.mic_mute", "Mute microphone", "Media", "XF86AudioMicMute",
    exec('case "$(qs ipc call audio micMute 2>/dev/null)" in muted|on|none) ;; '
        .. "*) wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle ;; esac"), { locked = true }, fixed)
B.bind("brightness.up", "Brightness up", "Media", "XF86MonBrightnessUp",
    exec(brightnessStep .. "+" .. brightness), media, fixed)
B.bind("brightness.down", "Brightness down", "Media", "XF86MonBrightnessDown",
    exec(brightnessStep .. "-" .. brightness), media, fixed)
B.bind("brightness.up_fine", "Brightness up 1%", "Media", "ALT + XF86MonBrightnessUp",
    exec(brightnessStep .. "+1"), media, fixed)
B.bind("brightness.down_fine", "Brightness down 1%", "Media", "ALT + XF86MonBrightnessDown",
    exec(brightnessStep .. "-1"), media, fixed)
B.bind("brightness.max", "Brightness maximum", "Media", "SHIFT + XF86MonBrightnessUp",
    exec(brightnessStep .. "+100"), { locked = true }, fixed)
B.bind("brightness.min", "Brightness minimum", "Media", "SHIFT + XF86MonBrightnessDown",
    exec(brightnessStep .. "-100"), { locked = true }, fixed)
B.bind("keyboard.light_up", "Keyboard light up", "Media", "XF86KbdBrightnessUp", exec(kbd .. "up"), media, fixed)
B.bind("keyboard.light_down", "Keyboard light down", "Media", "XF86KbdBrightnessDown", exec(kbd .. "down"), media,
    fixed)
B.bind("keyboard.light_cycle", "Keyboard light cycle", "Media", "XF86KbdLightOnOff", exec(kbd .. "cycle"),
    { locked = true }, fixed)
B.bind("touchpad.toggle", "Toggle touchpad", "Media", "XF86TouchpadToggle", exec("qs ipc call input touchpad toggle"),
    { locked = true }, fixed)
B.bind("touchpad.on", "Touchpad on", "Media", "XF86TouchpadOn", exec("qs ipc call input touchpad on"),
    { locked = true }, fixed)
B.bind("touchpad.off", "Touchpad off", "Media", "XF86TouchpadOff", exec("qs ipc call input touchpad off"),
    { locked = true }, fixed)
-- The same without media keys.
B.bind("media.next_alt", "Next track (keyboard)", "Media", mod .. " + ALT + right", exec("playerctl next"),
    { locked = true }, run("playerctl next"))
B.bind("media.prev_alt", "Previous track (keyboard)", "Media", mod .. " + ALT + left", exec("playerctl previous"),
    { locked = true }, run("playerctl previous"))
B.bind("media.play_alt", "Play / pause (keyboard)", "Media", mod .. " + ALT + space", exec("playerctl play-pause"),
    { locked = true }, run("playerctl play-pause"))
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
WS.setup()
