# Settings layers, batch 1: generated files out of git

Spec: `docs/superpowers/specs/2026-12-05-settings-layers-design.md`. Branch: `feat/settings-layers`.

## Tasks

1. **Hyprland without `colors.lua`.** Test first: `tests/hypr/appearance_spec.lua`.
   `theme/appearance.lua` loads the generated colors with `pcall` and falls back to the neutral
   colors of the default dark theme.
2. **Clean render.** Test: `tests/scripts/clean_render_test.sh` renders every template into an
   empty `HOME` (post hooks removed) and checks each output exists.
3. **Render on start.** `Theme.matugenCommand("")` uses the theme's own accents. `Wallpaper`
   checks once, after settings and the wallpaper query are ready, and renders when an output is
   missing.
4. **Untrack.** `git rm --cached` the five generated files, add them to `.gitignore`. Turn
   `~/.config/starship.toml` into a real file and remove `starship/.config/starship.toml`.
5. **Verify on the machine.** Restart the shell, check `qs log`, delete one output and restart,
   switch theme there and back, `git status` stays unchanged, `hyprctl configerrors` is empty.
6. **Docs.** Update the rice skill and `docs/rice-progress.md`.
