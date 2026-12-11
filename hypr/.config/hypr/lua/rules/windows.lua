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

-- Quickshell settings window: floating and centered. Its size comes from
-- Appearance.settings in the shell config (the window asks for it).
hl.window_rule({
    name   = "atol-settings",
    match  = { title = "^Atol Settings$" },
    float  = true,
    center = true,
})

-- Picture-in-Picture video (Firefox, Chromium-based browsers): floats, stays
-- on every workspace, keeps its aspect ratio, top right corner.
hl.window_rule({
    name              = "pip",
    match             = { title = "^(Picture.?in.?[Pp]icture)$" },
    float             = true,
    pin               = true,
    keep_aspect_ratio = true,
    border_size       = 0,
    move              = "(monitor_w-window_w-40) (monitor_h*0.04)",
})

-- The webcam picture shown while recording (services/Capture.qml): a small
-- floating window in the bottom right corner, on every workspace, that never
-- takes the keyboard.
hl.window_rule({
    name             = "atol-webcam",
    match            = { class = "^atol-webcam$" },
    float            = true,
    pin              = true,
    no_initial_focus = true,
    keep_aspect_ratio = true,
    border_size      = 0,
    move             = "(monitor_w-window_w-30) (monitor_h-window_h-30)",
})

-- Dialogs float and center instead of splitting the tile. The GTK portal
-- only ever shows dialogs (file pickers, screen share, permissions); the
-- titles catch the native GTK file choosers apps open themselves. Titles are
-- exact so a browser tab never matches.
hl.window_rule({
    name   = "portal-dialogs",
    match  = { class = "^xdg-desktop-portal-gtk$" },
    float  = true,
    center = true,
})

hl.window_rule({
    name   = "file-dialogs",
    match  = { title = "^(Open File|Open Files|Open Folder|Select Folder|Select File|Save File|Save As|Save|Save Image|File Upload|Enter name of file to save to…)$" },
    float  = true,
    center = true,
})

-- Small utility apps float and center at the size they ask for.
hl.window_rule({
    name   = "utility-apps",
    match  = { class = "^(atolcalc|org\\.pulseaudio\\.pavucontrol|pavucontrol|\\.?blueman-manager(-wrapped)?|nm-connection-editor|org\\.gnome\\.Calculator|qalculate-gtk|org\\.gnome\\.NautilusPreviewer)$" },
    float  = true,
    center = true,
})
