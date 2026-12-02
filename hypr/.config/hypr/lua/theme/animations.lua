-- ~/.config/hypr/lua/theme/animations.lua

-- animations.enabled and animations.speed come from the settings store
-- (~/.config/rice/defaults/hyprland.json). The speeds below are the 1x
-- values; `speed` divides them (2 = twice as fast), through apply().

local M = {}

local interval = 3
local curve    = "easeOut"

-- Bezier
hl.curve("default", { type = "bezier", points = { { 0, 1 }, { 0, 1 } } })
hl.curve("winIn", { type = "bezier", points = { { 0.1, 1.1 }, { 0.1, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("easeOut", { type = "bezier", points = { { 0.16, 1 }, { 0.3, 1 } } })

M.leaves = {
    -- Windows
    { leaf = "windows", enabled = true, speed = interval, bezier = curve, style = "slide" },
    { leaf = "windowsIn", enabled = true, speed = interval, bezier = curve, style = "popin 90%" },
    { leaf = "windowsOut", enabled = true, speed = 1.49, bezier = "linear", style = "popin 87%" },
    { leaf = "windowsMove", enabled = true, speed = interval, bezier = curve, style = "slide" },

    -- Border
    { leaf = "border", enabled = true, speed = 5, bezier = curve },

    -- Fade e Workspaces
    { leaf = "fade", enabled = true, speed = 5, bezier = "default" },
    { leaf = "workspaces", enabled = true, speed = 5, bezier = curve, style = "slide" },

    -- Layers
    { leaf = "layers", enabled = true, speed = 4, bezier = "winIn", style = "popin 85%" },
    { leaf = "layersIn", enabled = true, speed = 4, bezier = "winIn", style = "popin 85%" },
    { leaf = "layersOut", enabled = true, speed = 2.5, bezier = "easeOut", style = "popin 90%" },
}

-- Speed multipliers outside this range are clamped.
M.min_speed = 0.25
M.max_speed = 4

-- Sets every leaf with its speed divided by `mul` (Hyprland's speed is a
-- duration: lower is faster).
function M.apply(mul)
    mul = tonumber(mul) or 1
    mul = math.max(M.min_speed, math.min(M.max_speed, mul))
    for _, a in ipairs(M.leaves) do
        local t = {}
        for k, v in pairs(a) do t[k] = v end
        t.speed = a.speed / mul
        hl.animation(t)
    end
end

M.apply(1)

return M
