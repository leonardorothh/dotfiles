package.path = "tests/hypr/?.lua;" .. package.path
local S = require("stub")

-- Temp HOME with ~/.config/rice/defaults/<domain>.json and
-- ~/.config/rice/settings/<domain>.json from the given tables of raw JSON
-- text (nil table = no directory). Returns the home path; HOME points there
-- until restore() runs.
local getenv = os.getenv
local function home_with(defaults, user)
    local home = os.tmpname()
    os.remove(home)
    local function fill(dir, files)
        if not files then return end
        os.execute("mkdir -p " .. dir)
        for name, text in pairs(files) do
            local f = assert(io.open(dir .. "/" .. name .. ".json", "w"))
            f:write(text)
            f:close()
        end
    end
    fill(home .. "/.config/rice/defaults", defaults)
    fill(home .. "/.config/rice/settings", user)
    os.getenv = function(k) if k == "HOME" then return home end return getenv(k) end
    return home
end
local function restore(home)
    os.getenv = getenv
    os.execute("rm -rf " .. home)
end
-- Runs fn with a temp HOME, always cleaning up.
local function with_home(defaults, user, fn)
    local home = home_with(defaults, user)
    local ok, err = pcall(fn, home)
    restore(home)
    if not ok then error(err, 0) end
end

local HYPR = '{"general":{"gaps_in":2,"gaps_out":4},"decoration":{"blur":{"passes":3}}}'
local INPUT = '{"layouts":[{"layout":"br","variant":""},{"layout":"us","variant":""}],"extraOptions":["compose:ralt"]}'

local function prints_matching(pattern)
    local n = 0
    for _, p in ipairs(S.calls.print) do
        if p:find(pattern) then n = n + 1 end
    end
    return n
end

S.test("merge keeps defaults and overrides leaves", function()
    local m = require("lib.settings").merge({ a = 1, t = { x = 1, y = 2 } }, { t = { y = 3 } })
    S.eq(m.a, 1)
    S.eq(m.t.x, 1)
    S.eq(m.t.y, 3)
end)

S.test("merge does not change its inputs", function()
    local base = { t = { x = 1 } }
    require("lib.settings").merge(base, { t = { x = 2 } })
    S.eq(base.t.x, 1)
end)

S.test("arrays replace whole", function()
    with_home({ input = INPUT }, { input = '{"layouts":[{"layout":"us","variant":"intl"}]}' }, function()
        local i = require("lib.settings").load("input")
        S.eq(#i.layouts, 1)
        S.eq(i.layouts[1].variant, "intl")
        S.eq(i.extraOptions[1], "compose:ralt")
    end)
end)

S.test("empty user list replaces a default list", function()
    with_home({ input = INPUT }, { input = '{"extraOptions":[]}' }, function()
        S.eq(#require("lib.settings").load("input").extraOptions, 0)
    end)
end)

S.test("missing user file uses defaults", function()
    with_home({ hyprland = HYPR }, nil, function()
        S.eq(require("lib.settings").get("hyprland.general.gaps_in"), 2)
        S.eq(#S.calls.print, 0)
    end)
end)

S.test("user value overrides default", function()
    with_home({ hyprland = HYPR }, { hyprland = '{"general":{"gaps_in":5}}' }, function()
        local s = require("lib.settings")
        S.eq(s.get("hyprland.general.gaps_in"), 5)
        S.eq(s.get("hyprland.general.gaps_out"), 4)
        S.eq(s.get("hyprland.decoration.blur.passes"), 3)
    end)
end)

S.test("get of a missing path is nil", function()
    with_home({ hyprland = HYPR }, nil, function()
        local s = require("lib.settings")
        S.eq(s.get("hyprland.nope.deeper"), nil)
        S.eq(s.get("hyprland.general.gaps_in.x"), nil)
    end)
end)

S.test("broken user file falls back and logs once", function()
    with_home({ hyprland = HYPR }, { hyprland = '{"general":' }, function()
        local s = require("lib.settings")
        S.eq(s.get("hyprland.general.gaps_in"), 2)
        S.eq(s.get("hyprland.general.gaps_out"), 4)
        S.eq(#S.calls.print, 1)
        S.eq(prints_matching("^settings.lua: hyprland:"), 1)
    end)
end)

S.test("user file that is not an object falls back and logs", function()
    with_home({ hyprland = HYPR }, { hyprland = '[1,2]' }, function()
        S.eq(require("lib.settings").get("hyprland.general.gaps_in"), 2)
        S.eq(prints_matching("^settings.lua: hyprland:"), 1)
    end)
end)

S.test("missing defaults dir logs and returns user values only", function()
    with_home(nil, { hyprland = '{"general":{"gaps_in":5}}' }, function()
        local s = require("lib.settings")
        S.eq(s.get("hyprland.general.gaps_in"), 5)
        S.eq(s.get("hyprland.general.gaps_out"), nil)
        S.eq(#S.calls.print, 1)
        S.eq(prints_matching("^settings.lua: hyprland:"), 1)
    end)
end)

S.test("domain with no defaults file is quiet", function()
    with_home({}, { appearance = '{"blur":4}' }, function()
        S.eq(require("lib.settings").get("appearance.blur"), 4)
        S.eq(#S.calls.print, 0)
    end, true)
end)

S.test("reload re-reads the file", function()
    with_home({ hyprland = HYPR }, { hyprland = '{"general":{"gaps_in":5}}' }, function(home)
        local s = require("lib.settings")
        S.eq(s.get("hyprland.general.gaps_in"), 5)
        local f = assert(io.open(home .. "/.config/rice/settings/hyprland.json", "w"))
        f:write('{"general":{"gaps_in":7}}')
        f:close()
        S.eq(s.get("hyprland.general.gaps_in"), 5, "cached")
        s.reload("hyprland")
        S.eq(s.get("hyprland.general.gaps_in"), 7)
    end)
end)

S.test("repo defaults match the hand-written values", function()
    local json = require("lib.json")
    local h = assert(json.read("rice/.config/rice/defaults/hyprland.json"))
    S.eq(h.general.gaps_in, 2)
    S.eq(h.general.layout, "dwindle")
    S.eq(h.decoration.blur.vibrancy, 0.1696)
    S.eq(h.misc.allow_session_lock_restore, true)
    S.eq(h.animations.enabled, true)
    S.eq(h.general.col, nil, "colors stay in theme/colors.lua")
    local i = assert(json.read("rice/.config/rice/defaults/input.json"))
    S.eq(i.layouts[1].layout, "br")
    S.eq(i.followMouseMode, 1)
    S.eq(i.devices[1].name, "epic-mouse-v1")
    S.eq(i.devices[1].sensitivity, -0.5)
    S.eq(i.touchpad.swipeWorkspaces, true)
end)

S.done()
