# Settings Power Section Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans. Checkbox steps.

**Goal:** Power & battery page with lid/power-button control through a logind inhibitor, idle timeouts, profile, and auto-brightness or dim.

**Architecture:** New `PowerButtons` service + Hyprland binds call the shell over IPC; `Idle`/`Brightness` get dim and auto modes; `PowerPage` edits `Settings.power` and `Settings.idle`.

**Tech Stack:** Quickshell QML (paths under `quickshell/.config/quickshell/`), Hyprland Lua, systemd-inhibit.

**Spec:** `docs/superpowers/specs/2026-12-02-settings-power-design.md`

## Global Constraints
- Code, comments, commits in English; no hex literals; tokens from `Appearance`. No root. No test framework: verify with IPC, `hyprctl`, `qs log`, screenshots. Commit only when asked.
- Never test a destructive action: for lid/button tests use `none`/`screenoff`, never `suspend`/`poweroff` unattended; the user tests a real lid close.

## Review Focus
- Shell not running: inhibitor released, logind defaults apply (lid closed still suspends).
- Lid closed on AC vs battery uses the right setting at the moment of closing.
- Dim restores the previous level exactly after activity; manual brightness change while dimmed is not overwritten.
- Rapid lid open/close does not stack suspends.
- No battery (desktop): battery card hidden, lid rows still shown.

### Task 1: Settings keys, PowerButtons service, Hyprland binds
**Files:** Modify `services/Settings.qml` (`power` JsonObject + alias), `services/Power.qml` (`health`, `cycles`), `shell.qml` (instantiate `PowerButtons`), `~/dotfiles/hypr/.config/hypr/lua/config/binds.lua`; Create `services/PowerButtons.qml`.
**Interfaces (produces):** `Settings.power.{lidBattery,lidAc,powerButton: string, autoBrightness: bool, dimMinutes: int, dimPercent: int}`; `PowerButtons.run(action: string)` with actions `none|lock|screenoff|suspend|poweroff`; IPC `power lid(state: string)`, `power button()`; `Power.health: real` (0..100, -1 unknown), `Power.cycles: int` (-1 unknown).
- [ ] Add keys and services. Verify: `systemd-inhibit --list` shows the `rice` inhibitor with handle-lid-switch:handle-power-key; `qs ipc call power lid closed` with `lidBattery=screenoff` turns the screen off and `open` turns it on.
- [ ] Add binds `hl.bind("switch:on:Lid Switch", exec "qs ipc call power lid closed", { locked = true })`, `switch:off:Lid Switch` → `open`, `XF86PowerOff` → `qs ipc call power button`. Verify `hyprctl reload`, `hyprctl configerrors` empty, `hyprctl binds` lists them. If the Lua key syntax is rejected, find the right one and ledger it.

### Task 2: Dim and auto brightness
**Files:** Modify `services/Brightness.qml`, `services/Idle.qml`.
**Interfaces (produces):** `Brightness.hasLightSensor: bool`, `Brightness.dim(percent: int)`, `Brightness.undim()`; auto mode active when `hasLightSensor && Settings.power.autoBrightness`.
- [ ] Implement sensor detection (`ls /sys/bus/iio/devices/*/in_illuminance*`), dim/undim, fourth IdleMonitor. Verify with a temporary IPC `brightness dim 20` / `undim`: level drops and returns to the exact previous value; log clean. Auto mode is unverified (no sensor).

### Task 3: PowerPage and registration
**Files:** Create `modules/settings/PowerPage.qml`; modify `modules/settings/SettingsWindow.qml` (`power` ready, component, loader map).
- [ ] Cards: Battery, Profile (Segmented from `Power.profiles`), Idle (three Dropdowns with labels Never/1/2/3/5/10/15/30/60 min bound to `Settings.idle`), Lid and power button (Dropdowns: lid on battery, lid on AC, power button), Display (auto-brightness Toggle when `Brightness.hasLightSensor`, else dim minutes Dropdown + dim percent StepSlider). Verify screenshots dark and light, `qs log` clean.

### Task 4: Docs
- [ ] Progress entry (verified / not verified), Next = Network and Bluetooth.
