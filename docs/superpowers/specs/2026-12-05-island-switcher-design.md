# Island theme and wallpaper switcher

## Intent
Switching theme or wallpaper only exists in the settings window and over IPC. The user wants a
switcher in the island: open it with a shortcut, browse a carousel, pick.

## Goals
- A carousel in the island with two tabs, Wallpaper and Theme, with a large focused item.
- Theme tab: the carousel shows theme families; a row of variant chips sits below it.
- Browsing changes nothing on the desktop. Enter (or a click on the focused item) applies.
  Esc closes without applying.

## Non-goals
- Live preview of any kind.
- Changes to the settings pages (transition, fit and monitor options stay there).
- Search, folders, slideshow.
- The tracked files that theming rewrites (`gtk.css`, `kitty.conf`, ...). Handled separately,
  together with the default configuration for GitHub.

## Anti-goals
- A second apply path: use `Wallpaper.apply` and `Theme.set` only.

## Approaches
1. **New island mode (chosen).** Own view in `modules/switcher/`, IPC and shortcuts. The carousel
   gets the size it needs and the code stays isolated.
2. Tabs inside the launcher. Opening and keyboard handling already exist, but the launcher is
   built for search and lists.
3. A control center tab. More steps to reach it, and the dashboard size limits the carousel.

## Design
- New mode `switcher` in `modules/bar/Island.qml`, handled like `launcher`: interactive, takes the
  keyboard, closes on Esc, on its shortcut and on a click outside. Password and pairing prompts
  keep priority.
- IPC `qs ipc call switcher toggle|open <wallpaper|theme>` on the focused screen, as the launcher
  does.
- Keys: Left/Right and scroll move; Up/Down change the theme variant; Tab switches tabs; Enter
  applies and closes; Esc closes. A click on a side item focuses it, a click on the focused item
  applies it.
- Opening focuses the current wallpaper or theme. Wallpapers come from `Wallpaper.model` with
  `Wallpaper.thumbnail`; the focused item may load a larger image. Theme cards are drawn from
  `Theme.available[].variants[].palette`.
- While a render is running (`Wallpaper.busy`), a new wallpaper apply is not accepted; the view
  shows it and stays open.
- Empty wallpaper folder: a short message with the folder path.

## Builder's calls (not discussed, check these)
- Shortcuts: SUPER+W opens Wallpaper, SUPER+SHIFT+W opens Theme, registered through `lib/binds.lua`
  so they show up and can be edited in settings. Confirm both are free.
- Sizes, motion and spacing come from `Appearance` tokens; motion is off in game mode.
- The focus moves to the variant matching the current mode when the focused family changes.
- Index and variant logic goes in a plain JS file with a test in `tests/qml/`.

## Verification
`tests/qml` logic test, IPC open plus screenshots of both tabs, `qs log` and
`hyprctl configerrors` clean. Keyboard, scroll and click behavior need a manual test by the user.
