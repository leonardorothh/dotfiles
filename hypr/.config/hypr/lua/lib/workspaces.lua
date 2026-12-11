-- ~/.config/hypr/lua/lib/workspaces.lua
-- Per-monitor workspaces: every monitor has its own workspaces 1-10.
-- Adapted from Omarchy (default/hypr/monitor-workspaces.lua, MIT license,
-- (c) David Heinemeier Hansson).
--
-- Hyprland numbers workspaces globally, so each monitor owns a block of ten:
-- the laptop panel 1-10, the next monitor 11-20, and so on. SUPER + 3 goes to
-- the third workspace of the focused monitor's block, and the shell labels
-- each monitor's workspaces 1-10. With a single monitor nothing changes.
--
-- A block belongs to the physical monitor (make, model and serial): a dock
-- renames its ports between plugs and Hyprland reuses monitor ids. The
-- assignment lives in a state file, so a monitor gets the same block every
-- time it comes back, and the shell reads the same file.
--
-- Hyprland moves an unplugged monitor's workspaces onto another one; the ones
-- with windows join that monitor's block, after its own, and a second state
-- file remembers where each came from so that it goes back, under its old
-- number, when that monitor returns.
--
-- Off with `displays.perMonitorWorkspaces = false` (Settings > Displays):
-- the binds are then Hyprland's plain global workspaces.

local settings = require("lib.settings")

local SLOTS = 10
local M = { slots = SLOTS }

local function state_dir()
    local base = os.getenv("XDG_STATE_HOME")
    if not base or base == "" then base = (os.getenv("HOME") or "") .. "/.local/state" end
    return base .. "/atol/monitors"
end

function M.enabled()
    return settings.get("displays.perMonitorWorkspaces") == true
end

-- Identity -> block, kept across sessions.
local blocks = {}
-- Connector -> identity of the monitors plugged in now.
local current = {}
local written = nil
-- Workspace id -> { id, identity }: where a workspace that joined another
-- monitor's block came from.
local merged = {}
local loaded = false

local function load_state()
    if loaded then return end
    loaded = true
    local file = io.open(state_dir() .. "/workspaces", "r")
    if file then
        for line in file:lines() do
            local block, connector, identity = line:match("^(%d+)\t([^\t]*)\t(.+)$")
            if block then
                blocks[identity] = tonumber(block)
                if connector ~= "" then current[connector] = identity end
            end
        end
        file:close()
    end
    file = io.open(state_dir() .. "/workspaces-merged", "r")
    if file then
        for line in file:lines() do
            local id, original, identity = line:match("^(%d+)\t(%d+)\t(.+)$")
            if id then merged[tonumber(id)] = { id = tonumber(original), identity = identity } end
        end
        file:close()
    end
end

-- Whole file, through a temporary one: the shell watches it.
local function write_state(name, content)
    local dir = state_dir()
    local path = dir .. "/" .. name
    local file = io.open(path .. ".tmp", "w")
    if not file then
        os.execute("mkdir -p '" .. dir:gsub("'", "'\\''") .. "'")
        file = io.open(path .. ".tmp", "w")
    end
    if not file then return end
    file:write(content)
    file:close()
    os.rename(path .. ".tmp", path)
end

local function save_merged()
    local ids = {}
    for id in pairs(merged) do ids[#ids + 1] = id end
    table.sort(ids)
    local lines = {}
    for _, id in ipairs(ids) do
        lines[#lines + 1] = id .. "\t" .. merged[id].id .. "\t" .. merged[id].identity .. "\n"
    end
    write_state("workspaces-merged", table.concat(lines))
end

-- One line per monitor ever seen: block, connector while plugged in, identity.
local function save(monitors, identities)
    local connector = {}
    for _, monitor in ipairs(monitors) do connector[identities[monitor.name]] = monitor.name end
    local rows = {}
    for identity, block in pairs(blocks) do
        rows[#rows + 1] = { block = block, line = block .. "\t" .. (connector[identity] or "") .. "\t" .. identity }
    end
    table.sort(rows, function(a, b) return a.block < b.block end)
    local lines = {}
    for _, row in ipairs(rows) do lines[#lines + 1] = row.line end
    local content = table.concat(lines, "\n") .. "\n"
    if content == written then return end
    write_state("workspaces", content)
    written = content
end

local function internal(monitor)
    return monitor.name:match("^eDP") or monitor.name:match("^LVDS") or monitor.name:match("^DSI")
end

-- The monitors that show workspaces of their own (not mirrors). `gone` names
-- one Hyprland still lists while it reports its removal.
local function connected(gone)
    local monitors = {}
    for _, monitor in ipairs(hl.get_monitors()) do
        if not monitor.is_mirror and monitor.name ~= gone then monitors[#monitors + 1] = monitor end
    end
    -- The laptop panel claims the first block: it keeps 1-10 whatever is
    -- plugged in.
    table.sort(monitors, function(a, b)
        if (internal(a) ~= nil) ~= (internal(b) ~= nil) then return internal(a) ~= nil end
        return a.id < b.id
    end)
    return monitors
end

-- Description (make, model, serial). Two monitors that report the same are
-- told apart by connector order when first seen.
local function identities_of(monitors)
    local identities, taken = {}, {}
    local function described(monitor)
        local description = monitor.description or ""
        return description ~= "" and description or monitor.name
    end
    for _, monitor in ipairs(monitors) do
        local identity = current[monitor.name]
        if identity and not taken[identity] and identity:gsub(" #%d+$", "") == described(monitor) then
            identities[monitor.name] = identity
            taken[identity] = true
        end
    end
    local ordered = {}
    for _, monitor in ipairs(monitors) do ordered[#ordered + 1] = monitor end
    table.sort(ordered, function(a, b) return a.name < b.name end)
    for _, monitor in ipairs(ordered) do
        if not identities[monitor.name] then
            local identity = described(monitor)
            local count = 1
            while taken[identity] do
                count = count + 1
                identity = described(monitor) .. " #" .. count
            end
            identities[monitor.name] = identity
            taken[identity] = true
        end
    end
    current = identities
    return identities
end

local function free_block()
    local taken = {}
    for _, block in pairs(blocks) do taken[block] = true end
    local block = 0
    while taken[block] do block = block + 1 end
    return block
end

-- Block of each connected monitor, keyed by connector.
local function assign(monitors)
    load_state()
    local identities = identities_of(monitors)
    local by_connector = {}
    for _, monitor in ipairs(monitors) do
        local identity = identities[monitor.name]
        if not blocks[identity] then blocks[identity] = free_block() end
        by_connector[monitor.name] = blocks[identity]
    end
    save(monitors, identities)
    return by_connector, identities
end

local function block_of(id)
    return (id - 1) // SLOTS
end

local function identity_of_block(block)
    for identity, owned in pairs(blocks) do
        if owned == block then return identity end
    end
end

-- Give a workspace another id, carrying where it came from with it.
local function renumber(workspace, id)
    local old = workspace.id
    hl.dispatch(hl.dsp.workspace.change_id({ workspace = tostring(old), id = id }))
    if merged[old] or merged[id] then
        merged[id] = merged[old]
        merged[old] = nil
        save_merged()
    end
end

local function owner(id, monitors, by_connector)
    if id < 1 then return nil end
    for _, monitor in ipairs(monitors) do
        if by_connector[monitor.name] == block_of(id) then return monitor end
    end
end

local function regular(workspace)
    return workspace and not workspace.special and workspace.id > 0
end

-- The workspace id of a slot on a monitor.
function M.workspace_id(monitor, slot)
    local by_connector = assign(connected())
    return (by_connector[monitor.name] or 0) * SLOTS + slot
end

-- What a monitor falls back to when what it shows is not its own: the lowest
-- of its own already on it, or its first.
local function home(monitor, block)
    local best
    for _, workspace in ipairs(hl.get_workspaces()) do
        if regular(workspace) and block_of(workspace.id) == block and workspace.monitor
            and workspace.monitor.name == monitor.name and (not best or workspace.id < best) then
            best = workspace.id
        end
    end
    return best or block * SLOTS + 1
end

-- Show a workspace on a monitor, bringing it over or creating it there.
-- Moving (rather than focusing) avoids swapping the two monitors' views.
local function show(monitor, id)
    local workspace = hl.get_workspace(id)
    if workspace and workspace.monitor and workspace.monitor.name ~= monitor.name then
        hl.dispatch(hl.dsp.workspace.move({ workspace = tostring(id), monitor = monitor.name }))
        workspace = hl.get_workspace(id)
    end
    if workspace then
        monitor:set_workspace({ workspace = workspace.name })
    else
        hl.dispatch(hl.dsp.focus({ monitor = monitor.name }))
        hl.dispatch(hl.dsp.focus({ workspace = tostring(id) }))
    end
end

-- Moving a monitor's visible workspace away leaves Hyprland to fill the gap
-- with any workspace: put the monitor back on one of its own.
local function settle(monitor, monitors, by_connector)
    local block = by_connector[monitor.name]
    local active = monitor.active_workspace
    if block and regular(active) and block_of(active.id) ~= block and owner(active.id, monitors, by_connector) then
        show(monitor, home(monitor, block))
    end
end

-- Bring a workspace of this monitor's block back from wherever an unplug
-- left it.
local function reclaim(monitor, id)
    local workspace = hl.get_workspace(id)
    if not workspace or (workspace.monitor and workspace.monitor.name == monitor.name) then return end
    local away = workspace.monitor
    hl.dispatch(hl.dsp.workspace.move({ workspace = tostring(id), monitor = monitor.name }))
    if away then
        local monitors = connected()
        settle(away, monitors, assign(monitors))
    end
end

-- Renumber a workspace into a block, keeping its slot when free. False when
-- all ten are taken.
local function adopt(workspace, block)
    local candidates = { block * SLOTS + (workspace.id - 1) % SLOTS + 1 }
    for slot = 1, SLOTS do candidates[#candidates + 1] = block * SLOTS + slot end
    for _, id in ipairs(candidates) do
        if not hl.get_workspace(id) then
            renumber(workspace, id)
            return true
        end
    end
    return false
end

-- First free id after the highest of a block in use, or any free one in it.
local function append_slot(block)
    local highest = block * SLOTS
    for _, workspace in ipairs(hl.get_workspaces()) do
        if regular(workspace) and block_of(workspace.id) == block and workspace.id > highest then
            highest = workspace.id
        end
    end
    if highest < block * SLOTS + SLOTS then return highest + 1 end
    for id = block * SLOTS + 1, block * SLOTS + SLOTS do
        if not hl.get_workspace(id) then return id end
    end
end

-- SUPER + n. A function when per-monitor, so Hyprland runs it at press time.
function M.focus(slot)
    if not M.enabled() then return hl.dsp.focus({ workspace = slot }) end
    return function()
        local monitor = hl.get_active_monitor()
        if not monitor then return end
        local id = M.workspace_id(monitor, slot)
        reclaim(monitor, id)
        hl.dispatch(hl.dsp.focus({ workspace = tostring(id) }))
    end
end

-- SUPER + SHIFT + n: the active window goes there, and focus follows.
function M.move_window(slot)
    if not M.enabled() then return hl.dsp.window.move({ workspace = slot }) end
    return function()
        local window = hl.get_active_window()
        local monitor = hl.get_active_monitor()
        if not window or not monitor then return end
        local id = M.workspace_id(monitor, slot)
        reclaim(monitor, id)
        hl.dispatch(hl.dsp.window.move({ workspace = tostring(id), window = "address:" .. window.address }))
    end
end

-- The active workspace to the monitor in a direction ("l", "r", "u", "d"),
-- where it joins that monitor's block.
function M.move_to_monitor(direction)
    return function()
        local target = hl.get_monitor(direction)
        -- A move toward no monitor would show an error on screen.
        if not target then return end
        if not M.enabled() then
            hl.dispatch(hl.dsp.workspace.move({ monitor = target.name }))
            return
        end
        local workspace = hl.get_active_workspace()
        if not regular(workspace) then return end
        local id = workspace.id
        local from = hl.get_active_monitor()
        hl.dispatch(hl.dsp.workspace.move({ monitor = target.name }))
        local moved = hl.get_workspace(id)
        if not moved or not moved.monitor or (from and moved.monitor.name == from.name) then return end
        -- Moved by hand: it belongs where it was put.
        if merged[id] then
            merged[id] = nil
            save_merged()
        end
        local monitors = connected()
        local by_connector = assign(monitors)
        local block = by_connector[moved.monitor.name]
        if block and block_of(id) ~= block then adopt(moved, block) end
        if from then settle(from, monitors, by_connector) end
        hl.dispatch(hl.dsp.focus({ workspace = tostring(moved.id) }))
    end
end

-- Put every workspace of a plugged-in monitor back on it, and every monitor on
-- a workspace of its own. `added` names a monitor that just arrived, `gone`
-- one being removed.
function M.reconcile(added, gone)
    local monitors = connected(gone)
    if #monitors == 0 then return end

    local by_connector, identities = assign(monitors)
    local focused_window = hl.get_active_window()
    local focused_monitor = hl.get_active_monitor()
    local focused_name = focused_monitor and focused_monitor.name
    local changed = false

    local function own_views()
        for _, monitor in ipairs(monitors) do
            local block = by_connector[monitor.name]
            local active = monitor.active_workspace
            local own = regular(active) and block_of(active.id) == block
            -- A workspace of an unplugged monitor stays in view where it was
            -- put, unless this monitor has only just arrived on it.
            local guest = regular(active) and not owner(active.id, monitors, by_connector)
                and monitor.name ~= added and (active.windows or 0) > 0
            if not own and not guest then
                show(monitor, home(monitor, block))
                changed = true
            end
        end
    end

    -- A workspace away from its plugged-in owner goes home when a monitor
    -- arrives; otherwise it joins the block of the monitor it is on, so that
    -- windows do not jump screens.
    local function place()
        for _, workspace in ipairs(hl.get_workspaces()) do
            if regular(workspace) and workspace.monitor and (workspace.windows or 0) > 0 then
                local home_monitor = owner(workspace.id, monitors, by_connector)
                if home_monitor and home_monitor.name ~= workspace.monitor.name then
                    local here = by_connector[workspace.monitor.name]
                    if added or not here or not adopt(workspace, here) then
                        hl.dispatch(hl.dsp.workspace.move({ workspace = tostring(workspace.id), monitor = home_monitor.name }))
                    end
                    changed = true
                end
            end
        end
    end

    -- Workspaces that waited on another monitor go back to theirs.
    local function restore()
        local ids = {}
        for id in pairs(merged) do ids[#ids + 1] = id end
        table.sort(ids)
        for _, id in ipairs(ids) do
            local origin = merged[id]
            local monitor
            for _, candidate in ipairs(monitors) do
                if identities[candidate.name] == origin.identity then monitor = candidate end
            end
            if monitor then
                merged[id] = nil
                save_merged()
                local workspace = hl.get_workspace(id)
                if regular(workspace) then
                    if not workspace.monitor or workspace.monitor.name ~= monitor.name then
                        hl.dispatch(hl.dsp.workspace.move({ workspace = tostring(id), monitor = monitor.name }))
                    end
                    if block_of(origin.id) == by_connector[monitor.name] and not hl.get_workspace(origin.id) then
                        renumber(workspace, origin.id)
                    elseif block_of(id) ~= by_connector[monitor.name] then
                        adopt(workspace, by_connector[monitor.name])
                    end
                    changed = true
                end
            end
        end
    end

    -- Workspaces of an unplugged monitor join the block of the one they are
    -- on, and remember where they came from.
    local function merge()
        local guests = {}
        for _, workspace in ipairs(hl.get_workspaces()) do
            if regular(workspace) and workspace.monitor and (workspace.windows or 0) > 0
                and not owner(workspace.id, monitors, by_connector) and by_connector[workspace.monitor.name] then
                guests[#guests + 1] = workspace
            end
        end
        table.sort(guests, function(a, b) return a.id < b.id end)
        for _, workspace in ipairs(guests) do
            local old = workspace.id
            local id = append_slot(by_connector[workspace.monitor.name])
            if id then
                local origin = merged[old]
                local identity = identity_of_block(block_of(old))
                if not origin and identity then merged[old] = { id = old, identity = identity } end
                renumber(workspace, id)
                save_merged()
                changed = true
            end
        end
    end

    restore()
    -- A new monitor's view first, so the number Hyprland gave it is left empty
    -- and goes away.
    if added then own_views() end
    place()
    merge()
    own_views()

    if changed then
        if focused_window and hl.get_window("address:" .. focused_window.address) then
            hl.dispatch(hl.dsp.focus({ window = "address:" .. focused_window.address }))
        elseif focused_name and focused_name ~= gone and hl.get_monitor(focused_name) then
            hl.dispatch(hl.dsp.focus({ monitor = focused_name }))
        end
    end
end

-- Event hooks. A reload builds a new Lua state, so they are registered once.
function M.setup()
    if not M.enabled() then return end
    load_state()
    hl.on("hyprland.start", function()
        -- Windows do not outlive a session, and neither do their workspaces.
        merged = {}
        save_merged()
        M.reconcile()
    end)
    hl.on("workspace.created", function(workspace)
        if workspace and merged[workspace.id] then
            merged[workspace.id] = nil
            save_merged()
        end
    end)
    hl.on("config.reloaded", function() M.reconcile() end)
    hl.on("monitor.added", function(monitor) M.reconcile(monitor and monitor.name) end)
    -- The removal is reported from inside the monitor's teardown, where moving
    -- workspaces can crash Hyprland: reconcile after it returns.
    hl.on("monitor.removed", function(monitor)
        local name = monitor and monitor.name
        hl.timer(function() M.reconcile(nil, name) end, { type = "oneshot", timeout = 1 })
    end)
end

return M
