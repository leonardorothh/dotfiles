# Settings: Wallpaper section (phase 2c)

## Intent
The user wants to adjust wallpaper transition, resize mode and fit from the settings window, and to have per-monitor wallpapers even though the laptop has one monitor (eDP-1), so the feature is ready for an external display.

## Goals
- Wallpaper page in the settings window: gallery, random, add images, fit (resize mode, crop gravity, fill color, filter), transition (type, duration, fps, test button).
- Per-monitor wallpapers with a "mirror on all monitors" mode (default on).
- Palette source: one chosen output (default: the output with the bar); changing its wallpaper re-renders matugen, changing others only changes the image.

## Non-goals
- Scheduling / slideshow, video or animated wallpapers.
- Sound and Power sections (later sub-phases 2a, 2b).
- Multi-monitor palettes.

## Anti-goals
- Changing the matugen/theme pipeline rules: matugen still only provides accents, rendered with `--import-json`.
- Committing wallpapers or caches.

## Approaches
1. **Service calls `awww img` directly, matugen only generates colors (chosen).** `Wallpaper.apply(path, outputs)` builds the `awww img` command from `Settings.wallpaper`; matugen runs without `[config.wallpaper]` (as the "accent off" path already does) when the target includes the color-source output. Per-output control, configurable flags.
2. Build the matugen `[config.wallpaper] command` with the flags. Rejected: the block is global, no per-output `-o`.

## Design
- `Settings.wallpaper`: `mirror` (bool, true), `colorSource` (output name, "" = first output), `resize` (crop|fit|stretch|no), `cropGravity`, `fillColor`, `filter`, `transition` (type, duration, fps), `outputs` (map output -> path, used when mirror is off).
- `Wallpaper` service: `outputs` from `awww query` (name, size, current image), `apply(path, outputs)`, test transition, add images (copy into `Config.wallpaper.directory`). Matugen re-render only when the color-source output changed. A theme switch re-renders the color-source wallpaper.
- Remove the hard-coded transition from `matugen/config.toml` `[config.wallpaper]` and make `Theme.matugenCommand` always use the config copy without it.
- UI `modules/settings/WallpaperPage.qml`, reusing `SettingsCard`, `SettingRow`, `Segmented`, `StepSlider`, `Dropdown`. Mirror toggle, monitor dropdown and color-source row only when 2+ outputs exist. Changes apply on click (no Save/Revert bar).
- Transition types come from the `awww img --help` list. IPC `wallpaper set <path>` keeps working (applies to the mirror/all or the color source).

## Left to the builder
Exact layout tokens (`Appearance.settings`), file picker for "add images" (zenity/kdialog or a drop folder, whichever is installed), Hyprland start-up restore of per-output images.

## Verification
`awww query`, screenshots, `qs log` clean. Not verifiable here: 2+ monitor behavior (only eDP-1).
