-- ~/.config/hypr/lua/theme/animations.lua
-- Curves and animation leaves come from the settings store
-- (~/.config/atol/defaults/hyprland.json: animations.curves, animations.leaves,
-- animations.speed), applied by lib/settings.lua. The leaf speeds there are
-- the 1x values; `speed` divides them (2 = twice as fast).

local M = {}

-- Speed multipliers outside this range are clamped.
M.min_speed = 0.25
M.max_speed = 4

-- Last values set, so a change to one of them re-applies with the others.
M.leaves = {}
M.mul = 1

local function is_number(v) return type(v) == "number" end

-- Defines each curve { name = { x1, y1, x2, y2 } }; a bad one is printed
-- and skipped.
function M.set_curves(curves)
    for name, p in pairs(curves) do
        if type(name) == "string" and type(p) == "table" and #p == 4
            and is_number(p[1]) and is_number(p[2]) and is_number(p[3]) and is_number(p[4]) then
            hl.curve(name, { type = "bezier", points = { { p[1], p[2] }, { p[3], p[4] } } })
        else
            print("animations.lua: curve " .. tostring(name) .. ": expected 4 numbers, skipped")
        end
    end
end

-- Keeps the valid leaves ({ leaf, speed, bezier, enabled?, style? }) in
-- order, then applies them with the current multiplier. Order matters:
-- a parent leaf ("windows") must come before its children ("windowsIn").
function M.set_leaves(leaves)
    local out = {}
    for i, a in ipairs(leaves) do
        if type(a) == "table" and type(a.leaf) == "string" and is_number(a.speed) and type(a.bezier) == "string" then
            out[#out + 1] = a
        else
            print("animations.lua: leaves[" .. i .. "]: needs leaf, speed and bezier, skipped")
        end
    end
    M.leaves = out
    M.apply(M.mul)
end

-- Sets every leaf with its speed divided by `mul` (Hyprland's speed is a
-- duration: lower is faster).
function M.apply(mul)
    mul = tonumber(mul) or 1
    mul = math.max(M.min_speed, math.min(M.max_speed, mul))
    M.mul = mul
    for _, a in ipairs(M.leaves) do
        local t = {}
        for k, v in pairs(a) do t[k] = v end
        if t.enabled == nil then t.enabled = true end
        t.speed = a.speed / mul
        hl.animation(t)
    end
end

return M
