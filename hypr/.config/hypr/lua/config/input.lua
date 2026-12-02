-- ~/.config/hypr/lua/config/input.lua

hl.config({
    input = {
        kb_layout    = "br",
        kb_variant   = "",
        kb_model     = "",
        kb_options   = "",
        kb_rules     = "",
        follow_mouse = 1,
        sensitivity  = 0,

        touchpad     = {
            natural_scroll = false,
            middle_button_emulation = false,
        },
    },
})

-- The 3-finger workspace swipe lives in lib/input.lua (registered by
-- config/rice.lua) so the Settings window can turn it off.

-- Specific settings for devices
hl.device({
    name        = "epic-mouse-v1",
    sensitivity = -0.5,
})
