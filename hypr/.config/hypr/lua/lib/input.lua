-- ~/.config/hypr/lua/lib/input.lua
-- Maps the `input` settings domain (Settings > Keyboard & Mouse; defaults
-- in ~/.config/rice/defaults/input.json, the user's changes in
-- ~/.config/rice/settings/input.json) to Hyprland input options, and
-- applies saved shortcut overrides. Used by config/settings.lua at start
-- and by the shell live through
-- `hyprctl eval 'require("lib.input").apply_input({...})'`.

local M = {}

local CAPS = { normal = nil, ctrl = "ctrl:nocaps", esc = "caps:escape", off = "caps:none" }

-- settings key -> { lua table path, to hypr }
local SIMPLE = {
    { "kbModel", { "kb_model" } },
    { "kbRules", { "kb_rules" } },
    { "repeatDelay", { "repeat_delay" } },
    { "repeatRate", { "repeat_rate" } },
    { "numlock", { "numlock_by_default" } },
    { "sensitivity", { "sensitivity" } },
    { "accelProfile", { "accel_profile" } },
    { "scrollFactor", { "scroll_factor" } },
    { "naturalScroll", { "natural_scroll" } },
    { "leftHanded", { "left_handed" } },
    -- On means the follow mode from the defaults (1, 2 or 3).
    { "followMouse", { "follow_mouse" },
        function(v, base) return v and (tonumber(base.followMouseMode) or 1) or 0 end },
    { "touchpad.naturalScroll", { "touchpad", "natural_scroll" } },
    { "touchpad.tapToClick", { "touchpad", "tap_to_click" } },
    { "touchpad.disableWhileTyping", { "touchpad", "disable_while_typing" } },
    { "touchpad.middleButtonEmulation", { "touchpad", "middle_button_emulation" } },
    { "touchpad.clickMethod", { "touchpad", "clickfinger_behavior" },
        function(v) return v == "fingers" end },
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

-- Input settings (full or partial) -> table for hl.config({ input = ... });
-- nil when empty. `base` (the merged domain) fills what a partial table
-- leaves out: the follow mode, the other half of kb_options.
function M.to_hypr(input, base)
    if type(input) ~= "table" then return nil end
    base = base or require("lib.settings").load("input")
    local out = {}
    for _, row in ipairs(SIMPLE) do
        local v = get(input, row[1])
        if v ~= nil then
            if row[3] then v = row[3](v, base) end
            put(out, row[2], v)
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
    -- kb_options = layout switch + Caps Lock + the other options (compose,
    -- ...), rebuilt whole when any of the three is given.
    if input.switchKeys ~= nil or input.capsLock ~= nil or input.extraOptions ~= nil then
        local function pick(k)
            if input[k] ~= nil then return input[k] end
            return base[k]
        end
        local opts = {}
        local switch = pick("switchKeys")
        if type(switch) == "string" and switch ~= "" then opts[#opts + 1] = switch end
        local caps = CAPS[pick("capsLock")]
        if caps then opts[#opts + 1] = caps end
        local extra = pick("extraOptions")
        if type(extra) == "table" then
            for _, o in ipairs(extra) do
                if type(o) == "string" and o ~= "" then opts[#opts + 1] = o end
            end
        end
        out.kb_options = table.concat(opts, ",")
    end
    if next(out) == nil then return nil end
    return out
end

-- Live preview from the shell: only the keys given.
function M.apply_input(input)
    local t = M.to_hypr(input)
    if t then hl.config({ input = t }) end
    return true
end

-- Start: the whole merged domain, plus the per-device blocks.
function M.apply_all()
    local settings = require("lib.settings")
    local all = settings.load("input")
    local t = M.to_hypr(all, all)
    if t then hl.config({ input = t }) end
    if type(all.devices) == "table" then
        for _, d in ipairs(all.devices) do
            if type(d) == "table" and type(d.name) == "string" then
                local ok, err = pcall(hl.device, d)
                if not ok then print("input.lua: device " .. d.name .. ": " .. tostring(err)) end
            end
        end
    end
    M.gesture(not (type(all.touchpad) == "table" and all.touchpad.swipeWorkspaces == false))
    return true
end

-- The 3-finger workspace swipe. Gestures cannot be removed live, so turning
-- it off takes a `hyprctl reload`.
function M.gesture(on)
    if on == false then return end
    hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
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
            print("input.lua: " .. what .. " " .. tostring(id) .. " skipped: " .. tostring(why))
            return false
        end
        return true
    end
    local valid = {}
    for _, o in ipairs(shortcuts.overrides or {}) do
        if type(o) ~= "table" then
            print("input.lua: shortcut override skipped: not an object")
        elseif (o.disabled or (type(o.keys) == "string" and o.keys ~= ""))
            and try("shortcut override", o.id, B.disable, o.id) then
            valid[#valid + 1] = o
        elseif not o.disabled then
            print("input.lua: shortcut override " .. tostring(o.id) .. " skipped: missing keys")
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
