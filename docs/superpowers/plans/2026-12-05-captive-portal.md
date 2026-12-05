# Captive portal Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (native). Steps use checkbox syntax.

**Goal:** One click opens the network's login page in the default browser and closes it once online.

**Architecture:** `scripts/captive-portal.sh` does everything; `Network.openPortal()` runs it.

**Tech Stack:** sh, xdg-settings, hyprctl (Lua dispatchers), jq, nmcli, flock, notify-send.

**Spec:** `docs/superpowers/specs/2026-12-05-captive-portal-design.md`

## Global Constraints

- URL `http://ping.archlinux.org/nm-check.txt`, system default browser, window floating, centered, 900x700.
- Check every 2 s; only the window this action opened is ever closed; unidentified: give up after 10 min.
- No commit unless the user asks.

## Review Focus

1. Another browser window of the same family already open: never closed (test).
2. Window closed by hand: watch ends (test).
3. `hyprctl` failing for a moment: not read as "window closed" (test).
4. Second click during a watch: focuses, opens nothing (test).
5. Unknown browser: page opens, nothing closed (test).

### Task 1: Script and wiring

**Files:** Create `quickshell/.config/quickshell/scripts/captive-portal.sh`, `tests/scripts/captive_portal_test.sh`; modify `services/Network.qml` (`openPortal`).

**Produces:** `sh scripts/captive-portal.sh` (no arguments). Test hooks: `PORTAL_INTERVAL` (default 2), `PORTAL_TIMEOUT` seconds (default 600).

- [ ] Failing test, implement, tests pass, live run with a fake `nmcli`.
