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
M.with_defaults = { hyprland = true, input = true, displays = true, appearance = true, network = true, shortcuts = true }

-- Kind of a JSON value for type checks: "object", "list" or the Lua type.
local function kind(v)
    if type(v) == "table" then return json.is_array(v) and "list" or "object" end
    return type(v)
end

-- Drops (with a line each) the user values whose kind differs from their
-- default, so the default applies; keys with no default are kept (the
-- domain's own applier decides about them).
local function sanitize(domain, user, defaults, prefix)
    for k, v in pairs(user) do
        local d = defaults[k]
        local path = prefix == "" and k or (prefix .. "." .. k)
        if d ~= nil then
            if kind(v) ~= kind(d) then
                print("settings.lua: " .. domain .. "." .. path .. ": expected " .. kind(d) .. ", got " .. kind(v) .. ", default used")
                user[k] = nil
            elseif kind(d) == "object" then
                sanitize(domain, v, d, path)
            end
        end
    end
end

-- Cursor families that follow the theme's mode: { dark suffix, light
-- suffix, suffix of the family name }. Same list in services/Look.qml.
--   Atol-Dark / Atol-Light                      -> Atol
--   Bibata-Modern-Classic / Bibata-Modern-Ice   -> Bibata-Modern
--   Bibata-Modern-Classic-Right / ...-Ice-Right -> Bibata-Modern-Right
M.cursor_pairs = {
    { "-Dark", "-Light", "" },
    { "-Classic", "-Ice", "" },
    { "-Classic-Right", "-Ice-Right", "-Right" },
}

-- The theme to use for a cursor setting: a family resolves to its dark or
-- light theme by the theme's mode; any other name is used as is.
function M.cursor_for_mode(name)
    local home = os.getenv("HOME") or ""
    local function exists(theme)
        for _, base in ipairs({ home .. "/.local/share/icons", home .. "/.icons", "/usr/share/icons" }) do
            local f = io.open(base .. "/" .. theme .. "/index.theme", "r")
            if f then
                f:close()
                return true
            end
        end
        return false
    end
    for _, pair in ipairs(M.cursor_pairs) do
        local dark, light, suffix = pair[1], pair[2], pair[3]
        if suffix == "" or name:sub(-#suffix) == suffix then
            local base = name:sub(1, #name - #suffix)
            if exists(base .. dark) and exists(base .. light) then
                M.reload("theme") -- the mode may have changed since the last read
                return base .. (M.load("theme").mode == "light" and light or dark)
            end
        end
    end
    return name
end

-- Merged settings of a domain (cached until reload). Never nil.
function M.load(domain)
    if cache[domain] then return cache[domain] end
    local defaults = read(domain, M.paths.defaults .. "/" .. domain .. ".json", M.with_defaults[domain]) or {}
    local user = read(domain, M.paths.user .. "/" .. domain .. ".json", false) or {}
    sanitize(domain, user, defaults, "")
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

-- ---- Registry: settings -> Hyprland ----

-- Puts value at a dotted path of table t, creating the tables on the way.
local function put(t, dotted, value)
    local parts = {}
    for p in dotted:gmatch("[^.]+") do parts[#parts + 1] = p end
    for i = 1, #parts - 1 do
        t[parts[i]] = t[parts[i]] or {}
        t = t[parts[i]]
    end
    t[parts[#parts]] = value
end

-- Domain `hyprland` mirrors Hyprland's option tree. Copies the leaves of
-- `tree` into `out` when a default of the same type exists; anything else
-- is printed and skipped (or replaced by the default when `fallback`), so
-- one bad value never stops the others.
local function check_tree(tree, defaults, prefix, out, fallback)
    for k, v in pairs(tree) do
        local path = prefix == "" and k or (prefix .. "." .. k)
        local d = nil
        if type(defaults) == "table" then d = defaults[k] end
        if d == nil then
            print("settings.lua: hyprland." .. path .. ": unknown option, skipped")
        elseif type(d) == "table" and not json.is_array(d) then
            if type(v) == "table" and not json.is_array(v) then
                out[k] = out[k] or {}
                check_tree(v, d, path, out[k], fallback)
                if next(out[k]) == nil then out[k] = nil end
            else
                print("settings.lua: hyprland." .. path .. ": expected an object, skipped")
                if fallback then out[k] = copy(d) end
            end
        elseif type(v) ~= type(d) then
            print("settings.lua: hyprland." .. path .. ": expected " .. type(d) .. ", got " .. type(v) .. ", skipped")
            if fallback then out[k] = d end
        else
            out[k] = v
        end
    end
end

-- Rows for the other domains: key (dotted, inside the domain), expected
-- Lua type, and `to(value, out, all)` filling the hl.config table `out` or
-- calling hl.env. `all` is the domain table the value came from.
local function set_both(name, value)
    hl.env(name, value)
    hl.env(name:upper(), value)
end

M.registry = {
    -- Keys of the hyprland domain that are not Hyprland options: taken out
    -- of the tree before it goes to hl.config.
    hyprland = {
        -- Curves, then leaves, then the multiplier: each step uses the ones
        -- before it (theme/animations.lua).
        { "animations.curves", "table", function(v)
            require("theme.animations").set_curves(v)
        end },
        { "animations.leaves", "table", function(v)
            require("theme.animations").set_leaves(v)
        end },
        -- Animation speed multiplier (2 = twice as fast).
        { "animations.speed", "number", function(v)
            require("theme.animations").apply(v)
        end },
    },
    appearance = {
        -- Blur size (0 disables blur).
        { "blur", "number", function(v, out)
            put(out, "decoration.blur", { enabled = v > 0, size = math.max(1, math.floor(v)) })
        end },
        { "shadows", "boolean", function(v, out) put(out, "decoration.shadow.enabled", v) end },
        -- Cursor: env for apps started by Hyprland (XCURSOR for X11/GTK/Qt,
        -- HYPRCURSOR for Hyprland itself).
        { "cursorTheme", "string", function(v, _, all)
            if v == "" then return end
            v = M.cursor_for_mode(v)
            local size = tostring(math.floor(tonumber(all.cursorSize) or 24))
            hl.env("XCURSOR_THEME", v)
            hl.env("XCURSOR_SIZE", size)
            hl.env("HYPRCURSOR_THEME", v)
            hl.env("HYPRCURSOR_SIZE", size)
        end },
    },
    network = {
        -- System proxy (Settings > Network > Proxy, manual mode): the same
        -- variables scripts/apply-proxy.sh writes to environment.d, for apps
        -- started by Hyprland.
        { "proxy", "table", function(proxy)
            if proxy.mode ~= "manual" then return end
            if type(proxy.http) == "string" and proxy.http ~= "" then
                set_both("http_proxy", "http://" .. proxy.http)
            end
            if type(proxy.https) == "string" and proxy.https ~= "" then
                set_both("https_proxy", "http://" .. proxy.https)
            end
            if type(proxy.socks) == "string" and proxy.socks ~= "" then
                set_both("all_proxy", "socks5://" .. proxy.socks)
            end
            if type(proxy.ignore) == "table" and #proxy.ignore > 0 then
                set_both("no_proxy", table.concat(proxy.ignore, ","))
            end
        end },
    },
}

-- Applies `values` (a full or partial domain table) to Hyprland.
-- `fallback`: a bad value is replaced by its default (full apply) instead
-- of left out (preview).
local function apply_values(domain, values, fallback)
    local out = {}
    local rows = M.registry[domain] or {}
    if domain == "hyprland" then
        -- The registry rows below handle their keys; the rest is the tree.
        local tree = copy(values)
        for _, row in ipairs(rows) do
            local parts = {}
            for p in row[1]:gmatch("[^.]+") do parts[#parts + 1] = p end
            local t = tree
            for i = 1, #parts - 1 do
                t = type(t) == "table" and t[parts[i]] or nil
            end
            if type(t) == "table" then t[parts[#parts]] = nil end
        end
        check_tree(tree, M.defaults("hyprland"), "", out, fallback)
    end
    for _, row in ipairs(rows) do
        local key, want, to = row[1], row[2], row[3]
        local v = values
        for part in key:gmatch("[^.]+") do
            if type(v) == "table" then v = v[part] else v = nil end
        end
        if v ~= nil then
            if type(v) ~= want then
                print("settings.lua: " .. domain .. "." .. key .. ": expected " .. want .. ", got " .. type(v) .. ", skipped")
            else
                local ok, err = pcall(to, v, out, values)
                if not ok then print("settings.lua: " .. domain .. "." .. key .. ": " .. tostring(err)) end
            end
        end
    end
    if next(out) then hl.config(out) end
    return true
end

-- Re-reads the domain's files and applies the merged values.
function M.apply(domain)
    M.reload(domain)
    return apply_values(domain, M.load(domain), true)
end

-- Applies a draft (only the keys given) without writing anything: the
-- shell's live preview, through `hyprctl eval`.
function M.preview(domain, values)
    if type(values) ~= "table" then return true end
    return apply_values(domain, values)
end

return M
