-- ~/.config/hypr/lua/rules/layers.lua
hl.config({
    layers = {
        allow_new_top_layers_over_existing_fullscreen = true,
    },
})

hl.layer_rule({
  name = "slurp-noanim",
  match = {
    namespace = "selection",
  },
  no_anim = true,
})

hl.layer_rule({
  name = "hyprpicker-noanim",
  match = {
    namespace = "hyprpicker",
  },
  no_anim = true,
})

-- Quickshell dynamic island: it animates itself, so skip Hyprland's layer animation.
hl.layer_rule({
  name = "rice-bar-noanim",
  match = {
    namespace = "rice-bar",
  },
  no_anim = true,
})
