# Settings store Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace `~/.config/rice/settings.json` + hard-coded Hyprland literals + `config/rice.lua` with a folder of per-domain settings files over versioned defaults, read by one Lua registry and by the shell.

**Architecture:** Defaults live in the repo (`rice/.config/rice/defaults/*.json`, stowed). The shell writes sparse per-domain files to `~/.config/rice/settings/<domain>.json`. Hyprland's new `lib/settings.lua` deep-merges both and maps keys to `hl.config` / `hl.env` through one registry, at start and live (`hyprctl eval`). QML services stop building `hl.config` strings.

**Tech Stack:** Hyprland Lua config (Lua 5.5), Quickshell 0.3.2 QML (`FileView`, `JsonAdapter`, `Process`), python3 (migration script), GNU Stow.

**Spec:** `docs/superpowers/specs/2026-12-02-settings-store-design.md`

## Global Constraints

- Defaults path: `~/.config/rice/defaults/` (stow package `rice`). User path: `~/.config/rice/settings/`. Domains: `profile weather idle theme appearance wallpaper power network input shortcuts`.
- User files are sparse. Merge = defaults deep-merged with the user file; arrays and non-table values replace, never merge element by element.
- A missing/broken user file logs one line (`settings.lua: <domain>: <error>`) and uses the defaults; a missing defaults file logs and leaves Hyprland's own values. Hyprland never errors out of the config because of settings.
- Public QML API unchanged: `Settings.<domain>.<key>`, `Settings.input` assignable, `Settings.loaded`.
- No new settings, no UI changes. Binds stay in `config/binds.lua`; env, monitors, rules, autostart, animation curves stay Lua. `theme/colors.lua` stays generated.
- Comments, code and commits in English; conventional commits (`feat(hypr): ...`, `refactor(quickshell): ...`); end commits with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Lua tests run from the repo root: `lua tests/hypr/<name>_spec.lua`, fake `hl` in `tests/hypr/stub.lua`.
- Shell restart: `pkill -x qs; qs -d`. Log: `qs log`. Hyprland check: `hyprctl configerrors` empty.

## Review Focus

- A user file value of the wrong type (`"blur": "6"`, `"rounding": null`): that key is skipped with a log line and the default applies; other keys still apply. Test in Task 2.
- A user file that is not valid JSON (half-written by hand): whole domain falls back to defaults, one log line, Hyprland starts. Test in Task 1.
- `rice` package not restowed, so `~/.config/rice/defaults/` is missing: Hyprland keeps its built-in values, logs once, does not crash. Test in Task 1, which also restows `rice`.
- A list setting shorter in the user file than in defaults (`layouts` one entry vs two; proxy `ignore` emptied): the user list wins whole. Test in Task 1.
- `hyprctl reload` (matugen post_hook) while a Look or Input draft is unsaved: the draft is re-sent after `configreloaded`, as today. Checked live in Task 5.

---

### Task 0: Baseline of effective Hyprland values

**Files:** none in the repo; output to the session scratchpad.

- [ ] **Step 1:** Dump every option the defaults will cover, before any change: for each of `general:gaps_in general:gaps_out general:border_size general:resize_on_border general:allow_tearing general:layout decoration:rounding decoration:rounding_power decoration:active_opacity decoration:inactive_opacity decoration:shadow:enabled decoration:shadow:range decoration:shadow:render_power decoration:blur:enabled decoration:blur:size decoration:blur:passes decoration:blur:new_optimizations decoration:blur:ignore_opacity decoration:blur:vibrancy dwindle:preserve_split master:new_status scrolling:fullscreen_on_one_column misc:force_default_wallpaper misc:disable_hyprland_logo misc:allow_session_lock_restore animations:enabled` and every `input:*` key in `lib/input.lua`'s `SIMPLE` plus `input:kb_layout input:kb_variant input:kb_model input:kb_options input:kb_rules`, run `hyprctl getoption <key> -j` into `<scratchpad>/baseline-options.json`. Also `hyprctl binds -j > <scratchpad>/baseline-binds.json`, `hyprctl devices -j`, and `hyprctl getenv`-equivalent: `cat /proc/$(pgrep -x Hyprland)/environ | tr '\0' '\n' | grep -E 'XCURSOR|HYPRCURSOR|_proxy|_PROXY'`.
- [ ] **Step 2:** Copy `~/.config/rice/settings.json` to `<scratchpad>/settings.json.orig` (the migration test input and the rollback).

### Task 0b: Migration script (first, so the Lua tasks see the real saved values)

**Files:**
- Create: `quickshell/.config/quickshell/scripts/migrate-settings.py`
- Test: `tests/migrate_settings_test.sh`

**Interfaces:**
- Produces: `python3 -I scripts/migrate-settings.py [--rename] <old settings.json> <new dir>`. Exit 0 and does nothing when `<new dir>` exists or `<old>` is missing. Otherwise writes `<new dir>/<domain>.json` for each top-level key of the old file (atomic: write to `.tmp`, `os.replace`), pretty-printed with 4 spaces and sorted keys (like FileView). With `--rename`, renames `<old>` to `<old>.migrated` after all files are written.

- [ ] **Step 1:** Write `tests/migrate_settings_test.sh` (temp dir, uses `<scratchpad>/settings.json.orig` copied into it): split produces one file per domain, `input.json` equals the old `input` object, re-run is a no-op, missing old file → exit 0 no dir, `--rename` leaves `settings.json.migrated`.
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. **Step 4:** Run → PASS.
- [ ] **Step 5:** Run it once on the machine without `--rename`: `python3 -I quickshell/.config/quickshell/scripts/migrate-settings.py ~/.config/rice/settings.json ~/.config/rice/settings`. The old file stays, so the running shell and `config/rice.lua` are unaffected.
- [ ] **Step 6:** Commit `feat(quickshell): add settings.json migration script`.

### Task 1: Defaults files and `lib/settings.lua` loader

**Files:**
- Create: `rice/.config/rice/defaults/hyprland.json`, `rice/.config/rice/defaults/input.json`
- Create: `hypr/.config/hypr/lua/lib/settings.lua`
- Test: `tests/hypr/settings_spec.lua`

**Interfaces:**
- Produces: `settings.load(domain: string) -> table` (merged; cached per domain until `settings.reload(domain)`); `settings.get(path: "domain.a.b") -> any`; `settings.merge(base: table, over: table) -> table` (pure); `settings.paths = { defaults = HOME.."/.config/rice/defaults", user = HOME.."/.config/rice/settings" }` (HOME read at call time, so tests can redirect it).
- `defaults/hyprland.json` keys use Hyprland's own option tree, exactly the values now literal in `theme/appearance.lua` (minus the `col` / shadow `color` entries, which stay with `theme/colors.lua`) plus `animations.enabled: true`. `defaults/input.json` uses the shell's settings keys: `layouts: [{"layout":"br","variant":""}]`, `switchKeys: ""`, `capsLock: "normal"`, `extraOptions: []`, `kbModel: ""`, `kbRules: ""`, `followMouse: true`, `followMouseMode: 1`, `sensitivity: 0`, `touchpad: {naturalScroll: false, middleButtonEmulation: false, swipeWorkspaces: true}`, `devices: [{"name":"epic-mouse-v1","sensitivity":-0.5}]`, plus every other `SIMPLE` key at Hyprland's current value from the Task 0 baseline (so the shell shows a real default for each).

- [ ] **Step 1: Write failing tests** in `tests/hypr/settings_spec.lua` (helper writes a temp HOME with `defaults/` and `settings/`):
  - `merge keeps defaults and overrides leaves`: `merge({a=1,t={x=1,y=2}}, {t={y=3}})` → `a==1, t.x==1, t.y==3`.
  - `arrays replace whole`: defaults `layouts` two entries, user one → `#load("input").layouts == 1`.
  - `missing user file uses defaults`: `get("hyprland.general.gaps_in") == 2`, no print.
  - `broken user file falls back and logs once`: user `hyprland.json` = `{"general":` → `get("hyprland.general.gaps_in") == 2` and exactly one print matching `^settings.lua: hyprland:`.
  - `missing defaults dir logs and returns user values only`: no `defaults/`, user `{"general":{"gaps_in":5}}` → `get(...) == 5`, one print.
  - `reload re-reads the file`: change user file after `load`, `reload("hyprland")`, new value seen.
- [ ] **Step 2:** `lua tests/hypr/settings_spec.lua` → FAIL (`module 'lib.settings' not found`).
- [ ] **Step 3:** Implement `lib/settings.lua` with `lib/json.read`. Write the two defaults files.
- [ ] **Step 4:** `lua tests/hypr/settings_spec.lua` → all pass; `lua tests/hypr/binds_spec.lua` and `lua tests/hypr/rice_spec.lua` still pass.
- [ ] **Step 5:** `stow -R rice`; `ls ~/.config/rice/defaults` shows both files. Commit `feat(hypr): add settings loader over versioned defaults`.

### Task 2: Registry, `apply` / `preview`, and Hyprland files without literals

**Files:**
- Modify: `hypr/.config/hypr/lua/lib/settings.lua`
- Create: `hypr/.config/hypr/lua/config/settings.lua` (applies every domain at start)
- Modify: `hypr/.config/hypr/lua/theme/appearance.lua` (keeps only the color keys from `theme.colors`), `hypr/.config/hypr/lua/theme/animations.lua` (drop `animations.enabled`), `hypr/.config/hypr/hyprland.lua` (require `config.settings` just before `config.rice`, so the old overlay still wins until Task 5 removes it)
- Test: `tests/hypr/settings_spec.lua`

**Interfaces:**
- Consumes: Task 1 `load/get/merge/reload`.
- Produces:
  - `settings.apply(domain) -> true` — `reload(domain)` then applies the merged domain.
  - `settings.preview(domain, values: table) -> true` — applies `merge(load(domain), values)` restricted to the keys present in `values`; writes nothing.
  - Registry row: `{ key = "appearance.blur", to = function(v, out) ... end }` where `to` fills an `hl.config` table `out` (or calls `hl.env`) and returns `false, reason` on a bad type. Domain `hyprland` needs no rows: its tree is passed to `hl.config` leaf by leaf, each leaf type-checked against the default's type.
  - Rows for `appearance`: `blur` (number → `decoration.blur.enabled = v > 0`, `size = max(1, floor(v))`), `shadows` (boolean → `decoration.shadow.enabled`), `cursorTheme`/`cursorSize` (the four `XCURSOR_*`/`HYPRCURSOR_*` env vars, as in `config/rice.lua` now).
  - Rows for `network`: `proxy` (manual mode → the `http_proxy`… env pairs, exact logic from `config/rice.lua:66-86`).
- Domain `appearance` and `network` have no defaults file: `load` returns the user file (absent keys apply nothing, matching today).

- [ ] **Step 1: Failing tests:**
  - `hyprland domain applies merged tree`: user `{"general":{"gaps_in":6}}` → one `hl.config` call whose `general.gaps_in == 6` and `general.gaps_out == 4`, `decoration.blur.passes == 3`.
  - `wrong type key skipped, others apply`: user `{"general":{"gaps_in":"6","gaps_out":8}}` → `gaps_in == 2`, `gaps_out == 8`, one print naming `general.gaps_in`.
  - `appearance blur 0 disables, size clamps to 1`; `shadows false`; `blur "6"` skipped with a print.
  - `cursor env set`: stub `hl.env` records; `cursorTheme "Bibata", cursorSize 30` → four env vars, size `"30"`.
  - `proxy manual sets both cases; mode none sets nothing`.
  - `preview applies only given keys`: `preview("hyprland", {decoration={rounding=4}})` → the `hl.config` table has `decoration.rounding == 4` and no `general` key.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Implement registry, `apply`, `preview`; `config/settings.lua` = `apply` for `hyprland`, `appearance`, `network` (input and shortcuts join in Task 3). Strip the literals from `theme/appearance.lua` / `theme/animations.lua`.
- [ ] **Step 4:** Tests pass (all three spec files). `hyprctl reload`; `hyprctl configerrors` empty; re-dump the Task 0 option list → identical to `baseline-options.json` (rice.lua still applies the old file, so blur/shadows/cursor match too).
- [ ] **Step 5:** Commit `feat(hypr): apply hyprland settings through one registry`.

### Task 3: Input from defaults, no snapshot

**Files:**
- Modify: `hypr/.config/hypr/lua/lib/input.lua`, `hypr/.config/hypr/lua/config/settings.lua`
- Delete: `hypr/.config/hypr/lua/config/input.lua` (and its `require` in `hyprland.lua`)
- Modify: `hypr/.config/hypr/lua/config/rice.lua` — drop the `snapshot`/`export_defaults`, input, gesture and shortcuts lines (now in `config/settings.lua`); blur, cursor and proxy stay until Task 5
- Modify: `tests/hypr/rice_spec.lua` → rename to `tests/hypr/input_spec.lua`, driving `config.settings` with the new folder layout
- Modify: `quickshell/.config/quickshell/services/Input.qml` (defaults source only)

**Interfaces:**
- Consumes: `settings.load("input")`, `settings.paths`.
- Produces: `input.apply_input(partial: table) -> true` (unchanged signature; base switch/caps/extra options and follow mode now come from `settings.load("input")` defaults: `switchKeys`, `capsLock`, `extraOptions`, `followMouseMode`); `input.apply_all()` — full merged input incl. `kbModel`, `kbRules`, `touchpad.middleButtonEmulation`, `hl.device` for each `devices` entry, gesture unless `touchpad.swipeWorkspaces == false`, then `apply_shortcuts(settings.load("shortcuts"))`. Registered in `config/settings.lua` for domains `input` and `shortcuts`. `snapshot()` and `export_defaults()` removed.
- `SIMPLE` gains `kbModel → kb_model`, `kbRules → kb_rules`, `touchpad.middleButtonEmulation → touchpad.middle_button_emulation`.

- [ ] **Step 1:** Port every test in `rice_spec.lua` except `defaults snapshot exported before saved values apply` to `input_spec.lua`, with the old "hand-written" base expressed as `defaults/input.json` content and saved values as `settings/input.json` / `settings/shortcuts.json`. Add: `full apply at start sends kb_layout br and device sensitivity -0.5` (from repo defaults), `extraOptions survive a caps change` (`extraOptions ["compose:ralt"]`, user `capsLock "esc"` → `kb_options` contains both).
- [ ] **Step 2:** Run `lua tests/hypr/input_spec.lua` → FAIL.
- [ ] **Step 3:** Implement; delete `config/input.lua`. In `Input.qml`, the `defaults` FileView reads `~/.config/rice/defaults/input.json` (keys `extraOptions`, `followMouseMode`, `devices`, `kbModel`, `kbRules` are not shown by the page; `_effective` passes them through untouched). Update the header comment at `Input.qml:14-19`.
- [ ] **Step 4:** All spec files pass. `hyprctl reload`; options re-dump identical to baseline; `hyprctl devices -j` shows epic-mouse sensitivity unchanged; restart shell, Keyboard & Mouse page shows the same defaults; `qs ipc call input set repeatRate 40`, `revert` → back to baseline.
- [ ] **Step 5:** Commit `refactor(hypr): read input defaults from the settings store`.

### Task 4: `Settings.qml` per-domain files

**Files:**
- Modify: `quickshell/.config/quickshell/services/Settings.qml`
- Create: `quickshell/.config/quickshell/services/SettingsFile.qml` only if it removes real repetition (one `FileView` with `atomicWrites`, `watchChanges`, coalesced write, `mkdir` on first write); otherwise inline.

**Interfaces:**
- Consumes: Task 0b script (run without `--rename`; Task 5 adds it).
- Produces: same public properties as now. Each domain backed by `~/.config/rice/settings/<domain>.json`. `JsonAdapter` domains keep their typed defaults and comments (moved verbatim). `input` stays `property var` read/written as plain JSON (sparse; file content = the object). `loaded` turns true only after the migration process exited and every domain file loaded or reported not-found.
- Startup order: run the migration `Process`, then set the `FileView` paths (bind `path` to `_migrated ? ... : ""`).

- [ ] **Step 1:** Implement. Keep every comment of the current `JsonAdapter` blocks; update the header comment to describe the folder and `defaults/`.
- [ ] **Step 2:** Verify: `rm -rf ~/.config/rice/settings` (the real old file is intact; the folder Task 0b made may by now differ from it only by values changed in the Settings window, so check first), restart shell → folder created, each file equals the old domain (`python3 -c` compare against `settings.json`); `qs log` clean. Change a value from the Settings window (Look radius, Save) → only `appearance.json` changes. Edit `idle.json` by hand → `Settings.idle` follows live. Delete `weather.json` → file recreated with defaults on next write, shell keeps working.
- [ ] **Step 3:** Commit `refactor(quickshell): split settings into per-domain files`.

### Task 5: Live paths, remove `config/rice.lua`, end-to-end

**Files:**
- Modify: `quickshell/.config/quickshell/services/Look.qml:184-210` — the timer calls `require("lib.settings").preview("appearance", {blur=..., shadows=...})` via `hyprctl eval`; after Save, `require("lib.settings").apply("appearance")`.
- Modify: `quickshell/.config/quickshell/services/Input.qml` — after save, `require("lib.settings").apply("input")` replaces any direct re-apply; live previews keep `apply_input(diff)`.
- Modify: `quickshell/.config/quickshell/services/Settings.qml` — migration with `--rename`.
- Delete: `hypr/.config/hypr/lua/config/rice.lua`; `hyprland.lua` requires only `config.settings` at the end, which also calls `require("lib.binds").end_capture()` first (moved from `rice.lua`).
- Modify: `tests/hypr/input_spec.lua` — the `a reload leaves the capture submap` test drives `config.settings`.
- Modify: `docs/rice-progress.md` — entry for this work, remove the "Remind the user" line from Next, gotchas learned.
- Modify: `.claude/skills/rice/SKILL.md` — one paragraph under Hyprland integration: values come from `defaults/` + `settings/` through `lib/settings.lua`; never add a literal to a hypr file for a tunable value.

- [ ] **Step 1:** Implement; `grep -rn "settings.json\|input-defaults\|config.rice\|config/rice.lua" hypr quickshell tests .claude docs/rice-progress.md` → only historical mentions in the progress doc.
- [ ] **Step 2:** All Lua specs pass; `tests/migrate_settings_test.sh` passes.
- [ ] **Step 3:** End to end on the machine: restore `<scratchpad>/settings.json.orig` to `~/.config/rice/settings.json`, `rm -rf ~/.config/rice/settings`, restart shell → `settings/` created, old file now `settings.json.migrated`. `hyprctl reload` → options, binds (`hyprctl binds -j`), env (`/proc/<pid>/environ` only changes after a Hyprland restart; check `hyprctl eval 'return os.getenv(\"XCURSOR_THEME\")'` or note it as checked on next login) equal to Task 0. Look: blur 0 preview → `decoration:blur:enabled` false, Revert → back; Save then `hyprctl reload` → kept. Input: repeat rate preview, then trigger matugen (`qs ipc call wallpaper reapply`) while unsaved → draft re-sent after reload; Revert → baseline. `hyprctl configerrors` empty, `qs log` clean.
- [ ] **Step 4:** Commit `refactor(hypr): drop rice.lua overlay for the settings store`, then `docs: record settings store`.
