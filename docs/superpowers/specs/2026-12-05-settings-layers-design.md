# Settings layers: defaults, user, generated

Date: 2026-12-05. Status: approved.

## Goal

A clean clone of Atol Shell starts with good defaults on any machine, user changes never dirty
the repository, and a new default reaches every user who did not change that key.

## Layers

| Layer | Location | Written by | In git |
|---|---|---|---|
| Defaults | `~/.config/rice/defaults/<domain>.json` (stow package `rice`) | maintainer | yes |
| User settings | `~/.config/rice/settings/<domain>.json`, sparse | shell | no |
| User code | `~/.config/rice/user/*.lua`, optional | user | no |
| Generated | matugen outputs | matugen | no |
| State | `~/.local/state/rice/` (migration markers, backups) | scripts | no |

Load order in Hyprland: repository Lua, then the settings store, then `user/*.lua`. The user
code wins.

## Decisions

1. **Generated files leave git.** `theme/colors.lua`, both `gtk.css`, both
   `qt*ct/colors/rice.conf` and `starship.toml` are untracked and ignored; output paths stay.
   The `starship` stow package loses its file, so the template is the only source.
   A clean clone must work before the first render: `appearance.lua` falls back to built-in
   neutral colors when `colors.lua` is missing, and the shell renders the active theme on start
   when any output is missing.
2. **Every domain has a defaults file.** The values move from the `JsonAdapter` blocks in
   `Settings.qml` (and the copy in `Look.resetDefaults()`) to `rice/defaults/<domain>.json`.
   QML keeps the typed property names; values come from the files.
3. **Every user file is sparse.** One mechanism for all domains: effective = defaults
   deep-merged with user; the shell writes only keys that differ from the default. Lists and
   free maps (`apps`, `profiles`, `pinned`) are replaced whole, not merged. Unknown user keys are
   preserved. A broken user file is never overwritten.
4. **Migrations.** `rice/.config/rice/migrations/<unix time>-<name>.sh`, each run once, marker in
   `~/.local/state/rice/migrations/`. Run on shell start and by `system-update.sh`. A failed
   migration leaves no marker and runs again. The first one prunes user values equal to the
   default, after copying `settings/` to `~/.local/state/rice/backups/`.
5. **One base radius.** `appearance.radius` drives the shell and the windows.
   `appearance.linkWindowRadius` (default `true`) can be turned off, and then
   `hyprland.decoration.rounding` applies. Border size stays in `hyprland.general.border_size`,
   its only place.
6. **Default apps.** `defaults/apps.json` (`terminal`, `fileManager`, `browser`), read by the
   binds, `system-update.sh` and `Config.qml`. No settings page yet.
7. **No absolute home paths** in versioned files (`qt5ct.conf`, `qt6ct.conf`).
8. **Restore defaults** per domain: back up the user file, then remove it. Exposed as a button
   on the settings pages.

9. **Region domain.** `region` holds what depends on the person: weather city (empty by
   default) and temperature unit. Language, currency, date and number formats and time zone come
   from the system (`LANG`, `LC_*`, `timedatectl`) and are not copied; the domain stores only
   overrides. No `user-defaults.json`. IP geolocation runs only from a "Detect by IP" button.
   The `weather` domain is migrated into `region`, keeping the user's city. Only the structure
   and the weather part are built in this block.

## Open points to verify during implementation

- Whether `qt5ct`/`qt6ct` expand `$HOME` or `~` in `color_scheme_path`. If not, the first-start
  step writes the path.
- Other defaults that describe the author, not the product (monitor specific values).
- Whether any external tool rewrites a generated or versioned file at runtime (`qt*ct.conf`,
  `btop.conf`, VS Code `settings.json`).

## Out of scope

Install script, package list, "Default apps" page.

Decided here for the install script (task 3.7): the default machine name is `atol`. Only the
install script sets it: it asks for the name with `atol` filled in. The shell never changes the
hostname by itself; the user changes it in Settings > User (`user-profile.sh host`).

## Batches

Each batch ends working on this machine, with tests, and is committed on its own.

| # | Batch | Done when |
|---|---|---|
| 1 | Generated files out of git | wallpaper and theme changes leave `git status` clean; start without `colors.lua` works |
| 2 | Defaults files, sparse writing, migrations | user files hold only changes; editing a default changes the running shell |
| 3 | Atol defaults (see below) | a clean `HOME` starts as Atol Dark with the product's look, binds, rules, avatar and name; nothing in the defaults describes the author's machine |
| 4 | Base radius with window link | one slider moves shell and windows; unlinking restores the separate value |
| 5 | `apps.json` and home paths | changing the file changes the binds; no `/home/<user>` in versioned configs |
| 6 | `user/*.lua` layer | a user bind works after reload; a broken file prints one line and nothing else fails |
| 7 | Restore defaults | button restores a domain and leaves a backup |
| 8 | Region and weather | empty city shows "Choose city"; search and "Detect by IP" work; the current city survives |

## Batch 3: Atol defaults

Goal: the defaults describe the product, not the author's machine. Values live in
`defaults/*.json`; structure (binds, window and layer rules, autostart, env) stays in the versioned
Lua, with no literals, and the user changes it through the settings (`shortcuts.json` for binds).
Each task starts with the user's decisions and is done with them, one at a time.

| # | Task | Decision needed from the user | Done when |
|---|---|---|---|
| 3.1 | Audit | which items are product and which are personal | table of every Hyprland Lua file, defaults file and shell default: keep, move to defaults, or drop |
| 3.2 | Theme Atol Dark / Atol Light | the palette (surfaces, text, accents, ANSI), from the coral brand color | `themes/atol/{dark,light}.json` replace `default`; a migration moves `theme.json` from `default` to `atol`; every template renders |
| 3.3 | Complete Hyprland defaults | each value (gaps, border, decoration, animations and curves, layout, misc, cursor) | every option the config sets is in `defaults/hyprland.json` or `input.json`; no literal left in the Lua; a clean `HOME` gives the same desktop |
| 3.4 | Default binds | the final list and keys | `config/binds.lua` holds the product's set with stable ids; `binds_spec.lua` counts it; overrides still apply |
| 3.5 | Default window and layer rules | which rules are product (shell layers, dialogs, PiP) and which are personal apps | `rules/*.lua` keep only product rules |
| 3.6 | Default avatar | the image (from the Atol logo set or a new one) | shipped in the `rice` package; used when `profile.avatar` is empty and `~/.face` is missing |
| 3.7 | Default machine name | the name, and when to set it (first start only when the hostname is generic, or install script) | rule written and, if chosen, applied through `user-profile.sh host` |
| 3.8 | Default wallpaper and look | the wallpaper, accent source, fonts, icon and cursor themes, opacity | `defaults/wallpaper.json` and `appearance.json` set; the wallpaper is shipped |
| 3.9 | Clean start check | none | a throwaway `HOME` with empty `settings/` starts as Atol Dark with no warning in `qs log` or `hyprctl configerrors` |
