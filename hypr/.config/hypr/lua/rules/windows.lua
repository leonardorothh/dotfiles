-- ~/.config/hypr/lua/rules/windows.lua

-- Ignore maximize requests from all apps. You'll probably like this.
hl.window_rule({
    name           = "suppress-maximize-events",
    match          = { class = ".*" },
    suppress_event = "maximize",
})

-- Fix some dragging issues with XWayland
hl.window_rule({
    name     = "fix-xwayland-drags",
    match    = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

-- Hyprland-run windowrule
hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },
    move  = "20 monitor_h-120",
    float = true,
})

-- Quickshell settings window: floating, centered, sized like
-- Appearance.settings (900x600) in the shell config.
hl.window_rule({
    name   = "rice-settings",
    match  = { title = "^Rice Settings$" },
    float  = true,
    size   = "900 600",
    center = true,
})

-- VS Code windowrule
hl.window_rule({
    name    = "vscode-opacity",
    match   = { class = "^(com\\.microsoft\\.VSCode|code)$" },
    opacity = "0.96",
})