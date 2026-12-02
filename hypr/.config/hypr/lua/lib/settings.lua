-- ~/.config/hypr/lua/lib/settings.lua
-- The settings store: one JSON file per domain.
--   ~/.config/rice/defaults/<domain>.json  versioned defaults (stow package rice)
--   ~/.config/rice/settings/<domain>.json  the user's changes, written by the
--                                          shell's Settings window (sparse)
-- The effective value of a domain is the defaults deep-merged with the user
-- file. Hyprland files read values from here instead of holding literals.
-- A missing or broken file never stops the config: one line is printed and
-- the other layer (or Hyprland's built-in value) is used.

local json = require("lib.json")

local M = {}

-- Directories, from HOME at call time (tests point HOME elsewhere).
M.paths = setmetatable({}, {
    __index = function(_, k)
        local home = os.getenv("HOME") or ""
        if k == "defaults" then return home .. "/.config/rice/defaults" end
        if k == "user" then return home .. "/.config/rice/settings" end
    end,
})

local cache = {}

local function copy(v)
    if type(v) ~= "table" then return v end
    local out = setmetatable({}, getmetatable(v))
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
end

-- New table: `over` deep-merged onto `base`. Objects merge key by key;
-- lists and plain values in `over` replace whole. Inputs are not changed.
function M.merge(base, over)
    if type(over) ~= "table" or json.is_array(over) then return copy(over) end
    if type(base) ~= "table" or json.is_array(base) then return copy(over) end
    local out = copy(base)
    for k, v in pairs(over) do out[k] = M.merge(base[k], v) end
    return out
end

-- Decoded object from path, or nil. A missing file is reported only when
-- `required`; a broken one always is.
local function read(domain, path, required)
    local f = io.open(path, "r")
    if not f then
        if required then print("settings.lua: " .. domain .. ": cannot open " .. path) end
        return nil
    end
    f:close()
    local value, err = json.read(path)
    if value == nil then
        print("settings.lua: " .. domain .. ": " .. path .. ": " .. tostring(err))
        return nil
    end
    if type(value) ~= "table" or json.is_array(value) then
        print("settings.lua: " .. domain .. ": " .. path .. ": not a JSON object")
        return nil
    end
    return value
end

-- Domains that must have a defaults file: their absence means the rice
-- package is not stowed.
M.with_defaults = { hyprland = true, input = true }

-- Merged settings of a domain (cached until reload). Never nil.
function M.load(domain)
    if cache[domain] then return cache[domain] end
    local defaults = read(domain, M.paths.defaults .. "/" .. domain .. ".json", M.with_defaults[domain]) or {}
    local user = read(domain, M.paths.user .. "/" .. domain .. ".json", false) or {}
    cache[domain] = M.merge(defaults, user)
    return cache[domain]
end

-- Only the defaults of a domain (cached with it).
function M.defaults(domain)
    local key = domain .. "@defaults"
    if cache[key] == nil then
        cache[key] = read(domain, M.paths.defaults .. "/" .. domain .. ".json", false) or {}
    end
    return cache[key]
end

function M.reload(domain)
    cache[domain] = nil
    cache[domain .. "@defaults"] = nil
end

-- Value at "domain.key.path", or nil.
function M.get(path)
    local domain, rest = path:match("^([^.]+)%.?(.*)$")
    local v = M.load(domain)
    if rest == "" then return v end
    for part in rest:gmatch("[^.]+") do
        if type(v) ~= "table" then return nil end
        v = v[part]
    end
    return v
end

return M
