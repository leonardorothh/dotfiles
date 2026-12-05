# Capture Tool Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One shell overlay for screenshots and screen recordings, with a recording indicator in the island.

**Architecture:** Pure rules in `services/CaptureLogic.js`, state and processes in `services/Capture.qml`, one frozen-screen overlay per monitor in `modules/capture/`. The recorder runs detached under `scripts/record.sh`, which keeps its state in `$XDG_RUNTIME_DIR/rice-recording/` so a shell reload can pick it up.

**Tech Stack:** Quickshell 0.3.2 QML, Hyprland Lua, `grim`, ImageMagick (`magick`), `gpu-screen-recorder` 6.2.1, `satty`, `wl-copy`, `notify-send`.

**Spec:** `docs/superpowers/specs/2026-12-05-capture-tool-design.md`. Also read `.claude/skills/rice/SKILL.md` and the Gotchas in `docs/rice-progress.md`.

## Global Constraints

- Nothing specific to this machine: outputs, resolution, scale, refresh rate and encoder are read at run time.
- Screenshots: `~/Pictures/Screenshots/%Y-%m-%d_%H-%M-%S.png`, copied to the clipboard. Recordings: `~/Videos/Recordings/%Y-%m-%d_%H-%M-%S.mp4`.
- Frame rate follows the monitor refresh, capped at 60. H.264, hardware first, CPU fallback. Cursor in recordings, not in screenshots.
- Sound defaults: system on, microphone off. Fixed once recording starts.
- Colors, fonts, spacing and motion only from `Colors` and `Appearance`; icons through `Icon`. Fits in 768 px height.
- Code, comments and docs in English.
- Do not commit unless the user asks. This overrides any commit step habit.
- Never test by locking the session without telling the user first.

## Review Focus

- Print pressed again while the overlay is open or still freezing: no second overlay, no stacked `grim` runs (Task 2).
- A click without a drag, or a selection under 8 x 8 px, in Region mode: nothing is taken, the overlay stays (Task 1 test, Task 2).
- The recorder dies at once (bad region, busy encoder): no stuck "recording" state, notification with the last log line (Task 3 test).
- Stale state after a crash or reboot (pid gone or reused): shell shows idle (Task 3 test).
- A fullscreen window hides the pill while recording: a small indicator still shows on top (Task 4).

---

### Task 1: Capture rules

**Files:**
- Create: `quickshell/.config/quickshell/services/CaptureLogic.js`, `tests/qml/capture_logic_test.qml`

**Interfaces — Produces** (rects are `{x, y, w, h}` in logical pixels):
- `dragRect(ax, ay, bx, by, boundW, boundH) -> rect | null` (normalized, clamped, `null` under 8 x 8)
- `toPixels(rect, scale) -> rect` (rounded)
- `visibleWindows(clients, monitor) -> rect[]` from `hyprctl -j clients` and one entry of `hyprctl -j monitors`: mapped, not hidden, on the active or shown special workspace; rects relative to the monitor, clipped to it, topmost first (floating before tiled, then lower `focusHistoryID`)
- `windowAt(rects, x, y) -> rect | null`
- `fps(refresh, max) -> int` (rounded, 1..max; refresh missing or 0 gives `max`)
- `recorderArgs({target, region, fps, system, mic, output}) -> string[]` where `target` is an output name or `"region"`, `region` is a global rect
- `fileName(date, ext) -> string`
- `elapsed(state, nowSec) -> int` with `state = {started, pausedAt, pausedTotal}`; `formatElapsed(sec) -> "m:ss"` or `"h:mm:ss"`

- [ ] **Step 1: Write the failing test** (same `check` harness as `tests/qml/bar_logic_test.qml`)

```js
check("drag backwards", C.dragRect(100, 80, 20, 10, 1366, 768), {x: 20, y: 10, w: 80, h: 70});
check("drag clamped", C.dragRect(-5, 700, 50, 900, 1366, 768), {x: 0, y: 700, w: 50, h: 68});
check("click is nothing", C.dragRect(40, 40, 40, 40, 1366, 768), null);
check("tiny is nothing", C.dragRect(0, 0, 7, 100, 1366, 768), null);
check("scale", C.toPixels({x: 3, y: 5, w: 101, h: 51}, 1.25), {x: 4, y: 6, w: 126, h: 64});
check("fps", [C.fps(60.059, 60), C.fps(143.9, 60), C.fps(48, 60), C.fps(0, 60)], [60, 60, 48, 60]);
check("screen, both sounds", C.recorderArgs({target: "eDP-1", fps: 60, system: true, mic: true, output: "/o.mp4"}),
    ["-w", "eDP-1", "-f", "60", "-k", "h264", "-fallback-cpu-encoding", "yes", "-cursor", "yes", "-a", "default_output|default_input", "-o", "/o.mp4"]);
check("region, mic only", C.recorderArgs({target: "region", region: {x: 1366, y: 0, w: 640, h: 360}, fps: 48, system: false, mic: true, output: "/o.mp4"}),
    ["-w", "region", "-region", "640x360+1366+0", "-f", "48", "-k", "h264", "-fallback-cpu-encoding", "yes", "-cursor", "yes", "-a", "default_input", "-o", "/o.mp4"]);
check("silent has no -a", C.recorderArgs({target: "eDP-1", fps: 60, system: false, mic: false, output: "/o.mp4"}).includes("-a"), false);
check("name", C.fileName(new Date(2026, 11, 5, 9, 3, 7), "png"), "2026-12-05_09-03-07.png");
check("elapsed running", C.elapsed({started: 100, pausedAt: 0, pausedTotal: 10}, 175), 65);
check("elapsed paused holds", C.elapsed({started: 100, pausedAt: 150, pausedTotal: 10}, 900), 40);
check("format", [C.formatElapsed(65), C.formatElapsed(3725)], ["1:05", "1:02:05"]);
const mon = {id: 0, x: 1366, y: 0, width: 1920, height: 1080, scale: 1, transform: 0, activeWorkspace: {id: 2}, specialWorkspace: {id: 0}};
const win = (at, size, ws, floating, focus, extra) => Object.assign({at, size, workspace: {id: ws}, floating, focusHistoryID: focus, mapped: true, hidden: false, monitor: 0}, extra || {});
const rects = C.visibleWindows([win([1366, 0], [960, 1080], 2, false, 0), win([1400, 50], [200, 100], 2, true, 3),
    win([1366, 0], [100, 100], 5, false, 1), win([1366, 0], [100, 100], 2, false, 2, {hidden: true})], mon);
check("visible windows", rects, [{x: 34, y: 50, w: 200, h: 100}, {x: 0, y: 0, w: 960, h: 1080}]);
check("floating on top", C.windowAt(rects, 40, 60), {x: 34, y: 50, w: 200, h: 100});
check("nothing there", C.windowAt(rects, 1500, 500), null);
```

- [ ] **Step 2: Run** `QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 30 qml6 tests/qml/capture_logic_test.qml`. Expected: fails to import `CaptureLogic.js`.
- [ ] **Step 3: Implement** the functions in `CaptureLogic.js` (`.pragma library`).
- [ ] **Step 4: Run again.** Expected: all `PASS`, exit 0.

### Task 2: Overlay and screenshots

**Files:**
- Create: `services/Capture.qml`, `modules/capture/CaptureOverlay.qml`, `modules/capture/CaptureToolbar.qml`, `scripts/screenshot.sh`, `rice/.config/rice/defaults/capture.json`, `tests/scripts/screenshot_test.sh`
- Modify: `shell.qml`, `services/Settings.qml` (sparse `capture` domain, included in `loaded`), `hypr/.config/hypr/lua/config/binds.lua:29-35`, `hypr/.config/hypr/lua/rules/layers.lua`
- (QML and script paths are under `quickshell/.config/quickshell/`.)

**Interfaces:**
- Consumes: Task 1.
- Produces: `Capture.job` (`"shot"|"record"`), `Capture.mode` (`"region"|"window"|"screen"`), `Capture.open(job, mode, edit)`, `Capture.cancel()`, `Capture.active`, `Capture.picked(screenName, rect)`, `Capture.value(key)` / `Capture.set(key, value)` over defaults + sparse file.
- IPC target `capture`: `open(job, mode)`, `edit()`, `screen()`, `record()`, `stop()`, `pause()`, `state()`.
- Defaults file: `{"screenshotDir": "~/Pictures/Screenshots", "recordingDir": "~/Videos/Recordings", "maxFps": 60, "systemSound": true, "microphone": false}`
- `screenshot.sh <source.png> <dest.png> <WxH+X+Y|full> <edit 0|1>`: crop with `magick` (`+repage`), `wl-copy -t image/png`, then notify with action `Edit` (satty on dest), or open satty at once when `edit` is 1. Exit 1 with a notification when the crop fails.

- [ ] **Step 1: Write `screenshot_test.sh`**: stubs for `wl-copy`, `notify-send`, `satty` on `PATH` that log their arguments; source made with `magick -size 200x100 xc:red`. Assert: `50x40+10+5` gives a 50x40 dest; `full` gives 200x100; `wl-copy` ran; `edit=1` runs satty with `--filename <dest>`; a missing source exits 1 and notifies.
- [ ] **Step 2: Run it.** Expected: FAIL, script missing.
- [ ] **Step 3: Write `screenshot.sh`**, run the test. Expected: all PASS.
- [ ] **Step 4: `Capture.qml`.** `open` is ignored while `active` or freezing. It checks `grim magick satty wl-copy notify-send` (and `gpu-screen-recorder` for record) and notifies naming the missing package. It runs `grim -o <name> $XDG_RUNTIME_DIR/rice-capture/<name>.png` per screen plus `hyprctl -j clients` and `hyprctl -j monitors`, and sets `active` only when all finished, so the overlay is never in the picture. `edit()` is `open("shot","region",true)`. `screen()` runs `grim -o <focused>` straight to the destination, with no overlay. `picked` converts with `toPixels` and calls `screenshot.sh` through `Quickshell.execDetached`.
- [ ] **Step 5: Overlay.** `Variants` over `Quickshell.screens`, layer `Overlay`, namespace `rice-capture`, `exclusionMode: Ignore`, keyboard focus `Exclusive` set at creation on the focused screen. Frozen `Image` with `cache: false`, dim outside the selection, size label, window highlight on hover, toolbar bottom center (Shot/Record and mode with `Segmented`; the two sound toggles only in Record). Keys: Esc cancel, Tab job, 1/2/3 mode, Enter takes the focused screen. Escape and mode changes work from any screen.
- [ ] **Step 6: Binds and layer rule.** Keep ids `screenshot.region` (Print → `capture open shot region`), `screenshot.edit` (Shift+Print → `capture edit`), `screenshot.window` (Super+Print → `capture open shot window`); add `screenshot.screen` (CTRL + Print → `capture screen`) and `capture.record` (SUPER + SHIFT + R → `capture record`). Layer rule `rice-capture` with `no_anim = true`.
- [ ] **Step 7: Verify on the machine.** `stow -R quickshell rice hypr`, `hyprctl reload` (no errors), `pkill -x qs; qs -d`, `qs log` clean. `qs ipc call capture screen` writes a 1366x768 PNG without the cursor. `capture open shot region`, screenshot the overlay with `grim` to check layout, then Esc. Calling `open` twice leaves one overlay. Ask the user to drag a region, pick a window and press Edit in the notification.

### Task 3: Recording

**Files:**
- Create: `scripts/record.sh`, `tests/scripts/record_test.sh`
- Modify: `services/Capture.qml`

**Interfaces:**
- Consumes: `recorderArgs`, `fps`, `fileName`, `elapsed`, `Capture.picked`, `Session.locked`.
- Produces: `Capture.recording`, `Capture.paused`, `Capture.elapsedText`, `Capture.stop()`, `Capture.togglePause()`.
- `record.sh run <output> -- <recorder args…>` | `stop` | `pause` | `status`. State dir `$XDG_RUNTIME_DIR/rice-recording/`: `state` (`pid started pausedAt pausedTotal output`, one per line), `log`, `result` (`<exit code>` and output, written when the recorder ends). `RICE_RECORDER` overrides the binary. `status` prints `recording`, `paused` or `idle`; a dead pid, or a pid whose `/proc/<pid>/cmdline` lacks the output path, is `idle` and the state is removed. `stop` sends INT, `pause` sends USR2 and updates the pause fields. A second `run` while recording exits 2 and starts nothing.

- [ ] **Step 1: Write `record_test.sh`** with a fake recorder (a script that traps INT to write the output file and exit 0, ignores USR2, loops on short sleeps) and a private `XDG_RUNTIME_DIR`. Assert: `status` idle at first; after `run` (in background) `recording`; second `run` exits 2; `pause` gives `paused`, again gives `recording` with `pausedTotal` above 0 after a 1 s pause; `stop` leaves the output file, `result` code 0 and `idle`; a fake that exits 1 at once gives `result` code 1, `idle`, its message in `log`; a hand-written `state` with pid 999999 gives `idle`; a `state` with the test's own pid and a foreign output path gives `idle`.
- [ ] **Step 2: Run it.** Expected: FAIL, script missing.
- [ ] **Step 3: Write `record.sh`.** The recorder must stay in the foreground of the supervisor (`sh -c 'echo $$ >pidfile; exec "$@"'`): a `&` child of a non-interactive shell starts with SIGINT ignored. Run the test. Expected: all PASS.
- [ ] **Step 4: Wire into `Capture.qml`.** `picked` in record job makes the directory and starts `setsid -f record.sh run …` through `execDetached`. Region and window use `target: "region"` with the monitor offset added; screen uses the output name. Fps from the picked monitor's `refreshRate`. A `FileView` or 1 s poll of the state dir drives `recording`/`paused`, also on shell start. A `result` not yet reported produces one notification (success: `Open`, `Show folder`, via a detached `notify-send -A`; failure: last log line), then is removed. `record()` stops when recording, else opens the overlay. `Session.locked` becoming true stops the recording.
- [ ] **Step 5: Verify on the machine.** Record 5 s of screen, region and window; for each, `ffprobe` shows h264, the expected size and at most 60 fps. Check that `-region` takes logical or pixel coordinates (compare the frame with the selection; fix `recorderArgs` caller if pixels) and that odd sizes work. Four sound combinations: `ffprobe` shows one audio stream, or none with both off. Save a file in the home directory, edit `qs` QML while recording: recording continues and the shell picks it up. `gsr` must not prompt for a password.

### Task 4: Island indicator

**Files:**
- Modify: `services/BarLogic.js` (`segments`), `modules/bar/PillView.qml`, `modules/bar/Bar.qml`, `tests/qml/bar_logic_test.qml`
- Create: `modules/capture/RecordIndicator.qml`, `modules/capture/RecordOverlay.qml`

**Interfaces:**
- Consumes: Task 3 properties.
- Produces: pill segment `"recording"`, driven by `state.recording`, leftmost.

- [ ] **Step 1: Add tests**: `check("recording leftmost", B.segments(d, {focus: false, playing: true, hasBattery: false, recording: true}), ["recording", "equalizer", "clock"]);` and `check("recording with all off", B.segments(with_(allOff), {focus: false, playing: false, hasBattery: false, recording: true}), ["recording", "clock"]);`
- [ ] **Step 2: Run** `bar_logic_test.qml`. Expected: the two new checks FAIL.
- [ ] **Step 3: Implement** the segment. `RecordIndicator`: dot (`Colors.red`, `Colors.foregroundMuted` when paused) and `elapsedText` with tabular figures; left click `stop()`, right click `togglePause()`, above the island's shape `MouseArea`.
- [ ] **Step 4: `RecordOverlay`**: a small `Overlay` layer window at the top center, per screen, visible only while recording and the screen's workspace is fullscreen (follow how `AlertOverlay.qml` decides that); holds a `RecordIndicator`.
- [ ] **Step 5: Run the tests** (PASS), restart the shell, `qs log` clean, screenshot the pill while recording, once more over a fullscreen window.

### Task 5: Close out

**Files:** Modify `docs/rice-progress.md`, `pendentes.md` (mark the item; never commit this file), `README` only if it lists dependencies.

- [ ] **Step 1:** Run every `tests/qml/*logic*_test.qml`, the two new script tests and `tests/scripts/no_orphans_test.sh`. Expected: all PASS.
- [ ] **Step 2:** Ask the user to confirm: lock during a recording stops it (explain the TTY recovery first), pause/resume from the pill, sound heard in a recording.
- [ ] **Step 3:** Record in `docs/rice-progress.md` what was built, what could not be verified (multiple monitors, fractional scale) and the dependencies (`gpu-screen-recorder grim imagemagick satty wl-clipboard libnotify`).
