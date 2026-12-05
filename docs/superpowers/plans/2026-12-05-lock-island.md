# Lock Screen Password Island Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Type the lock password in an island at the top of the lock screen, with the user's picture and name.

**Architecture:** A pure function picks what the island shows. A non-visual `LockViewState` shares that state between monitors. `LockIsland` draws it with `IslandShape`, replacing `LockOsd` and the bottom password field.

**Tech Stack:** Quickshell 0.3.2, QML, qml6 logic tests.

**Spec:** `docs/superpowers/specs/2026-12-05-lock-island-design.md`

**Execution:** native, in this session (the user asked to proceed without further stops).

## Global Constraints

- PAM, `WlSessionLock` and the unlock path in `LockScreen.qml` do not change.
- No IPC unlock, no paste into the field, no notification content.
- Colors, fonts and sizes come from `Colors` and `Appearance`.
- The password field keeps keyboard focus in every island state: never set `visible: false` or `enabled: false` on it or an ancestor.

## Review Focus

- Preempting alert (countdown, critical battery) while the user types: the card stays; a newly raised alert takes over.
- Esc or timeout during a preempting alert: the alert is shown again.
- First character typed at rest: it lands in the password.
- Long real name: elided inside the pill and the card.
- Wrong password while volume is shown: the card returns with the error.

---

### Task 1: View logic

**Files:** Create `quickshell/.config/quickshell/modules/lock/LockLogic.js`, `tests/qml/lock_logic_test.qml`.

**Produces:** `view(s) -> "rest" | "password" | "osd" | "alert"`, with `s = { revealed, unlocking, latest: "password"|"osd"|"alert", alert: bool, preempts: bool, osdActive: bool }`.

- [ ] Write the test: unlocking gives `rest`; idle gives `rest`; revealed gives `password`; typing over a preempting alert gives `password`; new alert while revealed gives `alert`; dismissed with preempting alert gives `alert`; OSD over revealed gives `osd`; OSD with preempting alert gives `alert`; expired OSD while revealed gives `password`; lingering non-preempting alert at rest gives `alert`.
- [ ] Run `QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 30 qml6 tests/qml/lock_logic_test.qml`, expect failure.
- [ ] Implement `view`, run again, expect all PASS.

### Task 2: Island UI

**Files:** Create `modules/lock/LockViewState.qml`, `modules/lock/LockIsland.qml`. Modify `modules/lock/PasswordField.qml` (always shown field plus message, no hint), `modules/lock/LockSurface.qml`, `modules/lock/LockScreen.qml`, `components/IslandShape.qml` (add `property bool danger`), `config/Appearance.qml` (`lock.islandTop` replaces `osdTop`; add `pillAvatar`, `cardWidth`, `cardAvatar`, `cardPad`). Delete `modules/lock/LockOsd.qml`.

**Produces:** `LockViewState { revealed, latest, osdKind, osdActive, current; reveal(); dismiss(); reset() }`, built with `required property var lock`. `LockScreen` exposes it as `view`.

- [ ] Move the OSD and alert state from `LockOsd` into `LockViewState`; handlers act only while `Session.locked`.
- [ ] `LockIsland`: rest pill (lock icon, picture, name), password card (picture, name, `PasswordField`), `OsdView`, `AlertView`; shake and red outline on error.
- [ ] `LockSurface`: island at the top, bottom column replaced by the hint, clock slides below the card.
- [ ] `LockScreen`: add `view`, call `view.reset()` from `reset()`.

### Task 3: Verify

**Files:** Preview shell in the job temp directory (copy of the config with a `FloatingWindow` holding `LockSurface` and a fake lock). Modify `docs/rice-progress.md`, `design/references/lock/brief.md`.

- [ ] Grab each state to PNG and look at it: rest, password, error, osd, notch.
- [ ] Reload the running shell, `qs log` shows no new errors or warnings from `modules/lock`.
- [ ] Update the brief and progress notes. The real lock is tried by the user.
