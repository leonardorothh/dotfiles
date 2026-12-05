# Settings Updates Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Settings > System says whether updates are pending and opens a terminal that installs them.

**Architecture:** Pure rules in `services/UpdatesLogic.js`, a `services/Updates.qml` singleton that runs the three checks, one shell script for the terminal, and one card in `SystemPage.qml`.

**Tech Stack:** Quickshell (QML), `checkupdates`, `yay`, `flatpak`, kitty.

**Spec:** `docs/superpowers/specs/2026-12-05-settings-updates-design.md`

## Global Constraints

- UI strings in English: "Checking…", "Updates available", "System is up to date", "Could not check", buttons "Check" and "Update".
- No package names, no counts. No sudo from the shell.
- Colors and sizes from `Colors` / `Appearance`; existing components.
- A failed source is never reported as "up to date".
- Commit only when the user asks (repo rule); never commit `pendentes.md`, and leave the other pre-existing uncommitted changes alone.

## Review Focus

- Offline: the card says "Could not check", Update disabled.
- A check that hangs: it is killed after 60 s and counts as failed.
- Check pressed (or the page reopened) while a check runs: no second `checkupdates` (it locks its database).
- Shell reloads or restarts during an update: the terminal and pacman keep running.
- `yay` fails or is cancelled in the terminal: Flatpak still runs, the window waits for Enter, the card rechecks.

---

### Task 1: Update rules

**Files:**
- Create: `quickshell/.config/quickshell/services/UpdatesLogic.js`
- Test: `tests/qml/updates_logic_test.qml`

**Interfaces:**
- Produces: `result(source, code, stdout, stderr)` returning `"pending" | "none" | "failed" | "skipped"`, `source` one of `"system" | "aur" | "flatpak"`; `summary(results)` where `results` is `{system, aur, flatpak}`, returning `{state: "pending"|"none"|"failed", detail: string}`.

- [ ] **Step 1: Write the failing test** (same `check` helper and `Qt.exit(failures)` ending as `tests/qml/display_logic_test.qml`)

```js
check("system pending", U.result("system", 0, "a 1 -> 2\n", ""), "pending");
check("system none", U.result("system", 2, "", ""), "none");
check("system failed", U.result("system", 1, "", "==> ERROR: Cannot fetch updates"), "failed");
check("aur pending", U.result("aur", 0, "b 1 -> 2\n", ""), "pending");
check("aur none", U.result("aur", 1, "", ""), "none");
check("aur offline", U.result("aur", 1, "", " -> request failed: Get \"https://aur.archlinux.org\""), "failed");
check("flatpak pending", U.result("flatpak", 0, "org.x.App\n", ""), "pending");
check("flatpak none", U.result("flatpak", 0, "\n", ""), "none");
check("flatpak offline", U.result("flatpak", 1, "", "error: Unable to load summary"), "failed");
check("missing tool", U.result("aur", 127, "", ""), "skipped");
check("timeout", U.result("system", 124, "", ""), "failed");
check("two pending", U.summary({system: "pending", aur: "pending", flatpak: "none"}), {state: "pending", detail: "System · AUR"});
check("pending beats failure", U.summary({system: "failed", aur: "none", flatpak: "pending"}), {state: "pending", detail: "Flatpak"});
check("failure beats none", U.summary({system: "none", aur: "failed", flatpak: "none"}), {state: "failed", detail: "AUR"});
check("all none", U.summary({system: "none", aur: "none", flatpak: "skipped"}), {state: "none", detail: ""});
check("all skipped", U.summary({system: "skipped", aur: "skipped", flatpak: "skipped"}), {state: "failed", detail: ""});
```

- [ ] **Step 2: Run it, expect failure**

Run: `QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 20 qml6 tests/qml/updates_logic_test.qml`
Expected: fails to load `UpdatesLogic.js`.

- [ ] **Step 3: Implement the two functions.** Exit 127 is `skipped`. For `aur`, exit 1 is `none` only with empty stdout and no `request failed` / `error` in stderr. Labels: `System`, `AUR`, `Flatpak`.

- [ ] **Step 4: Run it again.** Expected: all PASS, exit 0.

### Task 2: Service, terminal script and card

**Files:**
- Create: `quickshell/.config/quickshell/services/Updates.qml`, `quickshell/.config/quickshell/scripts/system-update.sh` (executable)
- Modify: `quickshell/.config/quickshell/modules/settings/SystemPage.qml`, `quickshell/.config/quickshell/config/Config.qml`, `docs/rice-progress.md`

**Interfaces:**
- Consumes: `result`, `summary` from Task 1.
- Produces: singleton `Updates` with `readonly property bool checking`, `readonly property string state` (`""|"pending"|"none"|"failed"`), `readonly property string detail`, `check()`, `update()`; IPC target `updates` with `check(): void` and `info(): string` (JSON of state, detail, checking).

- [ ] **Step 1: Add `Config.updates`:** `terminal: "kitty"`, `timeoutS: 60`.
- [ ] **Step 2: Write `Updates.qml`.** Three `Process` objects, each `sh -c 'command -v <tool> >/dev/null || exit 127; exec timeout <timeoutS> <command>'` with `checkupdates`, `yay -Qua`, `flatpak remote-ls --updates`, collecting stdout and stderr. `check()` does nothing while `checking`. `state` and `detail` are set when all three have finished. `update()` calls `Quickshell.execDetached([Quickshell.shellDir + "/scripts/system-update.sh"])`.
- [ ] **Step 3: Write `system-update.sh`.** Without arguments: `kitty --title "System update" "$0" --run`, then `qs ipc call updates check`. With `--run`: `yay -Syu`; `flatpak update` if installed (also after a yay failure); `read` on "Press Enter to close". Take the terminal name as `RICE_TERMINAL`, default `kitty`, passed from `Config.updates.terminal` through `env`.
- [ ] **Step 4: Add the "Updates" card** after Overview: one `SettingRow` with label from `state` ("Checking…" while checking), `detail` as description (for `failed` with a detail: "Failed: <detail>"), and two `PillButton`s: "Check" (disabled while checking), "Update" (highlighted, enabled only when `state === "pending"` and not checking). Call `Updates.check()` in the page's `Component.onCompleted`. Delete the "Coming later" `StyledText` and fix the page header comment ("Read-only otherwise").
- [ ] **Step 5: Verify live.** `pkill -x qs; qs -d`; open the System page; `qs ipc call updates info` shows `pending` with `AUR` (while the VS Code update is pending); `qs log` has no new QML error. Screenshot the card in dark and light. Press Update only with the user's go-ahead (it upgrades the system).
- [ ] **Step 6: Verify offline** by running `qs` with `https_proxy=http://127.0.0.1:1` and checking `info`: expected `failed`. Restart `qs` without it.
- [ ] **Step 7: Record** the feature, IPC and what was not verified in `docs/rice-progress.md`, replacing the "System 6 rest" brainstorming entry under Next.
