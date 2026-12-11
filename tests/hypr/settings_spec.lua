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
    with_home({}, { extra = '{"blur":4}' }, function()
        S.eq(require("lib.settings").get("extra.blur"), 4)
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
    S.eq(h.general.gaps_in, 5)
    S.eq(h.general.resize_on_border, true)
    S.eq(h.misc.disable_hyprland_logo, true)
    S.eq(h.misc.disable_splash_rendering, true)
    S.eq(h.layers.allow_new_top_layers_over_existing_fullscreen, true)
    S.eq(h.general.layout, "dwindle")
    S.eq(h.decoration.blur.vibrancy, 0.1696)
    S.eq(h.misc.allow_session_lock_restore, true)
    S.eq(h.animations.enabled, true)
    S.eq(h.general.col, nil, "colors stay in theme/colors.lua")
    local i = assert(json.read("rice/.config/rice/defaults/input.json"))
    S.eq(i.layouts[1].layout, "us")
    S.eq(i.followMouseMode, 1)
    S.eq(#i.devices, 0, "no machine-specific device")
    S.eq(i.volumeStep, 5)
    S.eq(i.touchpad.swipeWorkspaces, true)
end)

-- ---- Registry: apply / preview ----

local REPO_HYPR = (function()
    local f = assert(io.open("rice/.config/rice/defaults/hyprland.json"))
    local t = f:read("a")
    f:close()
    return t
end)()

local function only_config()
    S.eq(#S.calls.config, 1, "one hl.config call")
    return S.calls.config[1]
end

local function record_env()
    local env = {}
    hl.env = function(k, v) env[k] = v end
    return env
end

S.test("hyprland domain applies merged tree", function()
    with_home({ hyprland = REPO_HYPR }, { hyprland = '{"general":{"gaps_in":6}}' }, function()
        require("lib.settings").apply("hyprland")
        local c = only_config()
        S.eq(c.general.gaps_in, 6)
        S.eq(c.general.gaps_out, 5)
        S.eq(c.decoration.blur.passes, 3)
        S.eq(c.animations.enabled, true)
        S.eq(c.misc.allow_session_lock_restore, true)
    end)
end)

S.test("wrong type key skipped, others apply", function()
    with_home({ hyprland = REPO_HYPR }, { hyprland = '{"general":{"gaps_in":"6","gaps_out":8},"decoration":{"rounding":null}}' }, function()
        require("lib.settings").apply("hyprland")
        local c = only_config()
        S.eq(c.general.gaps_in, 5)
        S.eq(c.general.gaps_out, 8)
        S.eq(c.decoration.rounding, 10)
        S.eq(prints_matching("general.gaps_in"), 1)
    end)
end)

S.test("unknown hyprland key skipped and printed", function()
    with_home({ hyprland = REPO_HYPR }, { hyprland = '{"general":{"no_such":1}}' }, function()
        require("lib.settings").apply("hyprland")
        S.eq(only_config().general.no_such, nil)
        S.eq(prints_matching("general.no_such"), 1)
    end)
end)

S.test("apply re-reads the user file", function()
    with_home({ hyprland = REPO_HYPR }, { hyprland = '{"general":{"gaps_in":6}}' }, function(home)
        local s = require("lib.settings")
        S.eq(s.get("hyprland.general.gaps_in"), 6)
        local f = assert(io.open(home .. "/.config/rice/settings/hyprland.json", "w"))
        f:write('{"general":{"gaps_in":9}}')
        f:close()
        s.apply("hyprland")
        S.eq(only_config().general.gaps_in, 9)
    end)
end)

S.test("appearance blur 0 disables, size clamps to 1", function()
    with_home({}, { appearance = '{"blur":0,"shadows":false}' }, function()
        require("lib.settings").apply("appearance")
        local c = only_config()
        S.eq(c.decoration.blur.enabled, false)
        S.eq(c.decoration.blur.size, 1)
        S.eq(c.decoration.shadow.enabled, false)
    end)
end)

S.test("appearance blur 8.6 floors to 8", function()
    with_home({}, { appearance = '{"blur":8.6}' }, function()
        require("lib.settings").apply("appearance")
        local c = only_config()
        S.eq(c.decoration.blur.enabled, true)
        S.eq(c.decoration.blur.size, 8)
        S.eq(c.decoration.shadow, nil)
    end)
end)

S.test("appearance bad blur type skipped with a print", function()
    with_home({}, { appearance = '{"blur":"6","shadows":true}' }, function()
        require("lib.settings").apply("appearance")
        local c = only_config()
        S.eq(c.decoration.blur, nil)
        S.eq(c.decoration.shadow.enabled, true)
        S.eq(prints_matching("appearance.blur"), 1)
    end)
end)

S.test("appearance without hyprland keys sends no config", function()
    with_home({}, { appearance = '{"radius":12}' }, function()
        require("lib.settings").apply("appearance")
        S.eq(#S.calls.config, 0)
    end)
end)

S.test("cursor env set", function()
    with_home({}, { appearance = '{"cursorTheme":"Bibata","cursorSize":30}' }, function()
        local env = record_env()
        require("lib.settings").apply("appearance")
        S.eq(env.XCURSOR_THEME, "Bibata")
        S.eq(env.XCURSOR_SIZE, "30")
        S.eq(env.HYPRCURSOR_THEME, "Bibata")
        S.eq(env.HYPRCURSOR_SIZE, "30")
    end)
end)

S.test("cursor size defaults to 24, empty theme sets nothing", function()
    with_home({}, { appearance = '{"cursorTheme":"Bibata"}' }, function()
        local env = record_env()
        require("lib.settings").apply("appearance")
        S.eq(env.XCURSOR_SIZE, "24")
    end)
    with_home({}, { appearance = '{"cursorTheme":""}' }, function()
        local env = record_env()
        require("lib.settings").apply("appearance")
        S.eq(next(env), nil)
    end)
end)

S.test("cursor family follows the theme mode", function()
    local function icons(home)
        for _, v in ipairs({ "Atol-Dark", "Atol-Light" }) do
            local dir = home .. "/.local/share/icons/" .. v
            os.execute("mkdir -p " .. dir)
            assert(io.open(dir .. "/index.theme", "w")):close()
        end
    end
    with_home({ theme = '{"mode":"dark"}' }, { appearance = '{"cursorTheme":"Atol"}', theme = '{"mode":"light"}' }, function(home)
        icons(home)
        local env = record_env()
        require("lib.settings").apply("appearance")
        S.eq(env.XCURSOR_THEME, "Atol-Light")
        S.eq(env.HYPRCURSOR_THEME, "Atol-Light")
    end)
    with_home({ theme = '{"mode":"dark"}' }, { appearance = '{"cursorTheme":"Atol"}' }, function(home)
        icons(home)
        local env = record_env()
        require("lib.settings").apply("appearance")
        S.eq(env.XCURSOR_THEME, "Atol-Dark")
    end)
end)

S.test("bibata pairs follow the theme mode", function()
    local function icons(home)
        for _, v in ipairs({ "Bibata-Modern-Classic", "Bibata-Modern-Ice", "Bibata-Modern-Classic-Right", "Bibata-Modern-Ice-Right" }) do
            local dir = home .. "/.local/share/icons/" .. v
            os.execute("mkdir -p " .. dir)
            assert(io.open(dir .. "/index.theme", "w")):close()
        end
    end
    with_home({ theme = '{"mode":"dark"}' }, { appearance = '{"cursorTheme":"Bibata-Modern"}', theme = '{"mode":"light"}' }, function(home)
        icons(home)
        local env = record_env()
        require("lib.settings").apply("appearance")
        S.eq(env.XCURSOR_THEME, "Bibata-Modern-Ice")
    end)
    with_home({ theme = '{"mode":"dark"}' }, { appearance = '{"cursorTheme":"Bibata-Modern-Right"}' }, function(home)
        icons(home)
        local env = record_env()
        require("lib.settings").apply("appearance")
        S.eq(env.XCURSOR_THEME, "Bibata-Modern-Classic-Right")
    end)
    with_home({ theme = '{"mode":"dark"}' }, { appearance = '{"cursorTheme":"Bibata-Modern-Amber"}' }, function(home)
        icons(home)
        local env = record_env()
        require("lib.settings").apply("appearance")
        S.eq(env.XCURSOR_THEME, "Bibata-Modern-Amber")
    end)
end)

S.test("proxy manual sets both cases", function()
    with_home({}, { network = '{"proxy":{"mode":"manual","http":"h:1","https":"","socks":"s:2","ignore":["localhost","::1"]}}' }, function()
        local env = record_env()
        require("lib.settings").apply("network")
        S.eq(env.http_proxy, "http://h:1")
        S.eq(env.HTTP_PROXY, "http://h:1")
        S.eq(env.https_proxy, nil)
        S.eq(env.all_proxy, "socks5://s:2")
        S.eq(env.ALL_PROXY, "socks5://s:2")
        S.eq(env.no_proxy, "localhost,::1")
    end)
end)

S.test("proxy mode none sets nothing", function()
    with_home({}, { network = '{"proxy":{"mode":"none","http":"h:1"}}' }, function()
        local env = record_env()
        require("lib.settings").apply("network")
        S.eq(next(env), nil)
        S.eq(#S.calls.config, 0)
    end)
end)

S.test("preview applies only given keys", function()
    with_home({ hyprland = REPO_HYPR }, nil, function()
        require("lib.settings").preview("hyprland", { decoration = { rounding = 4 } })
        local c = only_config()
        S.eq(c.decoration.rounding, 4)
        S.eq(c.general, nil)
        S.eq(c.decoration.blur, nil)
    end)
end)

S.test("preview type-checks against defaults", function()
    with_home({ hyprland = REPO_HYPR }, nil, function()
        require("lib.settings").preview("hyprland", { decoration = { rounding = "4" } })
        S.eq(#S.calls.config, 0)
        S.eq(prints_matching("decoration.rounding"), 1)
    end)
end)

S.test("preview appearance maps blur and shadows", function()
    with_home({}, nil, function()
        require("lib.settings").preview("appearance", { blur = 3, shadows = true })
        local c = only_config()
        S.eq(c.decoration.blur.size, 3)
        S.eq(c.decoration.shadow.enabled, true)
    end)
end)

S.test("apply of an unknown domain is a no-op", function()
    with_home({}, nil, function()
        S.eq(require("lib.settings").apply("weather"), true)
        S.eq(#S.calls.config, 0)
    end)
end)

S.test("false defaults are applied, not reported unknown", function()
    with_home({ hyprland = REPO_HYPR }, { hyprland = '{"decoration":{"blur":{"ignore_opacity":true}}}' }, function()
        require("lib.settings").apply("hyprland")
        local c = only_config()
        S.eq(c.general.allow_tearing, false)
        S.eq(c.decoration.blur.ignore_opacity, true)
        S.eq(#S.calls.print, 0)
    end)
    S.calls.config = {}
    with_home({ hyprland = REPO_HYPR }, nil, function()
        require("lib.settings").apply("hyprland")
        S.eq(only_config().decoration.blur.ignore_opacity, false)
        S.eq(#S.calls.print, 0)
    end)
end)

S.test("appearance owns blur and shadow: not in hyprland defaults", function()
    local h = assert(require("lib.json").read("rice/.config/rice/defaults/hyprland.json"))
    S.eq(h.decoration.blur.enabled, nil)
    S.eq(h.decoration.blur.size, nil)
    S.eq(h.decoration.shadow.enabled, nil)
    S.eq(h.decoration.blur.passes, 3, "the rest of blur stays")
end)

S.test("blur size in the hyprland user file is reported, appearance wins", function()
    with_home({ hyprland = REPO_HYPR }, { hyprland = '{"decoration":{"blur":{"size":10}}}', appearance = '{"blur":6}' }, function()
        local s = require("lib.settings")
        s.apply("hyprland")
        s.apply("appearance")
        S.eq(S.calls.config[1].decoration.blur.size, nil)
        S.eq(S.calls.config[2].decoration.blur.size, 6)
        S.eq(prints_matching("decoration.blur.size"), 1)
    end)
end)

-- ---- Hyprland keys that are not Hyprland options ----

local function animation(leaf)
    for i = #S.calls.animation, 1, -1 do
        local a = S.calls.animation[i]
        if a.leaf == leaf then return a end
    end
end

S.test("animations.speed is not sent to hl.config", function()
    with_home({ hyprland = REPO_HYPR }, { hyprland = '{"animations":{"speed":2}}' }, function()
        require("lib.settings").apply("hyprland")
        local c = only_config()
        S.eq(c.animations.enabled, true)
        S.eq(c.animations.speed, nil)
        S.eq(prints_matching("unknown option"), 0)
    end)
end)

S.test("animations.speed scales every leaf", function()
    with_home({ hyprland = REPO_HYPR }, nil, function()
        local base = {}
        require("lib.settings").apply("hyprland")
        for _, a in ipairs(S.calls.animation) do base[a.leaf] = a.speed end
        S.calls.config = {}
        S.calls.animation = {}
        require("lib.settings").preview("hyprland", { animations = { speed = 2 } })
        S.eq(#S.calls.config, 0)
        S.ok(next(base) ~= nil, "leaves defined")
        for leaf, speed in pairs(base) do
            S.eq(animation(leaf).speed, speed / 2, leaf)
        end
    end)
end)

S.test("animations.speed is clamped and type-checked", function()
    with_home({ hyprland = REPO_HYPR }, nil, function()
        -- Leaves are loaded at startup; a preview only changes the multiplier.
        require("lib.settings").apply("hyprland")
        S.calls.animation = {}
        S.calls.print = {}
        require("lib.settings").preview("hyprland", { animations = { speed = "2" } })
        S.eq(#S.calls.animation, 0)
        S.eq(prints_matching("animations.speed"), 1)
        require("lib.settings").preview("hyprland", { animations = { speed = 100 } })
        S.ok(#S.calls.animation > 0, "applied")
        S.ok(animation("windows").speed >= 4 / 4 - 1e-9, "clamped to 4x")
    end)
end)

S.test("curves and leaves come from the store, not hl.config", function()
    with_home({ hyprland = REPO_HYPR }, nil, function()
        require("lib.settings").apply("hyprland")
        local c = only_config()
        S.eq(c.animations.curves, nil, "curves")
        S.eq(c.animations.leaves, nil, "leaves")
        S.eq(prints_matching("unknown option"), 0)
        S.ok(#S.calls.curve >= 1, "curves defined")
        S.eq(animation("windowsOut").style, "popin 96%")
        S.eq(animation("windowsOut").bezier, "outCubic")
        -- Parents before children: "windows" is set before "windowsIn".
        local order = {}
        for i, a in ipairs(S.calls.animation) do order[a.leaf] = order[a.leaf] or i end
        S.ok(order.windows < order.windowsIn, "parent first")
    end)
end)

S.test("bad curve and leaf are skipped, others apply", function()
    with_home({ hyprland = REPO_HYPR }, nil, function()
        require("lib.settings").preview("hyprland", { animations = {
            curves = { bad = { 1, 2 }, good = { 0, 0, 1, 1 } },
            leaves = { { leaf = "fade" }, { leaf = "border", speed = 2, bezier = "good" } },
        } })
        S.eq(prints_matching("curve bad"), 1)
        S.eq(prints_matching("leaves%[1%]"), 1)
        S.eq(animation("border").speed, 2)
        S.eq(animation("fade"), nil)
    end)
end)

S.done()
