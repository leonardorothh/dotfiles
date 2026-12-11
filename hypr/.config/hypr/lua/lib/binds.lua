-- ~/.config/hypr/lua/lib/binds.lua
-- Every keybind goes through this helper so it has a stable id, a readable
-- name and category. The catalog is exported to ~/.cache/rice/binds.json for
-- the shell's Settings window, and the shell changes binds live through
-- `hyprctl eval 'require("lib.binds").rebind(...)'` (same Lua state).
-- Saved overrides and custom binds are applied by config/settings.lua.

local M = {}

local entries = {}  -- id -> { id, name, category, keys, dispatcher, opts, action, editable, group, current }
local order = {}    -- ids in declaration order
local custom = {}   -- id -> { keys, dispatcher, name } of a bound custom entry

local MODS = { "SUPER", "CTRL", "ALT", "SHIFT" }
local MOD_ALIAS = { SUPER = "SUPER", WIN = "SUPER", LOGO = "SUPER", MOD4 = "SUPER",
    CTRL = "CTRL", CONTROL = "CTRL", ALT = "ALT", MOD1 = "ALT", SHIFT = "SHIFT" }

local function with_description(opts, name)
    local o = {}
    for k, v in pairs(opts or {}) do o[k] = v end
    o.description = name
    return o
end

-- "shift+SUPER + c" -> "SUPER + SHIFT + c"
function M.normalize(keys)
    local mods, key = {}, nil
    for raw in tostring(keys):gmatch("[^+]+") do
        local part = raw:match("^%s*(.-)%s*$")
        local mod = MOD_ALIAS[part:upper()]
        if mod then
            mods[mod] = true
        elseif part ~= "" then
            key = part
        end
    end
    local out = {}
    for _, m in ipairs(MODS) do
        if mods[m] then out[#out + 1] = m end
    end
    if key then out[#out + 1] = key end
    return table.concat(out, " + ")
end

function M.bind(id, name, category, keys, dispatcher, opts, meta)
    meta = meta or {}
    local e = {
        id = id, name = name, category = category, keys = keys,
        dispatcher = dispatcher, opts = opts,
        action = meta.action or "",
        editable = meta.editable ~= false,
        group = meta.group,
        current = keys,
    }
    if not entries[id] then order[#order + 1] = id end
    entries[id] = e
    hl.bind(keys, dispatcher, with_description(opts, name))
end

-- Catalog-only entry standing for a set of binds (the workspace loops).
function M.group(id, name, category, keys, action)
    if not entries[id] then order[#order + 1] = id end
    entries[id] = { id = id, name = name, category = category, keys = keys,
        action = action or "", editable = false, isGroup = true }
end

function M.current_keys(id)
    local e = entries[id]
    if e then return e.current end
    return custom[id] and custom[id].keys
end

-- hl.unbind removes every bind on the keys: bind back the other tracked
-- entries that still use them (a conflict the user chose to keep).
local function unbind_keys(keys, except)
    hl.unbind(keys)
    local n = M.normalize(keys):lower()
    for _, id in ipairs(order) do
        local e = entries[id]
        if id ~= except and not e.isGroup and e.current and M.normalize(e.current):lower() == n then
            hl.bind(e.current, e.dispatcher, with_description(e.opts, e.name))
        end
    end
    for id, c in pairs(custom) do
        if id ~= except and M.normalize(c.keys):lower() == n then
            hl.bind(c.keys, c.dispatcher, { description = c.name })
        end
    end
end

-- Escape belongs to the key capture submap (it must always leave it).
local function reserved(keys)
    local key = M.normalize(keys):match("([^ ]+)$")
    return key ~= nil and key:lower() == "escape"
end

local function base(id)
    local e = entries[id]
    if not e or e.isGroup then return nil, "unknown bind id: " .. tostring(id) end
    return e
end

function M.rebind(id, keys)
    local e, why = base(id)
    if not e then return false, why end
    if type(keys) ~= "string" or keys == "" then return false, "missing keys" end
    if reserved(keys) then return false, "Escape is reserved" end
    if e.current then unbind_keys(e.current, id) end
    hl.bind(keys, e.dispatcher, with_description(e.opts, e.name))
    e.current = keys
    return true
end

function M.disable(id)
    local e, why = base(id)
    if not e then return false, why end
    local keys = e.current
    e.current = nil
    if keys then unbind_keys(keys, id) end
    return true
end

function M.restore(id)
    local e, why = base(id)
    if not e then return false, why end
    if e.current == e.keys then return true end
    return M.rebind(id, e.keys)
end

local function shell_quote(s)
    return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

local WINDOW = {
    close = function() return hl.dsp.window.close() end,
    float = function() return hl.dsp.window.float({ action = "toggle" }) end,
    fullscreen = function() return hl.dsp.window.fullscreen() end,
    pseudo = function() return hl.dsp.window.pseudo() end,
    -- Through lib/workspaces.lua: with workspaces per monitor, 1-10 are those
    -- of the focused one.
    workspace = function(n) return require("lib.workspaces").focus(tonumber(n)) end,
    movetoworkspace = function(n) return require("lib.workspaces").move_window(tonumber(n)) end,
}

-- action: { type = "exec", command } | { type = "shell", target, fn, args }
--       | { type = "window", action, arg }
local function custom_dispatcher(action)
    if type(action) ~= "table" then return nil, "missing action" end
    if action.type == "exec" then
        if type(action.command) ~= "string" or action.command == "" then return nil, "missing command" end
        return hl.dsp.exec_cmd(action.command)
    elseif action.type == "shell" then
        if type(action.target) ~= "string" or type(action.fn) ~= "string" then return nil, "missing target/fn" end
        local cmd = "qs ipc call " .. action.target .. " " .. action.fn
        for _, a in ipairs(action.args or {}) do cmd = cmd .. " " .. shell_quote(a) end
        return hl.dsp.exec_cmd(cmd)
    elseif action.type == "window" then
        local f = WINDOW[action.action]
        if not f then return nil, "unknown window action: " .. tostring(action.action) end
        return f(action.arg)
    end
    return nil, "unknown action type: " .. tostring(action.type)
end

function M.custom_bind(entry)
    if type(entry) ~= "table" or type(entry.id) ~= "string" then return false, "missing id" end
    if type(entry.keys) ~= "string" or entry.keys == "" then return false, "missing keys" end
    if reserved(entry.keys) then return false, "Escape is reserved" end
    local d, why = custom_dispatcher(entry.action)
    if not d then return false, why end
    if custom[entry.id] then M.custom_unbind(entry.id) end
    local name = entry.name or entry.id
    hl.bind(entry.keys, d, { description = name })
    custom[entry.id] = { keys = entry.keys, dispatcher = d, name = name }
    return true
end

function M.custom_unbind(id)
    local c = custom[id]
    custom[id] = nil
    if c then unbind_keys(c.keys, id) end
    return true
end

-- Key capture for the Settings window: a submap without the normal binds,
-- so combos that are already bound reach the window. Escape leaves it
-- without the shell (and tells the shell, if it runs), so a dead shell never
-- traps the keyboard. Lid, power button and other XF86 hardware keys keep
-- working there (they cannot be recorded as a shortcut).
local CAPTURE = "rice_capture"
local capture_defined = false

function M.begin_capture()
    if not capture_defined then
        hl.define_submap(CAPTURE, function()
            hl.bind("Escape", hl.dsp.exec_cmd(
                "hyprctl dispatch 'hl.dsp.submap(\"reset\")'; qs ipc call input cancelCapture"))
            for _, id in ipairs(order) do
                local e = entries[id]
                local keys = not e.isGroup and e.current
                if keys and (keys:find("^switch:") or M.normalize(keys):find("XF86")) then
                    hl.bind(keys, e.dispatcher, with_description(e.opts, e.name))
                end
            end
        end)
        capture_defined = true
    end
    hl.dispatch(hl.dsp.submap(CAPTURE))
    return true
end

function M.end_capture()
    if hl.get_current_submap() == CAPTURE then
        hl.dispatch(hl.dsp.submap("reset"))
    end
    return true
end

function M.catalog()
    local list = {}
    for _, id in ipairs(order) do
        local e = entries[id]
        if not e.group then
            list[#list + 1] = { id = e.id, name = e.name, category = e.category,
                keys = e.keys, action = e.action, editable = e.editable }
        end
        if e.isGroup then
            local members = {}
            for _, mid in ipairs(order) do
                if entries[mid].group == id then members[#members + 1] = entries[mid].keys end
            end
            list[#list].members = members
        end
    end
    return list
end

function M.export(path)
    path = path or (os.getenv("HOME") .. "/.cache/rice/binds.json")
    local ok, err = require("lib.json").write(path, M.catalog())
    if not ok then print("binds.lua: " .. err) end
    return ok
end

return M
