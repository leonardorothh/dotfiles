package.path = "tests/hypr/?.lua;" .. package.path
local S = require("stub")

local function tmpfile()
    return os.tmpname()
end

local function read(path)
    local f = assert(io.open(path))
    local s = f:read("a")
    f:close()
    return s
end

S.test("bind registers with description", function()
    local B = require("lib.binds")
    local d = hl.dsp.exec_cmd("kitty")
    B.bind("app.terminal", "Open terminal", "Apps", "SUPER + T", d, nil, { action = "exec: kitty" })
    local b = S.last_bind("SUPER + T")
    S.ok(b, "bound")
    S.eq(b.dsp, d, "dispatcher")
    S.eq(b.opts.description, "Open terminal", "description")
end)

S.test("bind keeps caller opts", function()
    local B = require("lib.binds")
    B.bind("media.mute", "Mute", "Media", "XF86AudioMute", hl.dsp.exec_cmd("x"), { locked = true }, { editable = false })
    local b = S.last_bind("XF86AudioMute")
    S.eq(b.opts.locked, true, "locked")
    S.eq(b.opts.description, "Mute", "description")
end)

S.test("rebind moves keys keeping dispatcher", function()
    local B = require("lib.binds")
    local d = hl.dsp.exec_cmd("kitty")
    B.bind("app.terminal", "Open terminal", "Apps", "SUPER + T", d)
    S.ok(B.rebind("app.terminal", "SUPER + ALT + T"))
    S.eq(S.calls.unbind[#S.calls.unbind], "SUPER + T", "unbind old")
    S.eq(S.last_bind("SUPER + ALT + T").dsp, d, "same dispatcher")
    S.eq(B.current_keys("app.terminal"), "SUPER + ALT + T")
end)

S.test("disable then restore", function()
    local B = require("lib.binds")
    B.bind("app.terminal", "Open terminal", "Apps", "SUPER + T", hl.dsp.exec_cmd("kitty"))
    B.disable("app.terminal")
    S.eq(S.calls.unbind[#S.calls.unbind], "SUPER + T")
    S.eq(B.current_keys("app.terminal"), nil)
    local n = #S.calls.bind
    B.restore("app.terminal")
    S.eq(#S.calls.bind, n + 1, "rebound")
    S.eq(S.calls.bind[#S.calls.bind].keys, "SUPER + T")
    S.eq(B.current_keys("app.terminal"), "SUPER + T")
end)

S.test("restore after rebind returns default keys", function()
    local B = require("lib.binds")
    B.bind("app.terminal", "Open terminal", "Apps", "SUPER + T", hl.dsp.exec_cmd("kitty"))
    B.rebind("app.terminal", "SUPER + Y")
    B.restore("app.terminal")
    S.eq(S.calls.unbind[#S.calls.unbind], "SUPER + Y")
    S.eq(B.current_keys("app.terminal"), "SUPER + T")
end)

S.test("unknown id is rejected", function()
    local B = require("lib.binds")
    local ok, why = B.rebind("app.gone", "SUPER + T")
    S.eq(ok, false)
    S.ok(why)
end)

S.test("normalize orders modifiers", function()
    local B = require("lib.binds")
    S.eq(B.normalize("SHIFT + SUPER + c"), "SUPER + SHIFT + c")
    S.eq(B.normalize("alt+ctrl+Delete"), "CTRL + ALT + Delete")
    S.eq(B.normalize("Print"), "Print")
end)

S.test("custom workspace bind follows the monitor when workspaces are per monitor", function()
    S.per_monitor(true)
    local B = require("lib.binds")
    S.ok(B.custom_bind({ id = "c9", name = "WS", keys = "SUPER + F10", action = { type = "window", action = "workspace", arg = 3 } }))
    S.eq(type(S.last_bind("SUPER + F10").dsp), "function")
end)

S.test("custom bind exec and window", function()
    S.per_monitor(false)
    local B = require("lib.binds")
    S.ok(B.custom_bind({ id = "c1", name = "Probe", keys = "SUPER + F9", action = { type = "exec", command = "notify-send hi" } }))
    local b = S.last_bind("SUPER + F9")
    S.eq(b.dsp.dsp, "exec_cmd")
    S.eq(b.dsp.arg, "notify-send hi")
    S.ok(B.custom_bind({ id = "c2", name = "WS", keys = "SUPER + F10", action = { type = "window", action = "workspace", arg = 3 } }))
    S.eq(S.last_bind("SUPER + F10").dsp.dsp, "focus")
    S.ok(B.custom_bind({ id = "c3", name = "Launcher", keys = "SUPER + F11", action = { type = "shell", target = "launcher", fn = "toggle" } }))
    S.eq(S.last_bind("SUPER + F11").dsp.arg, "qs ipc call launcher toggle")
    B.custom_unbind("c1")
    S.eq(S.calls.unbind[#S.calls.unbind], "SUPER + F9")
end)

S.test("custom bind rejects bad entries", function()
    local B = require("lib.binds")
    S.eq(B.custom_bind({ id = "c1", keys = "SUPER + F9", action = { type = "bogus" } }), false)
    S.eq(B.custom_bind({ id = "c2", action = { type = "exec", command = "x" } }), false)
    S.eq(#S.calls.bind, 0)
end)

S.test("shell action quotes args", function()
    local B = require("lib.binds")
    S.ok(B.custom_bind({ id = "c1", keys = "SUPER + F9", action = { type = "shell", target = "island", fn = "open", args = { "general" } } }))
    S.eq(S.last_bind("SUPER + F9").dsp.arg, "qs ipc call island open 'general'")
end)

S.test("export writes catalog without grouped members", function()
    local B = require("lib.binds")
    B.bind("app.terminal", "Open terminal", "Apps", "SUPER + T", hl.dsp.exec_cmd("kitty"), nil, { action = "exec: kitty" })
    B.group("workspace.focus", "Go to workspace 1–10", "Workspaces", "SUPER + 1…0", "focus workspace")
    for i = 1, 3 do
        B.bind("workspace.focus." .. i, "Workspace " .. i, "Workspaces", "SUPER + " .. i, hl.dsp.focus({ workspace = i }), nil, { group = "workspace.focus" })
    end
    local path = tmpfile()
    B.export(path)
    local s = read(path)
    os.remove(path)
    S.ok(s:find('"id":"app.terminal"', 1, true), "terminal in export")
    S.ok(s:find('"id":"workspace.focus"', 1, true), "group in export")
    S.ok(not s:find('"workspace.focus.1"', 1, true), "members omitted")
    S.ok(s:find('"editable":false', 1, true), "group not editable")
    S.ok(s:find('"action":"exec: kitty"', 1, true), "action string")
end)

S.test("export writes through a temp file and renames it", function()
    local B = require("lib.binds")
    B.bind("app.terminal", "Open terminal", "Apps", "SUPER + T", hl.dsp.exec_cmd("kitty"))
    local renamed = {}
    local rename = os.rename
    os.rename = function(a, b) renamed[#renamed + 1] = { a, b } return rename(a, b) end
    local path = os.tmpname()
    B.export(path)
    os.rename = rename
    S.eq(#renamed, 1, "one rename")
    S.eq(renamed[1][2], path)
    S.ok(not io.open(renamed[1][1]), "temp file gone")
    os.remove(path)
end)

S.test("export lists group member keys", function()
    local B = require("lib.binds")
    B.group("workspace.focus", "Go to workspace 1–10", "Workspaces", "SUPER + 1…0", "focus")
    B.bind("workspace.focus.1", "WS 1", "Workspaces", "SUPER + 1", hl.dsp.focus({ workspace = 1 }), nil, { group = "workspace.focus" })
    B.bind("workspace.focus.2", "WS 2", "Workspaces", "SUPER + 2", hl.dsp.focus({ workspace = 2 }), nil, { group = "workspace.focus" })
    local c = B.catalog()
    S.eq(c[1].id, "workspace.focus")
    S.eq(#c[1].members, 2)
    S.eq(c[1].members[2], "SUPER + 2")
end)

S.test("capture enters an empty submap and leaves it", function()
    local B = require("lib.binds")
    B.begin_capture()
    S.eq(hl.get_current_submap(), "rice_capture")
    local esc
    for _, b in ipairs(S.calls.bind) do
        if b.submap == "rice_capture" then
            S.eq(b.keys, "Escape", "only Escape bound in the submap")
            esc = b
        end
    end
    S.ok(esc, "Escape bound")
    S.ok(esc.dsp.arg:find('submap("reset")', 1, true), "Escape resets without the shell")
    B.end_capture()
    S.eq(hl.get_current_submap(), "")
end)

S.test("capture keeps lid, power and XF86 binds", function()
    local B = require("lib.binds")
    B.bind("power.lid_closed", "Lid closed", "System", "switch:on:Lid Switch", hl.dsp.exec_cmd("lid"))
    B.bind("power.button", "Power button", "System", "XF86PowerOff", hl.dsp.exec_cmd("pw"))
    B.bind("app.terminal", "Open terminal", "Apps", "SUPER + T", hl.dsp.exec_cmd("kitty"))
    B.begin_capture()
    local inside = {}
    for _, b in ipairs(S.calls.bind) do
        if b.submap == "rice_capture" then inside[b.keys] = true end
    end
    S.ok(inside["switch:on:Lid Switch"], "lid bound in capture")
    S.ok(inside["XF86PowerOff"], "power key bound in capture")
    S.ok(not inside["SUPER + T"], "normal binds left out")
    B.end_capture()
end)

S.test("end_capture leaves other submaps alone", function()
    local B = require("lib.binds")
    hl.current = "resize"
    B.end_capture()
    S.eq(hl.get_current_submap(), "resize")
end)

S.test("unbinding shared keys keeps the other bind", function()
    local B = require("lib.binds")
    B.bind("app.terminal", "Open terminal", "Apps", "SUPER + T", hl.dsp.exec_cmd("kitty"))
    S.ok(B.custom_bind({ id = "c1", name = "Dup", keys = "SUPER + T", action = { type = "exec", command = "x" } }))
    B.custom_unbind("c1")
    S.eq(S.bound_at_end("SUPER + T"), "Open terminal")
end)

S.test("disabling a base bind keeps another base bind on its keys", function()
    local B = require("lib.binds")
    B.bind("a", "A", "X", "SUPER + K", hl.dsp.exec_cmd("a"))
    B.bind("b", "B", "X", "SUPER + J", hl.dsp.exec_cmd("b"))
    B.rebind("b", "SUPER + K")
    B.disable("a")
    S.eq(S.bound_at_end("SUPER + K"), "B", "B bound again after A's unbind")
    S.eq(B.current_keys("b"), "SUPER + K")
end)

S.test("Escape cannot be taken by a shortcut", function()
    local B = require("lib.binds")
    B.bind("a", "A", "X", "SUPER + K", hl.dsp.exec_cmd("a"))
    S.eq(B.rebind("a", "Escape"), false)
    S.eq(B.custom_bind({ id = "c", keys = "escape", action = { type = "exec", command = "x" } }), false)
end)

S.test("config.binds registers the 119 base binds with unique keys", function()
    local home = os.tmpname()
    os.remove(home)
    os.execute("mkdir -p " .. home)
    local getenv = os.getenv
    os.getenv = function(k) if k == "HOME" then return home end return getenv(k) end
    require("config.binds")
    os.getenv = getenv
    S.eq(#S.calls.bind, 119, "bind count")
    local seen = {}
    for _, b in ipairs(S.calls.bind) do
        S.ok(not seen[b.keys], "duplicate keys " .. b.keys)
        seen[b.keys] = true
        S.ok(b.opts.description and b.opts.description ~= "", "description for " .. b.keys)
    end
    S.ok(io.open(home .. "/.cache/rice/binds.json"), "catalog exported")
    os.execute("rm -rf " .. home)
end)

S.done()
