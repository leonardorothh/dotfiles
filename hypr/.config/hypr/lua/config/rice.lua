-- ~/.config/hypr/lua/config/rice.lua
-- Desktop settings chosen in the shell's Settings window, read from
-- ~/.config/rice/settings.json (written by Quickshell, not in the repo).
-- Loaded after the hand-written config, so a saved value overrides the
-- default there; a missing file or key keeps that default. The shell
-- applies changes live with `hyprctl eval` / `hyprctl setcursor`; this file
-- restores the saved values on start and on reload.

local json = require("lib.json")

local settings, err = json.read(os.getenv("HOME") .. "/.config/rice/settings.json")
if not settings then
    if err and not err:find("cannot open") then
        print("rice.lua: settings.json: " .. err)
    end
    return
end

local a = settings.appearance or {}

-- Blur size (0 disables blur) and window shadows.
local decoration = {}
if type(a.blur) == "number" then
    decoration.blur = { enabled = a.blur > 0, size = math.max(1, math.floor(a.blur)) }
end
if type(a.shadows) == "boolean" then
    decoration.shadow = { enabled = a.shadows }
end
if next(decoration) then
    hl.config({ decoration = decoration })
end

-- Cursor: env for apps started by Hyprland (XCURSOR for X11/GTK/Qt,
-- HYPRCURSOR for Hyprland itself).
if type(a.cursorTheme) == "string" and a.cursorTheme ~= "" then
    local size = tostring(math.floor(tonumber(a.cursorSize) or 24))
    hl.env("XCURSOR_THEME", a.cursorTheme)
    hl.env("XCURSOR_SIZE", size)
    hl.env("HYPRCURSOR_THEME", a.cursorTheme)
    hl.env("HYPRCURSOR_SIZE", size)
end
