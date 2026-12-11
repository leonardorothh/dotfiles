-- ~/.config/hypr/lua/lib/displays.lua
-- Display profiles (Settings > Displays) -> hl.monitor / hl.workspace_rule.
-- The shell (services/Displays.qml) owns the profiles in the settings
-- domain `displays`: one profile per set of connected screens, keyed by
-- their identities (EDID description, or the port when it is empty).
-- A profile is { primary = <identity>, outputs = { [identity] = { enabled,
-- mode, x, y, scale, transform, mirror, vrr, hdr } } }.
--
-- At load the last applied profile is re-applied with `desc:` selectors,
-- without `disabled` and `mirror` (they depend on the other screens being
-- there; a profile for a set that is gone must never leave the laptop dark).
-- The shell applies the full profile for the real set after start and on
-- every hotplug, through apply_file. The guard rules repeat those of
-- services/DisplayLogic.js.

local settings = require("lib.settings")
local json = require("lib.json")

local M = {}

local function internal(port)
    return port:match("^eDP") or port:match("^LVDS") or port:match("^DSI")
end

local function sorted_keys(t)
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys)
    return keys
end

-- Rules for `profile` on the outputs of `by_identity` ({ identity = selector }).
-- `safe`: load time, leave out disabled and mirror.
function M.specs(profile, by_identity, safe)
    local outs = {}
    for id, e in pairs(type(profile) == "table" and type(profile.outputs) == "table" and profile.outputs or {}) do
        if by_identity[id] and type(e) == "table" then
            outs[id] = {}
            for k, v in pairs(e) do outs[id][k] = v end
        end
    end
    local ids = sorted_keys(outs)
    for _, id in ipairs(ids) do
        local e = outs[id]
        local src = e.mirror ~= nil and e.mirror ~= "" and outs[e.mirror] or nil
        if e.mirror ~= "" and (e.mirror == id or not src or src.enabled == false or (src.mirror or "") ~= "") then
            e.mirror = ""
        end
    end
    local any = false
    for _, id in ipairs(ids) do
        if outs[id].enabled ~= false then any = true end
    end
    if not any and #ids > 0 then
        local pick = ids[1]
        for _, id in ipairs(ids) do
            if internal(by_identity[id]) then pick = id break end
        end
        outs[pick].enabled = true
        outs[pick].mirror = ""
    end
    local out = { monitors = {} }
    for _, id in ipairs(ids) do
        local e = outs[id]
        local sel = by_identity[id]
        if e.enabled == false and not safe then
            out.monitors[#out.monitors + 1] = { output = sel, disabled = true }
        else
            local m = {
                output = sel,
                mode = type(e.mode) == "string" and e.mode or "preferred",
                position = math.floor(tonumber(e.x) or 0) .. "x" .. math.floor(tonumber(e.y) or 0),
                scale = tonumber(e.scale) or 1,
                transform = math.floor(tonumber(e.transform) or 0),
                vrr = e.vrr == true and 1 or 0,
                cm = e.hdr == true and "hdr" or "srgb",
            }
            if e.hdr == true then m.bitdepth = 10 end
            if not safe then
                m.disabled = false
                if e.mirror ~= nil and e.mirror ~= "" then m.mirror = by_identity[e.mirror] end
            end
            out.monitors[#out.monitors + 1] = m
        end
    end
    local primary = type(profile) == "table" and profile.primary
    -- With workspaces per monitor each screen has its own 1-10, and workspace
    -- 1 is not the primary's.
    if not safe and settings.get("displays.perMonitorWorkspaces") ~= true and primary and outs[primary] and outs[primary].enabled ~= false and outs[primary].mirror == "" then
        out.workspace = { workspace = "1", monitor = by_identity[primary], default = true }
    end
    return out
end

local function run(specs)
    for _, m in ipairs(specs.monitors) do hl.monitor(m) end
    if specs.workspace then hl.workspace_rule(specs.workspace) end
end

-- Load time: the active profile, by description.
function M.apply_active()
    local all = settings.load("displays")
    local key = type(all.active) == "string" and all.active or ""
    local profile = type(all.profiles) == "table" and all.profiles[key] or nil
    if key == "" or type(profile) ~= "table" or type(profile.outputs) ~= "table" then return end
    local by = {}
    for id in pairs(profile.outputs) do
        local port = id:match("@([%w%-]+)$")
        if port then
            by[id] = port
        elseif id:match("^[%u]+%-[%w%-]*%d$") and not id:find(" ") then
            -- Identity that is a port name (no EDID description).
            by[id] = id
        else
            by[id] = "desc:" .. id
        end
    end
    run(M.specs(profile, by, true))
end

-- Live: { profile, ports = { identity = port } } written by the shell.
function M.apply_file(path)
    local data, err = json.read(path)
    if type(data) ~= "table" or type(data.ports) ~= "table" then
        return nil, "displays.lua: " .. tostring(path) .. ": " .. tostring(err or "bad file")
    end
    run(M.specs(data.profile, data.ports, false))
    return true
end

return M
