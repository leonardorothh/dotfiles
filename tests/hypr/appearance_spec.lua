-- theme/appearance.lua: colors come from the matugen output, which is not
-- versioned, so a clean clone has none until the first render.
package.path = "tests/hypr/?.lua;" .. package.path
local S = require("stub")

local function load_with(colors)
    package.preload["theme.colors"] = colors
    local path = package.path
    -- Hide the real generated file: only the preload (if any) provides it.
    package.path = "tests/hypr/?.lua"
    local ok, err = pcall(dofile, "hypr/.config/hypr/lua/theme/appearance.lua")
    package.path = path
    package.preload["theme.colors"] = nil
    package.loaded["theme.colors"] = nil
    if not ok then error(err, 0) end
    return S.calls.config[#S.calls.config]
end

S.test("uses the generated colors", function()
    local c = load_with(function()
        return { active_border = "A", inactive_border = "I", shadow = 1 }
    end)
    S.eq(c.general.col.active_border, "A", "active")
    S.eq(c.general.col.inactive_border, "I", "inactive")
    S.eq(c.decoration.shadow.color, 1, "shadow")
end)

S.test("falls back to neutral colors without the generated file", function()
    local c = load_with(nil)
    S.eq(c.general.col.inactive_border, "rgba(383838aa)", "inactive")
    S.eq(c.decoration.shadow.color, 0xee0D0D0D, "shadow")
    S.ok(c.general.col.active_border, "active")
    S.eq(#S.calls.print, 1, "one line printed")
end)

S.done()
