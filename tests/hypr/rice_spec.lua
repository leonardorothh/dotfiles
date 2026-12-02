package.path = "tests/hypr/?.lua;" .. package.path
local S = require("stub")

-- Runs config/rice.lua with HOME pointing at a temp dir holding `json` as
-- ~/.config/rice/settings.json (nil = no file).
local function run_rice(json, base)
    local home = os.tmpname()
    os.remove(home)
    os.execute("mkdir -p " .. home .. "/.config/rice")
    if json then
        local f = assert(io.open(home .. "/.config/rice/settings.json", "w"))
        f:write(json)
        f:close()
    end
    base = base or {}
    hl.get_config = function(key) return base[key] end
    local getenv = os.getenv
    os.getenv = function(k) if k == "HOME" then return home end return getenv(k) end
    local B = require("lib.binds")
    B.bind("app.terminal", "Open terminal", "Apps", "SUPER + T", hl.dsp.exec_cmd("kitty"))
    B.bind("window.pseudo", "Toggle pseudotile", "Windows", "SUPER + P", hl.dsp.window.pseudo())
    local ok, err = pcall(require, "config.rice")
    os.getenv = getenv
    local defaults = io.open(home .. "/.cache/rice/input-defaults.json")
    local dtext = defaults and defaults:read("a")
    if defaults then defaults:close() end
    os.execute("rm -rf " .. home)
    if not ok then error(err, 2) end
    return dtext
end

local function input_config()
    for _, c in ipairs(S.calls.config) do
        if c.input then return c.input end
    end
end

S.test("no settings file: gesture on, no input config", function()
    run_rice(nil)
    S.eq(#S.calls.gesture, 1, "gesture")
    S.eq(S.calls.gesture[1].fingers, 3)
    S.eq(input_config(), nil, "no input config")
    S.eq(#S.calls.unbind, 0)
end)

S.test("empty settings: gesture on, nothing else", function()
    run_rice("{}")
    S.eq(#S.calls.gesture, 1)
    S.eq(input_config(), nil)
end)

S.test("sparse input maps only changed keys", function()
    run_rice('{"input":{"repeatRate":40,"layouts":[{"layout":"br"},{"layout":"us","variant":"intl"}]}}')
    local i = input_config()
    S.ok(i, "input config")
    S.eq(i.kb_layout, "br,us")
    S.eq(i.kb_variant, ",intl")
    S.eq(i.repeat_rate, 40)
    local n = 0
    for _ in pairs(i) do n = n + 1 end
    S.eq(n, 3, "only three keys")
end)

S.test("caps and switch build kb_options", function()
    run_rice('{"input":{"capsLock":"ctrl","switchKeys":"grp:alt_shift_toggle"}}')
    S.eq(input_config().kb_options, "grp:alt_shift_toggle,ctrl:nocaps")
end)

S.test("other kb_options survive a caps change", function()
    run_rice('{"input":{"capsLock":"esc"}}', {
        ["input:kb_options"] = "compose:ralt,ctrl:nocaps,grp:win_space_toggle",
    })
    S.eq(input_config().kb_options, "grp:win_space_toggle,caps:escape,compose:ralt")
end)

S.test("a switch change keeps the hand-written caps option", function()
    run_rice('{"input":{"switchKeys":""}}', { ["input:kb_options"] = "caps:swapescape" })
    S.eq(input_config().kb_options, "caps:swapescape")
end)

S.test("follow mouse on keeps the hand-written mode", function()
    run_rice('{"input":{"followMouse":true}}', { ["input:follow_mouse"] = 2 })
    S.eq(input_config().follow_mouse, 2)
end)

S.test("disabled custom shortcuts are not bound", function()
    run_rice('{"shortcuts":{"custom":[{"id":"custom.a","name":"A","keys":"SUPER + Y","disabled":true,'
        .. '"action":{"type":"exec","command":"x"}}]}}')
    S.eq(S.bound_at_end("SUPER + Y"), nil)
end)

S.test("touchpad and pointer keys map to hyprland names", function()
    run_rice('{"input":{"followMouse":false,"accelProfile":"flat","touchpad":{"tapToClick":false,"clickMethod":"fingers"}}}')
    local i = input_config()
    S.eq(i.follow_mouse, 0)
    S.eq(i.accel_profile, "flat")
    S.eq(i.touchpad.tap_to_click, false)
    S.eq(i.touchpad.clickfinger_behavior, true)
end)

S.test("converters returning false are kept", function()
    run_rice('{"input":{"touchpad":{"clickMethod":"areas"}}}')
    S.eq(input_config().touchpad.clickfinger_behavior, false)
end)

S.test("a reload leaves the capture submap", function()
    hl.current = "rice_capture"
    run_rice(nil)
    S.eq(hl.get_current_submap(), "")
end)

S.test("swipe off skips the gesture", function()
    run_rice('{"input":{"touchpad":{"swipeWorkspaces":false}}}')
    S.eq(#S.calls.gesture, 0)
end)

S.test("override disables a base bind", function()
    run_rice('{"shortcuts":{"overrides":[{"id":"app.terminal","disabled":true}]}}')
    S.eq(S.calls.unbind[1], "SUPER + T")
end)

S.test("override with new keys rebinds", function()
    run_rice('{"shortcuts":{"overrides":[{"id":"app.terminal","keys":"SUPER + ALT + T"}]}}')
    S.ok(S.last_bind("SUPER + ALT + T"))
end)

S.test("override for unknown id is skipped and printed", function()
    run_rice('{"shortcuts":{"overrides":[{"id":"app.gone","disabled":true},{"id":"window.pseudo","disabled":true}]}}')
    S.eq(S.calls.unbind[1], "SUPER + P", "later override still applied")
    local found = false
    for _, p in ipairs(S.calls.print) do
        if p:find("app.gone", 1, true) then found = true end
    end
    S.ok(found, "printed")
end)

S.test("bad custom entries skipped, valid one bound", function()
    run_rice('{"shortcuts":{"custom":[{"id":"c1","name":"A","action":{"type":"exec","command":"x"}},'
        .. '{"id":"c2","name":"B","keys":"SUPER + F8","action":{"type":"bogus"}},'
        .. '{"id":"c3","name":"C","keys":"SUPER + F9","action":{"type":"exec","command":"notify-send hi"}}]}}')
    S.eq(S.last_bind("SUPER + F8"), nil)
    S.ok(S.last_bind("SUPER + F9"))
    S.ok(#S.calls.print >= 2, "two skips printed")
end)

S.test("override order does not kill a rebound bind", function()
    -- [B -> A's keys, A disabled]: A must be unbound before B binds.
    run_rice('{"shortcuts":{"overrides":[{"id":"window.pseudo","keys":"SUPER + T"},{"id":"app.terminal","disabled":true}]}}')
    S.eq(S.bound_at_end("SUPER + T"), "Toggle pseudotile")
    S.eq(S.bound_at_end("SUPER + P"), nil, "pseudo moved off P")
end)

S.test("a throwing entry does not stop later ones", function()
    local json = '{"input":{"repeatRate":"bad"},"shortcuts":{"custom":['
        .. '{"id":"c1","name":"Boom","keys":"SUPER + F7","action":{"type":"exec","command":"x"}},'
        .. '{"id":"c2","name":"Ok","keys":"SUPER + F9","action":{"type":"exec","command":"y"}}]},'
        .. '"appearance":{"shadows":false}}'
    local bind, config = hl.bind, hl.config
    hl.bind = function(keys, d, o) if keys == "SUPER + F7" then error("bad key") end return bind(keys, d, o) end
    hl.config = function(t) if t.input then error("bad input") end return config(t) end
    run_rice(json)
    S.ok(S.last_bind("SUPER + F9"), "later custom bound")
    local shadow = false
    for _, c in ipairs(S.calls.config) do if c.decoration then shadow = true end end
    S.ok(shadow, "appearance block still applied")
    S.ok(#S.calls.print >= 2, "errors printed")
end)

S.test("defaults snapshot exported before saved values apply", function()
    local d = run_rice('{"input":{"repeatRate":40}}', {
        ["input:repeat_rate"] = 25, ["input:kb_layout"] = "br", ["input:kb_variant"] = "",
        ["input:kb_options"] = "", ["input:follow_mouse"] = 1, ["input:touchpad:tap_to_click"] = true,
    })
    S.ok(d, "defaults file written")
    S.ok(d:find('"repeatRate":25', 1, true), "repeatRate default")
    S.ok(d:find('"followMouse":true', 1, true), "followMouse default")
    S.ok(d:find('"layout":"br"', 1, true), "layout default")
    S.ok(d:find('"swipeWorkspaces":true', 1, true), "swipe default")
end)

S.done()
