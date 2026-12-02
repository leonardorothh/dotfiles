# Settings store: one organized source for the shell and Hyprland

Date: 2026-12-02. Status: draft, waiting for the user's approval.

## Why

Today a desktop value can live in three places: a literal in a hand-written
Hyprland Lua file (`theme/appearance.lua`, `config/input.lua`), the shell's
single `~/.config/rice/settings.json`, and a Lua string built inside a QML
service for the live preview. `config/rice.lua` overlays the JSON on top of
the literals, mixing blur, cursor env, proxy env, input and shortcuts in one
file; `Look.qml` repeats the blur/shadow mapping; `lib/input.lua` has to
snapshot the hand-written values (`hl.get_config`) into
`~/.cache/rice/input-defaults.json` so the shell can show them as defaults.

The user finds this messy and wants the Hyprland files to stop holding
hard-coded values: they read from a global folder of organized files that the
Settings window updates. Phase 4b (Windows/Hyprland: gaps, rounding, borders,
opacity, animations) would otherwise add three more edits per key.

## Goals

- One folder of settings files, one file per domain, readable and editable by
  hand.
- Every tunable Hyprland value has its default in a versioned defaults file,
  not as a literal in Lua.
- One mapping from a settings key to a Hyprland option, used both at
  Hyprland start and for the live preview. QML never builds `hl.config` Lua
  strings by hand again.
- The shell reads the defaults directly: the `input-defaults.json` snapshot
  goes away.
- Adding a Hyprland setting in 4b = one defaults entry + one mapping row +
  the UI control.

## Non-goals

- No new settings or UI in this work: same pages, same behavior.
- Binds stay in `config/binds.lua` through `lib/binds.lua` (it is a catalog
  of actions, not values); saved overrides keep working as now.
- Env, monitors, window/layer rules, autostart, animation curves stay Lua
  (structure, not values). Monitors become settings in phase 5.
- Generated colors (`theme/colors.lua`) stay as they are.

## Anti-goals

- A changed value that the user cannot trace to one file.
- Losing the user's current saved settings in the move.
- Hyprland failing to start because a settings file is missing or broken:
  it must fall back to the defaults and log.

## Decisions

- **Approach A** (picked by the user): JSON per domain + one registry in Lua.
- **Versioning** (my call, the user did not answer; easy to change later):
  defaults in the repo, the user's changes local in `~/.config/rice/settings/`
  (outside git, as `settings.json` is today).

### Layout

```
rice/.config/rice/defaults/          (repo, stowed to ~/.config/rice/defaults)
  hyprland.json     general, decoration, dwindle, master, scrolling, misc,
                    animations.enabled: every value now literal in
                    theme/appearance.lua and theme/animations.lua
  input.json        everything now literal in config/input.lua, in the
                    settings key names the shell uses (layouts, repeatRate,
                    touchpad.tapToClick, ...) plus the values the snapshot
                    used to recover: extraOptions (kb_options other than
                    Caps Lock / switching), followMouseMode (1|2|3), devices
                    (the per-device blocks)
~/.config/rice/settings/             (local, written by the shell)
  profile.json weather.json idle.json theme.json appearance.json
  wallpaper.json power.json network.json input.json shortcuts.json
  (later: hyprland.json for phase 4b)
```

User files are sparse: only what the user changed. Effective value =
defaults deep-merged with the user file. Domains with no defaults file in
`defaults/` (profile, weather, idle, theme, wallpaper, power, network,
appearance) keep their defaults in the QML `JsonAdapter`, as now.

### Hyprland side

- `lua/lib/settings.lua` (new): loads defaults + user files, deep-merges,
  exposes `get("domain.key.path")`, and holds the **registry**: rows of
  `{ key, hyprland path, to_hypr, from_hypr }` (generalizing the `SIMPLE`
  table in `lib/input.lua`). Functions: `apply(domain)` re-reads the files
  and applies the whole domain; `preview(domain, values)` applies a draft
  table without writing anything. Both are called by the shell through
  `hyprctl eval`.
- `theme/appearance.lua`, `theme/animations.lua` (the `enabled` value),
  `config/input.lua` stop holding literals: they call
  `settings.apply("hyprland")` / `settings.apply("input")` (or are folded
  into one `config/settings.lua` that applies every domain in order).
  Colors still come from `theme/colors.lua`.
- `lib/input.lua` keeps only what is input-specific (layouts/variants,
  kb_options assembly, Caps Lock, keymap layout restore, gesture, shortcut
  overrides); its `snapshot()` / `export_defaults()` are removed.
- `config/rice.lua` is removed. Its parts move: blur/shadows become registry
  rows of the `appearance` domain; cursor env and proxy env become small
  appliers in `lib/settings.lua` (env vars, not `hl.config`); the capture
  submap reset moves to `lib/binds.lua`'s load path.
- A missing or broken user file: log one line, use the defaults. A missing
  defaults file: log, and Hyprland's own defaults apply.

### Shell side

- `Settings.qml`: one `FileView` + `JsonAdapter` per domain file. The public
  API stays `Settings.<domain>.<key>`, so callers do not change. `input`
  merges `defaults/input.json` under the user file for reading; writes go to
  the sparse user file only.
- New `Settings.defaults(domain)` (or a small `Defaults` service) reads
  `~/.config/rice/defaults/*.json` with `watchChanges`. `Input.qml` reads its
  base values there instead of `~/.cache/rice/input-defaults.json`.
- `Look.qml` and `Input.qml` preview through
  `hyprctl eval 'require("lib.settings").preview(...)'` and, after Save,
  `apply(...)`. The hand-built `hl.config` string in `Look.qml` goes away.
- Matugen's `post_hook = "hyprctl reload"` keeps working: the reload re-reads
  the files; the services keep re-sending an unsaved draft after
  `configreloaded`, as they do now.

### Migration

On the first start of the new shell: if `~/.config/rice/settings.json`
exists and `~/.config/rice/settings/` does not, split it per domain into the
new folder and rename the old file to `settings.json.migrated`. Hyprland only
reads the new folder; until the shell has run once after the update,
Hyprland uses the defaults (acceptable: one start). The `input` domain is
already sparse and moves as is.

## Approaches considered

- **A. JSON per domain + Lua registry** (picked): one mapping, JSON that both
  QML and Lua already parse, defaults visible to both.
- **B. Shell generates Lua files** that Hyprland requires: readable in Lua,
  but QML becomes a Lua code generator, fragile, and the mapping still
  lives in two languages.
- **C. Keep one `settings.json`, add only the registry**: smallest change,
  but not the organized folder the user asked for.

## Verification

- Hyprland effective options identical before and after (dump
  `hyprctl getoption` for every registry key and every former literal; same
  57 binds).
- Lua tests extended (`tests/hypr/*_spec.lua`, fake `hl`): merge, registry
  round trip, broken user file falls back, migration.
- Live: blur/shadows preview + save, input preview/revert/save,
  `hyprctl reload`, matugen run, shell restart; `hyprctl configerrors` empty,
  `qs log` clean.
- Migration on a copy of the real `settings.json`, then on the real one.

## Left to the builder

- Exact registry row format and whether `config/settings.lua` replaces the
  per-file `apply` calls.
- How `JsonAdapter` handles the sparse `input` / future `hyprland` domains
  (plain `var` object as `input` is today is fine).
- Deep-merge rules for arrays (replace, never merge element by element).
