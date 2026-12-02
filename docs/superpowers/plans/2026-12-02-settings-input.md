# Settings Keyboard & Mouse Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Keyboard & Mouse settings page (keyboard, pointer, touchpad, global shortcuts) with live preview and Save / Revert, layered over the hand-written Hyprland Lua.

**Architecture:** A Lua helper `lib/binds.lua` registers every bind with an id and exports a catalog to `~/.cache/rice/binds.json`; `rice.lua` applies sparse `settings.input` and `settings.shortcuts` on start; the shell service `Input` keeps a draft, previews it through `hyprctl eval` calls into the same helper, and saves to `settings.json`. `InputPage.qml` edits the draft.

**Tech Stack:** Hyprland 0.57.2 Lua config (`hypr/.config/hypr/lua/`), Quickshell QML (`quickshell/.config/quickshell/`), plain `lua` 5.4 for unit tests of the Lua helper.

**Spec:** `docs/superpowers/specs/2026-12-02-settings-input-design.md`

## Global Constraints
- Code, comments, commits in English; no hex literals, sizes/fonts/colors from `Appearance` / `Colors`; commit only when the user asks.
- Hand-written Lua stays the base: an empty `settings.json` must give exactly today's behavior (57 binds, same keys; `kb_layout = "br"`, `follow_mouse = 1`, `sensitivity = 0`, touchpad `natural_scroll = false`, 3-finger horizontal workspace gesture on).
- Settings are sparse: only keys the user changed are written; removing a key returns to the Lua default.
- `settings.shortcuts.overrides` is an array `[{ id, keys?, disabled? }]`; `custom` is `[{ id, name, keys, action }]`, action `{ type: "exec", command } | { type: "shell", target, fn, args } | { type: "window", action, arg }`.
- Keys use Hyprland keysym syntax, modifiers ordered `SUPER + CTRL + ALT + SHIFT + <key>`; Esc and lone modifiers cannot be bound.
- Never leave Hyprland in the capture submap. Recovery for the user if it happens: `hyprctl dispatch 'hl.dsp.submap("reset")'` from a TTY or `hyprctl reload`.
- Do not register test gestures/binds without removing them (`hl.unbind`, or `hyprctl reload` for gestures).

## Review Focus
- Shell restarted while capturing: Hyprland must return to the default submap on `Input` start (test in Task 4).
- A saved override for an id that no longer exists in `binds.lua` (renamed by hand): skipped with a `print`, no config error, row not shown (test in Task 2).
- A custom bind whose keys equal a base bind's keys added by hand later in Lua: conflict shown in the list after reload, not silently both firing (test in Task 3: conflict listing).
- Revert after previewing a disabled base bind and a changed layout: both restored live without reload (test in Task 4).
- Malformed `settings.json` shortcut entry (missing `keys`, unknown action type): skipped, other entries still applied (test in Task 2).

---

### Task 1: Lua bind helper and binds.lua rewrite

**Files:**
- Create: `hypr/.config/hypr/lua/lib/binds.lua`
- Modify: `hypr/.config/hypr/lua/config/binds.lua` (all binds through the helper; ends with `B.export()`)
- Test: `tests/hypr/binds_spec.lua` (repo root, not stowed), run with a stub `hl`

**Interfaces:**
- Produces (module `require("lib.binds")`, one shared table in the Hyprland Lua state):
  - `B.bind(id: string, name: string, category: string, keys: string, dispatcher, opts?: table, meta?: { action: string, editable?: boolean, group?: string })` — calls `hl.bind(keys, dispatcher, opts + { description = name })`, records the entry. `editable` defaults to true; mouse/XF86/switch binds pass false.
  - `B.group(id, name, category, keysPattern, action)` — catalog-only entry for the workspace loops (`workspace.focus` "Go to workspace 1–10", `workspace.move` "Move window to workspace 1–10"), `editable = false`; the loop's individual binds use `B.bind` with `meta.group = id` and are omitted from the export.
  - `B.rebind(id, keys)`, `B.disable(id)`, `B.restore(id)` — live on base entries (unbind current keys, bind new keys with the stored dispatcher/opts).
  - `B.custom_bind(entry)` / `B.custom_unbind(id)` — entry as in Global Constraints; `window` actions map to `close`, `float` (toggle), `fullscreen`, `pseudo`, `workspace` (focus, arg n), `movetoworkspace` (arg n). Returns `false, reason` on unknown type or missing keys.
  - `B.current_keys(id) -> string|nil`, `B.export(path?)` — writes `~/.cache/rice/binds.json`: `[{ id, name, category, keys, action, editable }]` base defaults only, in declaration order.
  - `B.normalize(keys) -> string` — modifier order per Global Constraints, `MOD`/`$mod` not used, key name as written.
- Ids for existing binds: `app.terminal`, `app.files`, `shell.launcher`, `app.browser`, `shell.lock`, `shell.settings`, `screenshot.region`, `screenshot.edit`, `screenshot.window`, `window.close`, `window.float`, `window.pseudo`, `window.split`, `session.exit`, `focus.left|right|up|down`, `scratchpad.toggle`, `scratchpad.move`, `workspace.next`, `workspace.prev`, `mouse.drag`, `mouse.resize`, `media.*`, `brightness.up|down`, `power.lid_closed|lid_open|button`.

- [ ] **Step 1: Write failing tests** `tests/hypr/binds_spec.lua` with a stub `hl` that records `bind`/`unbind` calls and `hl.dsp.*` returning tagged tables. Assertions: registering `app.terminal` calls `hl.bind("SUPER + T", d, { description = "Open terminal" })`; `rebind("app.terminal", "SUPER + ALT + T")` unbinds `SUPER + T` then binds the new keys with the same dispatcher; `disable` then `restore` gives back `SUPER + T`; `normalize("SHIFT + SUPER + c") == "SUPER + SHIFT + c"`; `custom_bind({ id="c1", keys="SUPER + F9", action={ type="bogus" } })` returns `false`; `export` JSON has no grouped per-workspace entries and has `workspace.focus`.
- [ ] **Step 2: Run** `cd hypr/.config/hypr/lua && lua ../../../../tests/hypr/binds_spec.lua` — expected FAIL (module missing).
- [ ] **Step 3: Implement** `lib/binds.lua` (JSON writer may reuse `lib/json.lua` if it has an encoder, else a small encoder in the helper) and rewrite `config/binds.lua` through it. Keep every bind, key, and option exactly.
- [ ] **Step 4: Run tests** — expected PASS. Then live: `hyprctl reload`; `hyprctl configerrors` empty; `hyprctl binds -j | jq length` is 57 and every non-mouse bind has `has_description: true`; `~/.cache/rice/binds.json` exists; `hyprctl eval 'require("lib.binds").rebind("app.terminal","SUPER + ALT + T")'` moves the bind, `restore` brings it back.
- [ ] **Step 5: Commit** `feat(hypr): register binds through an id catalog helper`

### Task 2: rice.lua applies saved input and shortcuts; gesture moves

**Files:**
- Modify: `hypr/.config/hypr/lua/config/rice.lua`, `hypr/.config/hypr/lua/config/input.lua` (remove `hl.gesture`)
- Create: `hypr/.config/hypr/lua/lib/input.lua` (`apply_input(tbl)` mapping settings keys to `hl.config({ input = ... })`, `gesture(on)`)
- Test: `tests/hypr/rice_spec.lua`

**Interfaces:**
- Consumes: Task 1 helper.
- Produces: `settings.input` keys → Hyprland: `layouts` [{layout, variant}] → `kb_layout`/`kb_variant` joined by `,`; `switchKeys` + `capsLock` → `kb_options` joined by `,` (`capsLock`: `normal`→none, `ctrl`→`ctrl:nocaps`, `esc`→`caps:escape`, `off`→`caps:none`); `repeatDelay`→`repeat_delay`; `repeatRate`→`repeat_rate`; `numlock`→`numlock_by_default`; `sensitivity`; `accelProfile` (`adaptive|flat`)→`accel_profile`; `scrollFactor`→`scroll_factor`; `naturalScroll`; `leftHanded`→`left_handed`; `followMouse` (bool)→`follow_mouse` 1|0; `touchpad.{naturalScroll,tapToClick,disableWhileTyping,clickMethod}`→`touchpad.{natural_scroll,tap-to-click,disable_while_typing,clickfinger_behavior}`; `touchpad.swipeWorkspaces` (default true) → 3-finger gesture registered or not. Check each option name with `hyprctl getoption input:<name>` before using it; record any rename in the ledger.
- `lib/input.lua` is also called live by the shell: `require("lib.input").apply_input({...})`.

- [ ] **Step 1: Failing tests:** empty settings → `hl.config` not called for input, gesture registered once, no bind changes; `{input={repeatRate=40, layouts={{layout="br"},{layout="us",variant="intl"}}}}` → `kb_layout="br,us"`, `kb_variant=",intl"`, `repeat_rate=40`, and nothing else; override `{id="app.terminal", disabled=true}` → unbind `SUPER + T`; override for unknown id `app.gone` → skipped, a `print` mentions it; custom entry missing `keys` and one with `type="bogus"` → both skipped, a valid custom entry after them is bound.
- [ ] **Step 2: Run** `lua tests/hypr/rice_spec.lua` — FAIL.
- [ ] **Step 3: Implement**; `rice.lua` keeps its existing blocks and adds input + shortcuts after them.
- [ ] **Step 4: Run tests** — PASS. Live: with no `input`/`shortcuts` keys, `hyprctl reload` → `hyprctl configerrors` empty, `hyprctl devices` layout `br`, 3-finger gesture still works (user check later; at least `hyprctl` shows no error). Temporarily add `"input": {"repeatRate": 40}` to `~/.config/rice/settings.json`, reload, `hyprctl getoption input:repeat_rate` → 40; remove it, reload → 25.
- [ ] **Step 5: Commit** `feat(hypr): apply saved input settings and shortcut overrides`

### Task 3: Settings keys and Input service (draft, preview, save, conflicts, IPC)

**Files:**
- Modify: `quickshell/.config/quickshell/services/Settings.qml` (`input` and `shortcuts` JsonObjects + aliases; every input key nullable/“unset” so storage stays sparse — use `var` properties defaulting to `undefined` or a `JsonObject` with `property var values: ({})` if `JsonAdapter` drops undefined poorly; pick one, ledger it)
- Create: `quickshell/.config/quickshell/services/Input.qml`
- Modify: `shell.qml` if services need instantiation

**Interfaces:**
- Consumes: Task 1 catalog file and helper functions, Task 2 `lib/input.lua`.
- Produces (`Input` singleton):
  - `catalog: var` (from `binds.json`, FileView watched), `layoutsAvailable: var` (`[{layout, variant, description}]` parsed once from `/usr/share/X11/xkb/rules/evdev.xml`), `hasTouchpad: bool` (`hyprctl devices -j` mice with "touchpad" in the name).
  - `value(key) -> any` (draft, else saved, else live Hyprland value read at start via `hyprctl getoption -j`), `set(key, value)`, `resetKey(key)`; keys as in Task 2 (dot path for touchpad, e.g. `touchpad.tapToClick`).
  - `shortcuts: var` — merged list `[{ id, name, category, keys, defaultKeys, action, editable, disabled, custom }]`, draft applied.
  - `setKeys(id, keys)`, `disable(id)`, `resetShortcut(id)`, `addCustom(name, keys, action) -> id`, `updateCustom(id, name, keys, action)`, `removeCustom(id)`.
  - `conflictFor(keys, exceptId) -> { id, name } | null` (normalized compare against all active binds incl. read-only), `normalize(keys) -> string` (same rule as Lua).
  - `dirty: bool`, `save()`, `revert()`; `needsReload: bool` (true when `touchpad.swipeWorkspaces` changed; `save()` runs `hyprctl reload` then).
  - Capture: `beginCapture()`, `endCapture()`, `capturing: bool`; submap `rice_capture` defined via eval with no binds; `endCapture` always dispatches submap reset; on service start dispatch reset unconditionally; 15 s timeout.
  - IPC target `input`: `get(key)`, `set(key, value)` (value JSON-parsed), `save()`, `revert()`, `dirty()`; target `shortcuts`: `list()` (JSON), `set(id, keys)`, `disable(id)`, `reset(id)`, `add(name, keys, command)` (exec action).
- Preview calls go through one `eval(lua: string)` runner (argv `hyprctl eval <code>`, log failures); strings embedded in Lua are escaped with `%q`-equivalent quoting in JS.

- [ ] **Step 1:** Add Settings keys and the service. Verify via IPC: `qs ipc call input set repeatRate 40` → `hyprctl getoption input:repeat_rate` 40, `dirty` true; `revert` → 25; `set` + `save` → `settings.json` has only `"input": {"repeatRate": 40}`; `hyprctl reload` keeps 40; reset key + save → key removed.
- [ ] **Step 2:** Shortcuts via IPC: `shortcuts set app.terminal "SUPER + ALT + T"` moves it live; `shortcuts disable window.pseudo` removes it from `hyprctl binds`; `revert` restores both; `add "Probe" "SUPER + F9" "notify-send probe"` then `save` + `hyprctl reload` keeps it; `list` shows it with `custom: true`; remove it and save.
- [ ] **Step 3:** Conflicts: `conflictFor("SUPER + T", "")` → `app.terminal`; `conflictFor("SHIFT + SUPER + s", "")` → `scratchpad.move`; a read-only one (`SUPER + mouse:272`) is found. Add a bind by hand to `binds.lua` with the same keys as a saved custom → `list` marks both `conflict: true`. Remove the hand bind after.
- [ ] **Step 4:** Capture safety: `beginCapture` → `hyprctl eval` submap check shows `rice_capture`; `pkill -x qs; qs -d` → submap back to default within start. Timeout path returns to default after 15 s. Log clean.
- [ ] **Step 5: Commit** `feat(quickshell): add input service with shortcut overrides`

### Task 4: InputPage and registration

**Files:**
- Create: `quickshell/.config/quickshell/modules/settings/InputPage.qml`, `modules/settings/ShortcutEditor.qml`, `components/KeyChips.qml`
- Modify: `modules/settings/SettingsWindow.qml` (`input` section `ready: true`, page component, save bar wired to `Input.dirty`/`save`/`revert`; closing the window calls `Input.revert()` like `Look`)

**Interfaces:**
- Consumes: Task 3 `Input` API, existing `SettingsCard`, `SettingRow`, `Toggle`, `StepSlider`, `Segmented`, `Dropdown`, `TextField`.
- Produces: `KeyChips { keys: string }` renders `SUPER + SHIFT + C` as chips (Super, Shift, C).

- [ ] **Step 1:** Cards per the spec sketch: Keyboard (layouts list with remove and filterable Dropdown to add, switch keys Dropdown — options `grp:alt_shift_toggle`, `grp:win_space_toggle`, `grp:ctrl_shift_toggle`, `grp:caps_toggle`, shown only with 2+ layouts; Caps Lock Dropdown; repeat delay StepSlider 150–1000 ms step 50; repeat rate 10–60 step 5; Num Lock Toggle; test TextField), Pointer (speed StepSlider −1..1 step 0.1, acceleration Segmented, scroll speed 0.2–3 step 0.1, natural scroll, left-handed, focus follows mouse), Touchpad (only `Input.hasTouchpad`; swipe row says "Applies on save"), Shortcuts (search TextField, rows grouped by category, KeyChips, edit opens `ShortcutEditor` inline; custom rows delete; disabled rows dimmed with Reset; read-only rows without controls). Each changed input row offers "Default" (calls `resetKey`).
- [ ] **Step 2:** `ShortcutEditor`: name (custom only), capture field (click → `beginCapture`, `Keys.onPressed` builds the combo from modifiers + keysym name, Esc cancels, lone modifier ignored, focus loss/hide → `endCapture`), action type Segmented (App/command with TextField + app list from `Apps`; Shell action Dropdown over known IPC calls: launcher toggle, settings toggle, lock, island open overview/general/wallpaper, notifs clear, notifs dnd; Window action Dropdown + workspace number), conflict strip "Used by <name>" with Replace / Cancel.
- [ ] **Step 3:** Verify: screenshots dark and light (page top, shortcuts list, editor open, conflict strip — drive via IPC/temporary state), Revert after previewing a disabled base bind and a layout change restores both live (Review Focus), closing the window reverts, `qs log` clean.
- [ ] **Step 4: Commit** `feat(quickshell): add keyboard and mouse settings page`

### Task 5: Docs
- [ ] Progress entry in `docs/rice-progress.md` (verified / not verified, gotchas), Next keeps the Lua-global reminder; commit `docs: record settings input phase 4a`.
