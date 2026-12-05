# Island and Bar Fixes Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Remove seven daily-use annoyances in the island, bar and settings window.

**Architecture:** Small changes inside the existing Quickshell modules. New rules go in `services/BarLogic.js` with qml tests; one new component, `components/ClockDigits.qml`.

**Tech Stack:** Quickshell (QML), Hyprland, qml6 / qmltestrunner for tests.

**Spec:** `docs/superpowers/specs/2026-12-05-island-bar-fixes-design.md`

## Global Constraints

- Paths below are relative to `quickshell/.config/quickshell/`, except `tests/` and `docs/` (repo root).
- No hex literals or per-widget font families: colors from `Colors`, sizes and durations from `Appearance`.
- Animations off (`Appearance.anim.normal === 0`) means no motion.
- Panels must fit 1366x768.
- Code, comments and docs in English.
- Do not commit unless the user asks. Leave the existing uncommitted changes and `pendentes.md` untouched.
- The shell hot-reloads on save. Check `qs log` after each task: no new warnings.
- Test run: `QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 30 qml6 <test file>`; pass means exit code 0 and no `FAIL` line.

## Review Focus

- SUPER+R while the dashboard is open and unfocused: the launcher opens with the keyboard and still closes on a click outside (Task 1).
- Esc right after opening the dashboard by shortcut, without touching the mouse: it closes (Task 1).
- Dashboard left open: password prompt, countdown and critical battery still take over (Task 1).
- `island open general` while closed or open: lands on General, not Overview (Task 1).
- Visualizer switched off while music plays: equalizer disappears, `cava` exits, no leftover separator (Task 3).

---

### Task 1: Island opens on Overview and closes on Esc

**Files:** Modify `modules/bar/Island.qml`, `modules/bar/Bar.qml`

**Interfaces:** Produces `Island.expand()` (opens on tab 0 when not already expanded; keeps the tab when already expanded) and `Island.openTab(name)` (unchanged signature).

- [ ] **Step 1:** In `Island.qml`, add `_showTab(index)` that sets `controlCenter.current` and enters `expanded` (with the existing `prompting` and `eventTimer` handling). `expand()` uses tab 0 only when `!expanded`. `openTab(name)` uses the matching ready tab; with no match it behaves like `expand()`.
- [ ] **Step 2:** In `Bar.qml`, give the `HyprlandFocusGrab` an id. `onCleared` calls `island.collapse()` only when `!island.expanded`. The grab still activates on open (it hands the panel the keyboard). Replace the `active` binding with a re-arm on every `island.mode` change (set false, then `island.interactive`), so a launcher opened after the grab was released gets a new grab.
- [ ] **Step 3:** Update the comments in both files (the header table says "expanded: until closed"; the grab comment says click outside closes).
- [ ] **Step 4:** Verify live: `qs ipc call island toggle`, then `hyprctl layers` shows `rice-bar`; switch tab, collapse, expand: Overview. `qs ipc call island open general`: General. Open the dashboard, then `qs ipc call launcher toggle`: launcher open.
- [ ] **Step 5:** Ask the user to check by hand: Esc right after opening; click outside keeps it open; Print captures it; click inside then Esc closes; SUPER+R from an unfocused dashboard accepts typing; the first click outside reaches the window below (report if the grab swallows it).

### Task 2: Seconds on the dashboard clock

**Files:** Modify `services/BarLogic.js`, `modules/bar/OverviewTab.qml`; Test `tests/qml/bar_logic_test.qml`

**Interfaces:** Produces `seconds(date) -> string`, two digits.

- [ ] **Step 1:** Add the failing test: `check("seconds", [B.seconds(new Date(2026, 11, 5, 1, 2, 7)), B.seconds(new Date(2026, 11, 5, 1, 2, 45))], ["07", "45"]);`
- [ ] **Step 2:** Run it: fails.
- [ ] **Step 3:** Implement `seconds`. In `OverviewTab.qml` add a `SystemClock { precision: SystemClock.Seconds; enabled: root.visible }` and a small `StyledText` after `bigClock`, on its baseline, before AM/PM: `font.pixelSize: Appearance.font.size.small`, tabular numbers, `Colors.alpha(Colors.foreground, 0.45)`.
- [ ] **Step 4:** Run the test: passes. Screenshot the dashboard twice, a few seconds apart: seconds advance and are current on the first frame after opening.

### Task 3: Audio visualizer switch

**Files:** Modify `services/BarLogic.js`, `services/BarSettings.qml`, `services/Settings.qml` (bar adapter), `services/Visualizer.qml`, `modules/settings/BarPage.qml`; Test `tests/qml/bar_logic_test.qml`

**Interfaces:** Produces the bar key `visualizer: bool`, default `true`, not a content key.

- [ ] **Step 1:** Add the failing tests:

```js
check("visualizer on by default", B.defaults.visualizer, true);
check("visualizer off hides the equalizer", B.segments(with_({ visualizer: false }), { focus: false, playing: true, hasBattery: false }), ["clock"]);
check("visualizer is not content", B.canSet(with_(allOff), "visualizer", false, false), true);
```

- [ ] **Step 2:** Run: fails.
- [ ] **Step 3:** Add the key to `Logic.defaults`, `BarSettings` and the `Settings` adapter. `segments` shows `equalizer` only when `state.playing && opts.visualizer`. `Visualizer.wanted: Media.isPlaying && BarSettings.visualizer`. Add `SwitchRow { label: "Audio visualizer"; description: "Equalizer in the bar while music plays"; key: "visualizer" }` to the Content card.
- [ ] **Step 4:** Run: passes. Live, with music playing: `qs ipc call bar set visualizer false` hides it and `pgrep -af "cav[a] -p"` prints nothing; `true` brings it back; `qs ipc call bar revert` restores the saved value.

### Task 4: Digit animation in the pill clock

**Files:** Create `components/ClockDigits.qml`; Modify `services/BarLogic.js`, `modules/bar/PillView.qml`, `config/Appearance.qml`; Test `tests/qml/bar_logic_test.qml`

**Interfaces:** Produces `digitChanged(prev, next) -> bool` (true only when both are digits and differ) and `ClockDigits { property string text }`.

- [ ] **Step 1:** Add the failing test: `check("digit changes", [B.digitChanged("1", "2"), B.digitChanged("5", "5"), B.digitChanged("A", "P"), B.digitChanged("", "3"), B.digitChanged(" ", "1")], [true, false, false, false, false]);`
- [ ] **Step 2:** Run: fails.
- [ ] **Step 3:** Implement `digitChanged`. `ClockDigits` is a `Row` with spacing 0 and an integer-model `Repeater` over `text.length`, so delegates persist; each is a `StyledText` (tabular numbers, `renderType: Text.QtRendering` so scaling stays sharp) that remembers its previous character and runs a grow-and-return scale animation when `digitChanged` is true. Peak scale in `Appearance.island.digitPop` (1.3), each half `Appearance.anim.normal`; no animation when that is 0. Use it in the `clock` segment of `PillView.qml`.
- [ ] **Step 4:** Run: passes. Live: wait for a minute change and capture frames with `grim`; only changed digits grow. Compare a resting screenshot with the old clock: same alignment and weight.

### Task 5: Tray capsule

**Files:** Modify `modules/bar/OverviewTab.qml`, `config/Appearance.qml`

- [ ] **Step 1:** Add `Appearance.island.trayCapsule`, an alpha picked by `Theme.mode`: 0.07 dark, 0.16 light.
- [ ] **Step 2:** In `OverviewTab.qml`, add a `Rectangle` declared before `TrayRow`, behind it, wider by `Appearance.spacing.xs` on each side, full capsule radius, `Colors.alpha(Colors.foreground, Appearance.island.trayCapsule)`, `visible: tray.count > 0`.
- [ ] **Step 3:** Verify with screenshots of the dashboard in dark and light (`qs ipc call theme toggleMode`, then toggle back). Icons must stay readable; hover and open-menu highlights still visible. If white icons stay unreadable in light mode, stop and show the user the screenshot.

### Task 6: Settings scroll bar drag

**Files:** Modify `components/ScrollBar.qml`; Test `tests/qml/scrollbar_test.qml` (new)

- [ ] **Step 1:** Using superpowers:systematic-debugging, write a QtTest `TestCase` that puts the `ScrollBar` beside a tall `Flickable` (stubs in `tests/qml/stubs`, extend them as needed), drags the handle down in several moves and asserts `flickable.contentY` follows monotonically and reaches the end; then drags back to 0; then drags a second time after the content was scrolled by code.
- [ ] **Step 2:** Run `QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -import tests/qml/stubs -input tests/qml/scrollbar_test.qml`. Expected: fails, with the cause visible in the output. Suspect, not yet confirmed: `y: drag.drag.active ? y : ...` reads itself while `drag.target` writes it. If the test passes, the bug is outside the component: ask the user what they see before changing code.
- [ ] **Step 3:** Fix the confirmed cause. Keep the track click jump and the hover widening.
- [ ] **Step 4:** Run the test: passes. Ask the user to drag the bar in the settings window.

### Task 7: Final check and notes

- [ ] **Step 1:** Run every `tests/qml/*_test.qml` (add `-I tests/qml/stubs` where the file header asks): all pass.
- [ ] **Step 2:** `pkill -x qs; qs -d`, then `qs log`: no new warnings.
- [ ] **Step 3:** Add an entry to `docs/rice-progress.md`: what changed, what was verified, what still needs the user.
