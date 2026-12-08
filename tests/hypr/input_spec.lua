package.path = "tests/hypr/?.lua;" .. package.path
local S = require("stub")

-- Runs config/settings.lua with HOME pointing at a temp dir holding the
-- repo defaults (input.json deep-merged with `defaults`, a Lua table) and
-- the user files `user` ({ domain = json text }, nil = none).
local function run_settings(user, defaults)
    local json = require("lib.json")
    local base = assert(json.read("rice/.config/rice/defaults/input.json"))
    for k, v in pairs(defaults or {}) do base[k] = v end
    local home = os.tmpname()
    os.remove(home)
    os.execute("mkdir -p " .. home .. "/.config/rice/defaults " .. home .. "/.config/rice/settings")
    os.execute("cp rice/.config/rice/defaults/hyprland.json " .. home .. "/.config/rice/defaults/")
    assert(json.write(home .. "/.config/rice/defaults/input.json", base))
    for domain, text in pairs(user or {}) do
        local f = assert(io.open(home .. "/.config/rice/settings/" .. domain .. ".json", "w"))
        f:write(text)
        f:close()
    end
    local getenv = os.getenv
    os.getenv = function(k) if k == "HOME" then return home end return getenv(k) end
    hl.device = function(t) S.calls.device = S.calls.device or {}; table.insert(S.calls.device, t) end
    local B = require("lib.binds")
    B.bind("app.terminal", "Open terminal", "Apps", "SUPER + T", hl.dsp.exec_cmd("kitty"))
    B.bind("window.pseudo", "Toggle pseudotile", "Windows", "SUPER + P", hl.dsp.window.pseudo())
    local ok, err = pcall(require, "config.settings")
    os.getenv = getenv
    os.execute("rm -rf " .. home)
    if not ok then error(err, 2) end
end

local function input_config()
    for _, c in ipairs(S.calls.config) do
        if c.input then return c.input end
    end
end

S.test("no user files: defaults applied, gesture on", function()
    run_settings(nil)
    S.eq(#S.calls.gesture, 1, "gesture")
    S.eq(S.calls.gesture[1].fingers, 3)
    local i = input_config()
    S.ok(i, "input config")
    S.eq(i.kb_layout, "us")
    S.eq(i.kb_options, "")
    S.eq(i.follow_mouse, 1)
    S.eq(i.touchpad.tap_to_click, true)
    S.eq(i.touchpad.middle_button_emulation, false)
    S.eq(i.kb_model, "")
    S.eq(#(S.calls.device or {}), 0, "no machine-specific device")
    S.eq(#S.calls.unbind, 0)
end)

S.test("user input overrides defaults at start", function()
    run_settings({ input = '{"repeatRate":30,"layouts":[{"layout":"br"},{"layout":"us","variant":"intl"}]}' })
    local i = input_config()
    S.eq(i.kb_layout, "br,us")
    S.eq(i.kb_variant, ",intl")
    S.eq(i.repeat_rate, 30)
    S.eq(i.repeat_delay, 300, "default kept")
end)

S.test("live apply_input sends only the given keys", function()
    run_settings(nil)
    S.calls.config = {}
    require("lib.input").apply_input({ repeatRate = 40 })
    local i = input_config()
    local n = 0
    for _ in pairs(i) do n = n + 1 end
    S.eq(n, 1, "only one key")
    S.eq(i.repeat_rate, 40)
end)

S.test("extraOptions survive a caps change", function()
    run_settings({ input = '{"capsLock":"esc"}' }, { extraOptions = { "compose:ralt" } })
    S.eq(input_config().kb_options, "caps:escape,compose:ralt")
end)

S.test("live caps change keeps saved switch and extra options", function()
    run_settings({ input = '{"switchKeys":"grp:win_space_toggle"}' }, { extraOptions = { "compose:ralt" } })
    S.calls.config = {}
    require("lib.input").apply_input({ capsLock = "ctrl" })
    S.eq(input_config().kb_options, "grp:win_space_toggle,ctrl:nocaps,compose:ralt")
end)

S.test("caps and switch build kb_options", function()
    run_settings({ input = '{"capsLock":"ctrl","switchKeys":"grp:alt_shift_toggle"}' })
    S.eq(input_config().kb_options, "grp:alt_shift_toggle,ctrl:nocaps")
end)

S.test("other kb_options survive a caps change", function()
    run_settings({ input = '{"capsLock":"esc"}' }, {
        extraOptions = { "compose:ralt" }, capsLock = "ctrl", switchKeys = "grp:win_space_toggle",
    })
    S.eq(input_config().kb_options, "grp:win_space_toggle,caps:escape,compose:ralt")
end)

S.test("a switch change keeps an extra caps option", function()
    run_settings({ input = '{"switchKeys":""}' }, { extraOptions = { "caps:swapescape" } })
    S.eq(input_config().kb_options, "caps:swapescape")
end)

S.test("follow mouse on keeps the default mode", function()
    run_settings({ input = '{"followMouse":true}' }, { followMouseMode = 2 })
    S.eq(input_config().follow_mouse, 2)
end)

S.test("disabled custom shortcuts are not bound", function()
    run_settings({ shortcuts = '{"custom":[{"id":"custom.a","name":"A","keys":"SUPER + Y","disabled":true,'
        .. '"action":{"type":"exec","command":"x"}}]}' })
    S.eq(S.bound_at_end("SUPER + Y"), nil)
end)

S.test("touchpad and pointer keys map to hyprland names", function()
    run_settings({ input = '{"followMouse":false,"accelProfile":"flat","touchpad":{"tapToClick":false,"clickMethod":"fingers"}}' })
    local i = input_config()
    S.eq(i.follow_mouse, 0)
    S.eq(i.accel_profile, "flat")
    S.eq(i.touchpad.tap_to_click, false)
    S.eq(i.touchpad.clickfinger_behavior, true)
end)

S.test("converters returning false are kept", function()
    run_settings({ input = '{"touchpad":{"clickMethod":"areas"}}' })
    S.eq(input_config().touchpad.clickfinger_behavior, false)
end)

S.test("a reload leaves the capture submap", function()
    hl.current = "rice_capture"
    run_settings(nil)
    S.eq(hl.get_current_submap(), "")
end)

S.test("swipe off skips the gesture", function()
    run_settings({ input = '{"touchpad":{"swipeWorkspaces":false}}' })
    S.eq(#S.calls.gesture, 0)
end)

S.test("override disables a base bind", function()
    run_settings({ shortcuts = '{"overrides":[{"id":"app.terminal","disabled":true}]}' })
    S.eq(S.calls.unbind[1], "SUPER + T")
end)

S.test("override with new keys rebinds", function()
    run_settings({ shortcuts = '{"overrides":[{"id":"app.terminal","keys":"SUPER + ALT + T"}]}' })
    S.ok(S.last_bind("SUPER + ALT + T"))
end)

S.test("override for unknown id is skipped and printed", function()
    run_settings({ shortcuts = '{"overrides":[{"id":"app.gone","disabled":true},{"id":"window.pseudo","disabled":true}]}' })
    S.eq(S.calls.unbind[1], "SUPER + P", "later override still applied")
    local found = false
    for _, p in ipairs(S.calls.print) do
        if p:find("app.gone", 1, true) then found = true end
    end
    S.ok(found, "printed")
end)

S.test("bad custom entries skipped, valid one bound", function()
    run_settings({ shortcuts = '{"custom":[{"id":"c1","name":"A","action":{"type":"exec","command":"x"}},'
        .. '{"id":"c2","name":"B","keys":"SUPER + F8","action":{"type":"bogus"}},'
        .. '{"id":"c3","name":"C","keys":"SUPER + F9","action":{"type":"exec","command":"notify-send hi"}}]}' })
    S.eq(S.last_bind("SUPER + F8"), nil)
    S.ok(S.last_bind("SUPER + F9"))
    S.ok(#S.calls.print >= 2, "two skips printed")
end)

S.test("override order does not kill a rebound bind", function()
    -- [B -> A's keys, A disabled]: A must be unbound before B binds.
    run_settings({ shortcuts = '{"overrides":[{"id":"window.pseudo","keys":"SUPER + T"},{"id":"app.terminal","disabled":true}]}' })
    S.eq(S.bound_at_end("SUPER + T"), "Toggle pseudotile")
    S.eq(S.bound_at_end("SUPER + P"), nil, "pseudo moved off P")
end)

S.test("a throwing entry does not stop later ones", function()
    local user = {
        input = '{"repeatRate":40}',
        shortcuts = '{"custom":['
            .. '{"id":"c1","name":"Boom","keys":"SUPER + F7","action":{"type":"exec","command":"x"}},'
            .. '{"id":"c2","name":"Ok","keys":"SUPER + F9","action":{"type":"exec","command":"y"}}]}',
        appearance = '{"shadows":false}',
    }
    local bind, config = hl.bind, hl.config
    hl.bind = function(keys, d, o) if keys == "SUPER + F7" then error("bad key") end return bind(keys, d, o) end
    hl.config = function(t) if t.input then error("bad input") end return config(t) end
    run_settings(user)
    S.ok(S.last_bind("SUPER + F9"), "later custom bound")
    local shadow = false
    for _, c in ipairs(S.calls.config) do if c.decoration then shadow = true end end
    S.ok(shadow, "appearance block still applied")
    S.ok(#S.calls.print >= 2, "errors printed")
end)

S.test("wrong-typed input values fall back to defaults with a log line", function()
    run_settings({ input = '{"repeatRate":"40","followMouse":0,"touchpad":true,"repeatDelay":300,"devices":[{"name":"epic-mouse-v1","sensitivity":-0.5}]}' })
    local i = input_config()
    S.eq(i.repeat_rate, 40)
    S.eq(i.follow_mouse, 1)
    S.eq(i.repeat_delay, 300)
    S.eq(i.touchpad.tap_to_click, true, "touchpad defaults kept")
    local n = 0
    for _, p in ipairs(S.calls.print) do
        if p:find("input%.repeatRate") or p:find("input%.followMouse") or p:find("input%.touchpad") then n = n + 1 end
    end
    S.eq(n, 3, "three keys logged")
    S.eq(S.calls.device[1].name, "epic-mouse-v1", "devices still applied")
    S.eq(#S.calls.gesture, 1, "gesture still registered")
end)

S.done()
