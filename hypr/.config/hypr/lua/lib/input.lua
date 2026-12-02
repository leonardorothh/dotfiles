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

-- Hand-written values the settings keys cannot express, kept by snapshot()
-- (same Lua state as the shell's live calls): the follow_mouse mode a
-- "follow on" means (1, 2 or 3), and kb_options other than Caps Lock and
-- layout switching (compose, ...), and the hand-written switch / Caps Lock
-- options, used when settings give only one of the two.
local follow_on = 1
local extra_options = {}
local base_switch, base_caps = "", {}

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
        function(v) return v and follow_on or 0 end, function(v) return v ~= 0 end },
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
            if row[4] then v = row[4](v) end
            put(out, row[3], v)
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
        local switch = input.switchKeys
        if switch == nil then switch = base_switch end
        if type(switch) == "string" and switch ~= "" then opts[#opts + 1] = switch end
        if input.capsLock == nil then
            for _, o in ipairs(base_caps) do opts[#opts + 1] = o end
        elseif CAPS[input.capsLock] then
            opts[#opts + 1] = CAPS[input.capsLock]
        end
        for _, o in ipairs(extra_options) do opts[#opts + 1] = o end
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
    local follow = tonumber(hl.get_config("input:follow_mouse"))
    follow_on = (follow and follow ~= 0) and follow or 1
    d.capsLock, d.switchKeys = "normal", ""
    extra_options, base_caps = {}, {}
    for _, o in ipairs(split(hl.get_config("input:kb_options"))) do
        if CAPS_FROM[o] then
            d.capsLock = CAPS_FROM[o]
            base_caps[#base_caps + 1] = o
        elseif o:find("^grp:") then
            d.switchKeys = o
        elseif o:find("^caps:") then
            base_caps[#base_caps + 1] = o
        elseif o ~= "" then
            extra_options[#extra_options + 1] = o
        end
    end
    base_switch = d.switchKeys
    d.touchpad.swipeWorkspaces = true
    return d
end

function M.export_defaults(d, path)
    path = path or (os.getenv("HOME") .. "/.cache/rice/input-defaults.json")
    local ok, err = require("lib.json").write(path, d)
    if not ok then print("input.lua: " .. err) end
    return ok
end

-- settings.shortcuts: overrides [{ id, keys?, disabled? }], custom [{ id, name, keys, action, disabled? }].
-- Every override is unbound before any is bound again (so a swap never
-- unbinds the bind it just made), and each entry runs in pcall: one bad
-- entry is printed and skipped, the others still apply.
function M.apply_shortcuts(shortcuts)
    if type(shortcuts) ~= "table" then return end
    local B = require("lib.binds")
    local function try(what, id, f, ...)
        local ok, res, why = pcall(f, ...)
        if not ok then why = res end
        if not ok or res == false then
            print("rice.lua: " .. what .. " " .. tostring(id) .. " skipped: " .. tostring(why))
            return false
        end
        return true
    end
    local valid = {}
    for _, o in ipairs(shortcuts.overrides or {}) do
        if type(o) ~= "table" then
            print("rice.lua: shortcut override skipped: not an object")
        elseif (o.disabled or (type(o.keys) == "string" and o.keys ~= ""))
            and try("shortcut override", o.id, B.disable, o.id) then
            valid[#valid + 1] = o
        elseif not o.disabled then
            print("rice.lua: shortcut override " .. tostring(o.id) .. " skipped: missing keys")
        end
    end
    for _, o in ipairs(valid) do
        if not o.disabled and not try("shortcut override", o.id, B.rebind, o.id, o.keys) then
            pcall(B.restore, o.id)
        end
    end
    for _, c in ipairs(shortcuts.custom or {}) do
        if not (type(c) == "table" and c.disabled) then
            try("custom shortcut", type(c) == "table" and c.id or "?", B.custom_bind, c)
        end
    end
end

return M
