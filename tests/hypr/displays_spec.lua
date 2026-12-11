package.path = "tests/hypr/?.lua;" .. package.path
local S = require("stub")

-- Output entry of a profile (spec shape), with overrides.
local function entry(over)
    local e = { enabled = true, mode = "1366x768@60.06", x = 0, y = 0, scale = 1, transform = 0, mirror = "", vrr = false, hdr = false }
    for k, v in pairs(over or {}) do e[k] = v end
    return e
end

local LAPTOP, TV = "Lenovo Group Limited 0x9050", "Acme TV"
local PORTS = { [LAPTOP] = "eDP-1", [TV] = "HDMI-A-1" }

local function profile(laptop, tv, primary)
    return { primary = primary or LAPTOP, outputs = { [LAPTOP] = entry(laptop), [TV] = entry(tv) } }
end

local function spec_of(specs, output)
    for _, m in ipairs(specs.monitors) do
        if m.output == output then return m end
    end
end

S.test("enabled output gives a full rule", function()
    local D = require("lib.displays")
    local m = spec_of(D.specs(profile(nil, { x = 1366, scale = 1.5, transform = 1, vrr = true }), PORTS), "HDMI-A-1")
    S.eq(m.disabled, false, "disabled")
    S.eq(m.mode, "1366x768@60.06", "mode")
    S.eq(m.position, "1366x0", "position")
    S.eq(m.scale, 1.5, "scale")
    S.eq(m.transform, 1, "transform")
    S.eq(m.vrr, 1, "vrr")
    S.eq(m.cm, "srgb", "cm")
    S.eq(m.bitdepth, nil, "bitdepth")
    S.eq(m.mirror, nil, "mirror")
end)

S.test("mirror points at the source's selector", function()
    local D = require("lib.displays")
    local m = spec_of(D.specs(profile(nil, { mirror = LAPTOP }), PORTS), "HDMI-A-1")
    S.eq(m.mirror, "eDP-1", "mirror")
    S.eq(m.disabled, false, "disabled")
end)

S.test("disabled output gives only the flag", function()
    local D = require("lib.displays")
    local m = spec_of(D.specs(profile({ enabled = false }), PORTS), "eDP-1")
    S.eq(m.disabled, true, "disabled")
    S.eq(m.mode, nil, "no mode")
end)

S.test("never everything disabled, the laptop panel comes back", function()
    local D = require("lib.displays")
    local specs = D.specs(profile({ enabled = false }, { enabled = false }), PORTS)
    S.eq(spec_of(specs, "eDP-1").disabled, false, "panel on")
    S.eq(spec_of(specs, "HDMI-A-1").disabled, true, "tv off")
end)

S.test("mirror loop broken once", function()
    local D = require("lib.displays")
    local specs = D.specs(profile({ mirror = TV }, { mirror = LAPTOP }), PORTS)
    -- Sorted identities: "Acme TV" first, its source mirrors, so it drops.
    S.eq(spec_of(specs, "HDMI-A-1").mirror, nil, "tv")
    S.eq(spec_of(specs, "eDP-1").mirror, "HDMI-A-1", "laptop")
end)

S.test("mirror of itself, a missing or a disabled output dropped", function()
    local D = require("lib.displays")
    S.eq(spec_of(D.specs(profile(nil, { mirror = TV }), PORTS), "HDMI-A-1").mirror, nil, "self")
    S.eq(spec_of(D.specs(profile(nil, { mirror = "Gone" }), PORTS), "HDMI-A-1").mirror, nil, "missing")
    S.eq(spec_of(D.specs(profile({ enabled = false }, { mirror = LAPTOP }), PORTS), "HDMI-A-1").mirror, nil, "disabled")
end)

S.test("hdr on and off", function()
    local D = require("lib.displays")
    local on = spec_of(D.specs(profile(nil, { hdr = true }), PORTS), "HDMI-A-1")
    S.eq(on.cm, "hdr", "cm")
    S.eq(on.bitdepth, 10, "bitdepth")
end)

S.test("per monitor workspaces: the primary takes no workspace rule", function()
    S.per_monitor(true)
    local D = require("lib.displays")
    S.eq(D.specs(profile(nil, nil, TV), PORTS).workspace, nil, "workspace")
end)

S.test("primary holds workspace 1", function()
    S.per_monitor(false)
    local D = require("lib.displays")
    local w = D.specs(profile(nil, nil, TV), PORTS).workspace
    S.eq(w.workspace, "1", "workspace")
    S.eq(w.monitor, "HDMI-A-1", "monitor")
    S.eq(w.default, true, "default")
end)

S.test("outputs not connected are skipped", function()
    local D = require("lib.displays")
    local specs = D.specs(profile(), { [LAPTOP] = "eDP-1" })
    S.eq(#specs.monitors, 1, "one rule")
end)

-- Temp HOME holding displays.json (defaults + user text).
local getenv = os.getenv
local function with_home(user, fn)
    local home = os.tmpname()
    os.remove(home)
    os.execute("mkdir -p " .. home .. "/.config/atol/defaults " .. home .. "/.config/atol/settings")
    os.execute("cp atol/.config/atol/defaults/displays.json " .. home .. "/.config/atol/defaults/")
    if user then
        local f = assert(io.open(home .. "/.config/atol/settings/displays.json", "w"))
        f:write(user)
        f:close()
    end
    os.getenv = function(k) if k == "HOME" then return home end return getenv(k) end
    local ok, err = pcall(fn, home)
    os.getenv = getenv
    os.execute("rm -rf " .. home)
    if not ok then error(err, 0) end
end

S.test("apply_active uses desc: selectors and only safe fields", function()
    with_home([[{"active":"Acme TV|Lenovo Group Limited 0x9050","profiles":{"Acme TV|Lenovo Group Limited 0x9050":{"primary":"Acme TV","outputs":{
        "Lenovo Group Limited 0x9050":{"enabled":false,"mode":"preferred","x":0,"y":0,"scale":1,"transform":0,"mirror":"","vrr":false,"hdr":false},
        "Acme TV":{"enabled":true,"mode":"1920x1080@60.00","x":0,"y":0,"scale":1.25,"transform":0,"mirror":"Lenovo Group Limited 0x9050","vrr":false,"hdr":false}}}}}]], function()
        local D = require("lib.displays")
        D.apply_active()
        S.eq(#S.calls.monitor, 2, "two rules")
        local by = {}
        for _, m in ipairs(S.calls.monitor) do by[m.output] = m end
        local tv = by["desc:Acme TV"]
        S.ok(tv, "tv by description")
        S.eq(tv.scale, 1.25, "scale")
        S.eq(tv.mirror, nil, "no mirror at load")
        local panel = by["desc:Lenovo Group Limited 0x9050"]
        S.eq(panel.disabled, nil, "never disabled at load")
        S.eq(#S.calls.workspace_rule, 0, "no workspace rule at load")
    end)
end)

S.test("apply_active with nothing saved does nothing", function()
    with_home(nil, function()
        require("lib.displays").apply_active()
        S.eq(#S.calls.monitor, 0, "no rules")
    end)
end)

S.test("apply_file applies with live ports", function()
    S.per_monitor(false)
    with_home(nil, function(home)
        local json = require("lib.json")
        local path = home .. "/p.json"
        json.write(path, { profile = profile({ enabled = false }, { x = 0 }, TV), ports = PORTS })
        local ok = require("lib.displays").apply_file(path)
        S.eq(ok, true, "ok")
        S.eq(#S.calls.monitor, 2, "two rules")
        S.eq(S.calls.workspace_rule[1].monitor, "HDMI-A-1", "primary")
        local nok, err = require("lib.displays").apply_file(home .. "/missing.json")
        S.eq(nok, nil, "missing file")
        S.ok(err, "error message")
    end)
end)

S.done()
