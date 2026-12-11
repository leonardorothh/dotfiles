-- Run from the repo root: lua tests/hypr/workspaces_spec.lua
-- Per-monitor workspaces against a small fake compositor: workspaces live on a
-- monitor, a monitor shows one, and the dispatchers move them around.
package.path = "tests/hypr/?.lua;" .. package.path
local S = require("stub")

local tmp = os.tmpname()
os.remove(tmp)
local real_getenv = os.getenv

local world

local function monitor(id, name, description)
    local m = { id = id, name = name, description = description }
    function m:set_workspace(arg)
        self.active_workspace = world.workspaces[tonumber(arg.workspace)]
    end
    return m
end

local function create(id, on)
    local ws = { id = id, name = tostring(id), monitor = on, windows = 0 }
    world.workspaces[id] = ws
    return ws
end

local function find(name)
    for _, m in ipairs(world.monitors) do
        if m.name == name then return m end
    end
end

local function dispatch(d)
    local a = d.arg or {}
    if d.dsp == "focus" then
        if a.monitor then world.focused = find(a.monitor) end
        if a.workspace then
            local id = tonumber(a.workspace)
            local ws = world.workspaces[id] or create(id, world.focused)
            world.focused = ws.monitor
            ws.monitor.active_workspace = ws
        end
    elseif d.dsp == "workspace.move" then
        local ws = a.workspace and world.workspaces[tonumber(a.workspace)] or world.focused.active_workspace
        ws.monitor = find(a.monitor)
    elseif d.dsp == "workspace.change_id" then
        local ws = world.workspaces[tonumber(a.workspace)]
        world.workspaces[ws.id] = nil
        ws.id, ws.name = a.id, tostring(a.id)
        world.workspaces[a.id] = ws
    end
end

local function setup(...)
    S.per_monitor(true)
    os.getenv = function(k)
        if k == "XDG_STATE_HOME" then return tmp end
        return real_getenv(k)
    end
    os.execute("rm -rf '" .. tmp .. "'")
    world = { monitors = { ... }, workspaces = {}, focused = nil }
    for i, m in ipairs(world.monitors) do
        local ws = create(i, m)
        m.active_workspace = ws
    end
    world.focused = world.monitors[1]
    hl.get_monitors = function() return world.monitors end
    hl.get_active_monitor = function() return world.focused end
    hl.get_active_window = function() return nil end
    hl.get_active_workspace = function() return world.focused.active_workspace end
    hl.get_window = function() return nil end
    hl.get_workspace = function(id) return world.workspaces[id] end
    hl.get_workspaces = function()
        local list = {}
        for _, ws in pairs(world.workspaces) do list[#list + 1] = ws end
        return list
    end
    hl.get_monitor = function(sel)
        if sel == "r" then return world.monitors[2] end
        return find(sel)
    end
    hl.dispatch = dispatch
    return require("lib.workspaces")
end

local LAPTOP = { 0, "eDP-1", "Lenovo 0x9050" }
local TV = { 1, "HDMI-A-1", "Acme TV" }

S.test("one monitor: slots are the plain ids", function()
    local W = setup(monitor(table.unpack(LAPTOP)))
    W.focus(3)()
    S.eq(world.focused.active_workspace.id, 3)
end)

S.test("disabled: plain dispatchers", function()
    local W = setup(monitor(table.unpack(LAPTOP)))
    S.per_monitor(false)
    S.eq(W.focus(3).dsp, "focus")
    S.eq(W.move_window(3).dsp, "window.move")
end)

S.test("the second monitor owns 11-20", function()
    local W = setup(monitor(table.unpack(LAPTOP)), monitor(table.unpack(TV)))
    W.reconcile("HDMI-A-1")
    S.eq(world.monitors[1].active_workspace.id, 1, "laptop")
    S.eq(world.monitors[2].active_workspace.id, 11, "tv")
    world.focused = world.monitors[2]
    W.focus(2)()
    S.eq(world.monitors[2].active_workspace.id, 12, "tv slot 2")
    S.eq(world.monitors[1].active_workspace.id, 1, "laptop untouched")
end)

S.test("unplug keeps the windows, replug takes them back", function()
    local laptop, tv = monitor(table.unpack(LAPTOP)), monitor(table.unpack(TV))
    local W = setup(laptop, tv)
    W.reconcile("HDMI-A-1")
    -- Hyprland drops the empty workspace the TV started on.
    world.workspaces[2] = nil
    world.workspaces[11].windows = 1
    -- Hyprland moves the unplugged monitor's workspaces to the other one.
    world.monitors = { laptop }
    for _, ws in pairs(world.workspaces) do ws.monitor = laptop end
    world.focused = laptop
    W.reconcile(nil, "HDMI-A-1")
    S.ok(world.workspaces[2] and world.workspaces[2].windows == 1, "joined the laptop's block after its own")
    world.monitors = { laptop, tv }
    tv.active_workspace = create(2 + 10, tv)
    tv.active_workspace.windows = 0
    world.workspaces[12] = nil
    W.reconcile("HDMI-A-1")
    S.ok(world.workspaces[11] and world.workspaces[11].windows == 1, "back under its old number")
    S.eq(world.workspaces[11].monitor.name, "HDMI-A-1")
end)

S.test("a monitor keeps its block when it comes back on another port", function()
    local laptop = monitor(table.unpack(LAPTOP))
    local W = setup(laptop, monitor(table.unpack(TV)))
    W.reconcile("HDMI-A-1")
    local moved = monitor(5, "DP-2", "Acme TV")
    world.monitors = { laptop, moved }
    S.eq(W.workspace_id(moved, 1), 11)
end)

S.test("moving a workspace to the other monitor renumbers it there", function()
    local W = setup(monitor(table.unpack(LAPTOP)), monitor(table.unpack(TV)))
    W.reconcile("HDMI-A-1")
    world.focused = world.monitors[1]
    W.focus(4)()
    world.workspaces[4].windows = 1
    W.move_to_monitor("r")()
    local ws = world.focused.active_workspace
    S.eq(world.focused.name, "HDMI-A-1", "follows")
    S.eq(ws.id, 14, "same number on the other monitor")
    S.eq(ws.windows, 1)
end)

os.execute("rm -rf '" .. tmp .. "'")
S.done()
