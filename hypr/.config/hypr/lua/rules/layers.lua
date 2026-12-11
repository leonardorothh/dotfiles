-- ~/.config/hypr/lua/rules/layers.lua
-- layers.allow_new_top_layers_over_existing_fullscreen comes from the settings
-- store (~/.config/atol/defaults/hyprland.json).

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

-- Quickshell dynamic island: it animates itself, so skip Hyprland's layer
-- animation. Blur behind it: the surface is much larger than the island and
-- transparent around it, so ignore_alpha limits the blur to the island's own
-- (translucent) pixels.
hl.layer_rule({
  name = "atol-bar",
  match = {
    namespace = "atol-bar",
  },
  no_anim = true,
  blur = true,
  ignore_alpha = 0.2,
})

-- Quickshell dock: same treatment as the island.
hl.layer_rule({
  name = "atol-dock",
  match = {
    namespace = "atol-dock",
  },
  no_anim = true,
  blur = true,
  ignore_alpha = 0.2,
})

-- Keyboard shortcuts screen: it dims the whole screen, so no slide.
hl.layer_rule({
  name = "atol-keys",
  match = {
    namespace = "atol-keys",
  },
  no_anim = true,
  blur = true,
  ignore_alpha = 0.2,
})

-- Capture overlay: it shows a frozen picture of the screen, which must not
-- fade or slide in.
hl.layer_rule({
  name = "atol-capture",
  match = {
    namespace = "atol-capture",
  },
  no_anim = true,
})
