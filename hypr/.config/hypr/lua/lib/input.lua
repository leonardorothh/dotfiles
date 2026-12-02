-- ~/.config/hypr/lua/lib/input.lua
-- Maps the shell's `settings.input` keys (Settings > Keyboard & Mouse) to
-- Hyprland input options, and applies saved shortcut overrides. Used by
-- config/rice.lua at start and by the shell live through
-- `hyprctl eval 'require("lib.input").apply_input({...})'`.
-- Settings are sparse: a key that is not given keeps the value from the
-- hand-written config/input.lua.

local M = {}

local CAPS = { normal = nil, ctrl = "ctrl:nocaps", esc = "caps:escape", off = "caps:none" }
local CAPS_FROM = { ["ctrl:nocaps"] = "ctrl", ["caps:escape"] = "esc", ["caps:none"] = "off" }

-- settings key -> { hyprland option path (for hl.get_config), lua table path, to hypr, from hypr }
local SIMPLE = {
    { "repeatDelay", "input:repeat_delay", { "repeat_delay" } },
    { "repeatRate", "input:repeat_rate", { "repeat_rate" } },
    { "numlock", "input:numlock_by_default", { "numlock_by_default" } },
    { "sensitivity", "input:sensitivity", { "sensitivity" } },
    { "accelProfile", "input:accel_profile", { "accel_profile" },
        nil, function(v) return (v == nil or v == "" or v == "[[EMPTY]]") and "adaptive" or v end },
    { "scrollFactor", "input:scroll_factor", { "scroll_factor" } },
    { "naturalScroll", "input:natural_scroll", { "natural_scroll" } },
    { "leftHanded", "input:left_handed", { "left_handed" } },
    { "followMouse", "input:follow_mouse", { "follow_mouse" },
        function(v) return v and 1 or 0 end, function(v) return v ~= 0 end },
    { "touchpad.naturalScroll", "input:touchpad:natural_scroll", { "touchpad", "natural_scroll" } },
    { "touchpad.tapToClick", "input:touchpad:tap_to_click", { "touchpad", "tap_to_click" } },
    { "touchpad.disableWhileTyping", "input:touchpad:disable_while_typing", { "touchpad", "disable_while_typing" } },
    { "touchpad.clickMethod", "input:touchpad:clickfinger_behavior", { "touchpad", "clickfinger_behavior" },
        function(v) return v == "fingers" end, function(v) return v and "fingers" or "areas" end },
}

local function get(tbl, dotted)
    local v = tbl
    for part in dotted:gmatch("[^.]+") do
        if type(v) ~= "table" then return nil end
        v = v[part]
    end
    return v
end

local function put(tbl, path, value)
    local t = tbl
    for i = 1, #path - 1 do
        t[path[i]] = t[path[i]] or {}
        t = t[path[i]]
    end
    t[path[#path]] = value
end

local function split(s)
    local out = {}
    for part in ((s or "") .. ","):gmatch("([^,]*),") do out[#out + 1] = part end
    return out
end

-- settings.input (sparse) -> table for hl.config({ input = ... }); nil when empty.
function M.to_hypr(input)
    if type(input) ~= "table" then return nil end
    local out = {}
    for _, row in ipairs(SIMPLE) do
        local v = get(input, row[1])
        if v ~= nil then
            put(out, row[3], row[4] and row[4](v) or v)
        end
    end
    if type(input.layouts) == "table" and #input.layouts > 0 then
        local layouts, variants = {}, {}
        for _, l in ipairs(input.layouts) do
            layouts[#layouts + 1] = l.layout or ""
            variants[#variants + 1] = l.variant or ""
        end
        out.kb_layout = table.concat(layouts, ",")
        out.kb_variant = table.concat(variants, ",")
    end
    if input.switchKeys ~= nil or input.capsLock ~= nil then
        local opts = {}
        if type(input.switchKeys) == "string" and input.switchKeys ~= "" then opts[#opts + 1] = input.switchKeys end
        if CAPS[input.capsLock] then opts[#opts + 1] = CAPS[input.capsLock] end
        out.kb_options = table.concat(opts, ",")
    end
    if next(out) == nil then return nil end
    return out
end

function M.apply_input(input)
    local t = M.to_hypr(input)
    if t then hl.config({ input = t }) end
    return true
end

-- The 3-finger workspace swipe. Gestures cannot be removed live, so turning
-- it off takes a `hyprctl reload`.
function M.gesture(on)
    if on == false then return end
    hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
end

-- Current Hyprland values in settings-key form: the base the shell shows
-- and returns to when a saved key is removed. Call before applying settings.
function M.snapshot()
    local d = { touchpad = {} }
    for _, row in ipairs(SIMPLE) do
        local v = hl.get_config(row[2])
        if row[5] then v = row[5](v) end
        if v ~= nil then
            local key = row[1]
            if key:find("^touchpad%.") then d.touchpad[key:sub(10)] = v else d[key] = v end
        end
    end
    local layouts, variants = split(hl.get_config("input:kb_layout")), split(hl.get_config("input:kb_variant"))
    d.layouts = {}
    for i, l in ipairs(layouts) do
        if l ~= "" then d.layouts[#d.layouts + 1] = { layout = l, variant = variants[i] or "" } end
    end
    d.capsLock, d.switchKeys = "normal", ""
    for _, o in ipairs(split(hl.get_config("input:kb_options"))) do
        if CAPS_FROM[o] then d.capsLock = CAPS_FROM[o] end
        if o:find("^grp:") then d.switchKeys = o end
    end
    d.touchpad.swipeWorkspaces = true
    return d
end

function M.export_defaults(d, path)
    path = path or (os.getenv("HOME") .. "/.cache/rice/input-defaults.json")
    local f = io.open(path, "w")
    if not f then
        os.execute("mkdir -p '" .. path:match("^(.*)/"):gsub("'", "'\\''") .. "'")
        f = io.open(path, "w")
    end
    if not f then
        print("input.lua: cannot write " .. path)
        return false
    end
    f:write(require("lib.json").encode(d))
    f:close()
    return true
end

-- settings.shortcuts: overrides [{ id, keys?, disabled? }], custom [{ id, name, keys, action }].
function M.apply_shortcuts(shortcuts)
    if type(shortcuts) ~= "table" then return end
    local B = require("lib.binds")
    for _, o in ipairs(shortcuts.overrides or {}) do
        local ok, why
        if type(o) ~= "table" then
            ok, why = false, "override is not an object"
        elseif o.disabled then
            ok, why = B.disable(o.id)
        else
            ok, why = B.rebind(o.id, o.keys)
        end
        if not ok then print("rice.lua: shortcut override " .. tostring(o and o.id) .. " skipped: " .. tostring(why)) end
    end
    for _, c in ipairs(shortcuts.custom or {}) do
        local ok, why = B.custom_bind(c)
        if not ok then print("rice.lua: custom shortcut " .. tostring(c and c.id) .. " skipped: " .. tostring(why)) end
    end
end

return M
