# Wi-Fi band lock Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (native). Steps use checkbox syntax.

**Goal:** Lock the connected network to a band, reverting by itself when that leaves no working connection.

**Architecture:** `scripts/wifi-band.sh` applies, checks and reverts, run with `systemd-run --user --wait`; `services/WifiBand.qml` reads state and starts it; `modules/settings/BandSelector.qml` is the UI; `services/WifiBandLogic.js` parses.

**Spec:** `docs/superpowers/specs/2026-12-05-wifi-band-lock-design.md`

## Global Constraints

- `802-11-wireless.band`: `bg`, `a`, `6GHz`, empty for Automatic. No BSSID pinning, no root.
- Success: activation, requested band, IP address, router ping if it answered before.
- No commit unless the user asks.

## Review Focus

1. Interrupted mid-change: old value restored (script test).
2. Router that never answered ping: not required afterwards (script test).
3. Activates on another band or without address: reverted (script test).
4. SSID with `:`: parsed from escaped `nmcli -t` output (logic test).
5. Shell reload during a change: selector stays disabled (service reads the unit state).

### Task 1: Script
- Create `scripts/wifi-band.sh <uuid> <ifname> <auto|bg|a|6GHz>`, `tests/scripts/wifi_band_test.sh`. Exit 0 ok, 2 invalid, 3 reverted, 5 revert failed too, 6 busy. Test hook `BAND_TRIES`.

### Task 2: Logic, service, UI
- Create `services/WifiBandLogic.js` (`bandOf(mhz)`, `parseScan(text, ssid) -> {current, available}`, `choices(scan, selected) -> [{value,label}]` (empty when hidden), `label(band)`, `errorText(code)`), `services/WifiBand.qml`, `modules/settings/BandSelector.qml`, `tests/qml/wifi_band_logic_test.qml`; modify `NetworkPage.qml`.

### Task 3: Real machine
- The user locks 5 GHz, 2.4 GHz, Automatic on `1B83_Fibra`, and forces a failure with `6GHz` from a terminal.
