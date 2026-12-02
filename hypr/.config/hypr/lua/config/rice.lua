-- ~/.config/hypr/lua/config/rice.lua
-- Desktop settings chosen in the shell's Settings window, read from
-- ~/.config/rice/settings.json (written by Quickshell, not in the repo).
-- Loaded after the hand-written config, so a saved value overrides the
-- default there; a missing file or key keeps that default. The shell
-- applies changes live with `hyprctl eval` / `hyprctl setcursor`; this file
-- restores the saved values on start and on reload.

local json = require("lib.json")
local input = require("lib.input")

-- A reload drops the capture submap's Escape bind but not the submap:
-- never stay in it (Settings > Keyboard & Mouse key capture).
require("lib.binds").end_capture()

-- Hand-written input values, before any saved setting: the shell shows
-- them as defaults (Settings > Keyboard & Mouse).
input.export_defaults(input.snapshot())

local settings, err = json.read(os.getenv("HOME") .. "/.config/rice/settings.json")
if not settings then
    if err and not err:find("cannot open") then
        print("rice.lua: settings.json: " .. err)
    end
    input.gesture(true)
    return
end

-- Keyboard, pointer, touchpad and shortcuts (sparse: missing keys keep
-- config/input.lua and config/binds.lua).
-- A bad value must not stop the blocks below it.
local function guarded(what, f, ...)
    local ok, err = pcall(f, ...)
    if not ok then print("rice.lua: " .. what .. ": " .. tostring(err)) end
end
guarded("input", input.apply_input, settings.input)
guarded("gesture", input.gesture, not (type(settings.input) == "table" and type(settings.input.touchpad) == "table"
    and settings.input.touchpad.swipeWorkspaces == false))
guarded("shortcuts", input.apply_shortcuts, settings.shortcuts)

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

-- System proxy (Settings > Network > Proxy, manual mode): the same
-- variables scripts/apply-proxy.sh writes to environment.d, for apps
-- started by Hyprland.
local proxy = (settings.network or {}).proxy or {}
if proxy.mode == "manual" then
    local function set_both(name, value)
        hl.env(name, value)
        hl.env(name:upper(), value)
    end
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
end
