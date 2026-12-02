-- ~/.config/hypr/lua/lib/binds.lua
-- Every keybind goes through this helper so it has a stable id, a readable
-- name and category. The catalog is exported to ~/.cache/rice/binds.json for
-- the shell's Settings window, and the shell changes binds live through
-- `hyprctl eval 'require("lib.binds").rebind(...)'` (same Lua state).
-- Saved overrides and custom binds are applied by config/rice.lua.

local M = {}

local entries = {}  -- id -> { id, name, category, keys, dispatcher, opts, action, editable, group, current }
local order = {}    -- ids in declaration order
local custom = {}   -- id -> keys currently bound for a custom entry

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
    return custom[id]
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
    if e.current then hl.unbind(e.current) end
    hl.bind(keys, e.dispatcher, with_description(e.opts, e.name))
    e.current = keys
    return true
end

function M.disable(id)
    local e, why = base(id)
    if not e then return false, why end
    if e.current then hl.unbind(e.current) end
    e.current = nil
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
    workspace = function(n) return hl.dsp.focus({ workspace = tonumber(n) }) end,
    movetoworkspace = function(n) return hl.dsp.window.move({ workspace = tonumber(n) }) end,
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
    local d, why = custom_dispatcher(entry.action)
    if not d then return false, why end
    if custom[entry.id] then hl.unbind(custom[entry.id]) end
    hl.bind(entry.keys, d, { description = entry.name or entry.id })
    custom[entry.id] = entry.keys
    return true
end

function M.custom_unbind(id)
    if custom[id] then hl.unbind(custom[id]) end
    custom[id] = nil
    return true
end

-- Minimal JSON encoder for the catalog (strings, numbers, booleans, arrays of objects).
local function encode(v)
    local t = type(v)
    if t == "string" then
        return '"' .. v:gsub('[%c"\\]', function(c)
            return string.format("\\u%04x", c:byte())
        end) .. '"'
    elseif t == "number" or t == "boolean" then
        return tostring(v)
    elseif t == "table" then
        if #v > 0 or next(v) == nil then
            local out = {}
            for _, x in ipairs(v) do out[#out + 1] = encode(x) end
            return "[" .. table.concat(out, ",") .. "]"
        end
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys)
        local out = {}
        for _, k in ipairs(keys) do out[#out + 1] = encode(k) .. ":" .. encode(v[k]) end
        return "{" .. table.concat(out, ",") .. "}"
    end
    return "null"
end

function M.catalog()
    local list = {}
    for _, id in ipairs(order) do
        local e = entries[id]
        if not e.group then
            list[#list + 1] = { id = e.id, name = e.name, category = e.category,
                keys = e.keys, action = e.action, editable = e.editable }
        end
    end
    return list
end

function M.export(path)
    path = path or (os.getenv("HOME") .. "/.cache/rice/binds.json")
    local f = io.open(path, "w")
    if not f then
        os.execute("mkdir -p " .. shell_quote(path:match("^(.*)/")))
        f = io.open(path, "w")
    end
    if not f then
        print("binds.lua: cannot write " .. path)
        return false
    end
    f:write(encode(M.catalog()))
    f:close()
    return true
end

return M
