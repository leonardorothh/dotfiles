-- ~/.config/hypr/lua/theme/animations.lua

-- animations.enabled comes from the settings store
-- (~/.config/rice/defaults/hyprland.json).

local interval = 3
local curve    = "easeOut"

-- Bezier
hl.curve("default", { type = "bezier", points = { { 0, 1 }, { 0, 1 } } })
hl.curve("winIn", { type = "bezier", points = { { 0.1, 1.1 }, { 0.1, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("easeOut", { type = "bezier", points = { { 0.16, 1 }, { 0.3, 1 } } })

-- Windows
hl.animation({ leaf = "windows", enabled = true, speed = interval, bezier = curve, style = "slide" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = interval, bezier = curve, style = "popin 90%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.49, bezier = "linear", style = "popin 87%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = interval, bezier = curve, style = "slide" })

-- Border
hl.animation({ leaf = "border", enabled = true, speed = 5, bezier = curve })

-- Fade e Workspaces
hl.animation({ leaf = "fade", enabled = true, speed = 5, bezier = "default" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = curve, style = "slide" })

-- Layers
hl.animation({ leaf = "layers", enabled = true, speed = 4, bezier = "winIn", style = "popin 85%" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 4, bezier = "winIn", style = "popin 85%" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 2.5, bezier = "easeOut", style = "popin 90%" })
