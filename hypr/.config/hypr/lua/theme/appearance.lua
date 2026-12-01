-- ~/.config/hypr/lua/theme/appearance.lua
local colors = require("theme.colors")

hl.config({
    general    = {
        gaps_in          = 2,
        gaps_out         = 4,
        border_size      = 2,
        resize_on_border = false,
        allow_tearing    = false,
        layout           = "dwindle",
        col              = {
            active_border   = colors.active_border,
            inactive_border = colors.inactive_border,
        },
    },
    decoration = {
        rounding         = 10,
        rounding_power   = 2,
        active_opacity   = 1.0,
        inactive_opacity = 1.0,
        shadow           = {
            enabled      = true,
            range        = 4,
            render_power = 3,
            color        = colors.shadow,
        },
        blur             = {
            enabled           = true,
            size              = 6,
            passes            = 3,
            new_optimizations = true,
            ignore_opacity    = false,
            vibrancy          = 0.1696,
        },
    },
    dwindle    = { preserve_split = true },
    master     = { new_status = "master" },
    scrolling  = { fullscreen_on_one_column = true },
    misc       = {
        force_default_wallpaper = -1,
        disable_hyprland_logo   = false,
        -- If the shell (Quickshell lockscreen) dies while locked, a new
        -- `qs` can take the lock over instead of the session staying stuck.
        allow_session_lock_restore = true,
    },
})
