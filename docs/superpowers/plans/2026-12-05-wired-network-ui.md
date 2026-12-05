# Wired Network UI Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The island tile and Settings > Network show that the machine is online through a cable.

**Architecture:** Pure rules go to a new `services/NetworkLogic.js` (tested with `qml6`). `services/Network.qml` reads the default routes and the active wired profiles and exposes the result. The tile and a new `EthernetCard.qml` only bind to it.

**Tech Stack:** Quickshell QML, `nmcli`, `ip -j`.

**Spec:** `docs/superpowers/specs/2026-12-05-wired-network-ui-design.md`

Paths below are relative to `quickshell/.config/quickshell/` unless they start with `tests/` or `docs/`.

## Global Constraints

- UI strings in English; colors from `Colors`, sizes from `Appearance`.
- `nmcli` runs through `Network.run` with `cLocale`.
- Testing runs over iPhone mobile data: no speed tests.
- Do not commit unless the user asks (repo rule; replaces the per-task commit step).
- After testing with Wi-Fi off, turn it back on (`nmcli radio wifi on`).

## Review Focus

- Cable with a link but no default route (direct link to a device): the tile stays Wi-Fi.
- VPN holds the lowest-metric default route over a cable: the tile still shows Ethernet, with " · VPN".
- Cable pulled while the details view is open: the row collapses, no log errors.
- Wired device present but unplugged: row says "Cable unplugged", details button disabled.
- IPv4 change on the wired profile reverts after 20 s, and only one revert prompt is visible.

---

### Task 1: Rules and island tile

**Files:**
- Create: `services/NetworkLogic.js`, `tests/qml/network_logic_test.qml`
- Modify: `services/Network.qml` (properties near lines 21-47), `modules/bar/GeneralTab.qml:35-42`

**Interfaces:**
- Produces (`NetworkLogic.js`, `.pragma library`):
  - `primaryIfname(routes, physical) -> string`: `routes` is the parsed `ip -j route show default`; returns the `dev` with the lowest `metric` (missing = 0) among those listed in `physical`, else `""`. Non-physical devices (VPN) are ignored.
  - `tile(s) -> {wired, title, status}`: `s = {wifiEnabled, ssid, wiredRoute, vpn}`.
- Produces (`Network.qml`): `wiredDevices` (all wired, connected first), `wiredDevice` (first of them or null), `wiredRoute: bool`, `tileTitle`, and the existing `icon` and `status`.

- [ ] **Step 1: Write the failing test** (same harness as `tests/qml/switcher_logic_test.qml`)

```js
const phys = ["wlp2s0", "enp0"];
const both = [{ dev: "enp0", metric: 100 }, { dev: "wlp2s0", metric: 600 }];
check("cable wins", N.primaryIfname(both, phys), "enp0");
check("order independent", N.primaryIfname([both[1], both[0]], phys), "enp0");
check("vpn ignored", N.primaryIfname([{ dev: "wg0", metric: 50 }].concat(both), phys), "enp0");
check("no metric is zero", N.primaryIfname([{ dev: "wlp2s0" }, both[0]], phys), "wlp2s0");
check("no route", N.primaryIfname([], phys), "");

check("wired", N.tile({ wifiEnabled: true, ssid: "Home", wiredRoute: true, vpn: false }),
      { wired: true, title: "Ethernet", status: "Connected" });
check("wired wifi off vpn", N.tile({ wifiEnabled: false, ssid: "", wiredRoute: true, vpn: true }),
      { wired: true, title: "Ethernet", status: "Connected · Wi-Fi off · VPN" });
check("wifi", N.tile({ wifiEnabled: true, ssid: "Home", wiredRoute: false, vpn: false }),
      { wired: false, title: "Wi-Fi", status: "Home" });
check("off", N.tile({ wifiEnabled: false, ssid: "", wiredRoute: false, vpn: false }),
      { wired: false, title: "Wi-Fi", status: "Off" });
check("idle vpn", N.tile({ wifiEnabled: true, ssid: "", wiredRoute: false, vpn: true }),
      { wired: false, title: "Wi-Fi", status: "Not connected · VPN" });
```

- [ ] **Step 2: Run it and see it fail**
Run: `QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 20 qml6 tests/qml/network_logic_test.qml`
Expected: error, `NetworkLogic.js` not found.

- [ ] **Step 3: Implement the two functions**, then rerun. Expected: only `PASS` lines.

- [ ] **Step 4: Wire `Network.qml`**
`wiredRoute` is true when `primaryIfname` over `ip -j route show default` returns a wired ifname; `physical` is the Wi-Fi ifname plus all wired ifnames. Refresh it from the existing `savedRefresh` timer and `Component.onCompleted`. `icon` returns `"\u{f0200}"` when `wiredRoute`; `status` and `tileTitle` come from `tile()`. In `GeneralTab.qml` bind `title: Network.tileTitle`; `checked`, `available` and `onToggled` stay. If `available` false greys out the whole tile, the Ethernet text must still be readable.

- [ ] **Step 5: Verify live** with the iPhone plugged in: screenshot `qs ipc call island open general` with Wi-Fi on and off; pull the cable and screenshot again. Expected: "Ethernet / Connected", "Ethernet / Connected · Wi-Fi off", then the old Wi-Fi tile. `qs log` has no new errors.

### Task 2: Settings Ethernet card

**Files:**
- Create: `modules/settings/EthernetCard.qml`
- Modify: `services/Network.qml` (Ethernet section, ~line 144), `modules/settings/NetworkPage.qml` (remove the card at ~438-449; add the new component above the Wi-Fi card and at the old place)

**Interfaces:**
- Consumes: `Network.wiredDevices`, `ConnectionDetails { uuid; active }`, `NetworkPage.expanded` and `toggle(key)`.
- Produces: `Network.wiredRows: [{ifname, hasLink, connected, speed, name, uuid, address}]`, connected first. `name`/`uuid` come from `nmcli -t -f NAME,UUID,TYPE,DEVICE connection show --active` (type `802-3-ethernet`); `address` is the first IPv4 from `ip -j -4 address`. `Network.ethernet` keeps its fields, with `profile` now the connection name, so `qs ipc call network info` shows it.
- Produces: `EthernetCard { property var page; property bool top }`, visible when there is a wired device and `top` equals "some wired device is connected".

- [ ] **Step 1: Add `wiredRows`** to `Network.qml`, refreshed together with `wiredRoute`.
Verify: `qs ipc call network info` shows `"profile": "Wired connection 1"`.

- [ ] **Step 2: Write `EthernetCard.qml`**, title "Ethernet", one `SettingRow` per row. Label: `name || ifname`. Description: "Cable unplugged" without link; otherwise "Connected" or "Not connected", then " · <address>" and " · <speed> Mb/s" when known. Details `IconButton` as in the current Wi-Fi row, enabled only with a `uuid`, key `"details:" + uuid` (the key the page's pending-revert row already excludes), with `ConnectionDetails` in a `below:` Loader and `active: true`.

- [ ] **Step 3: Check the editor on a wired profile**: `Network.setIpv4`, `revertIpv4` and `scripts/net-revert.sh` must not assume Wi-Fi fields. Fix what does.

- [ ] **Step 4: Verify live**: screenshot `qs ipc call settings open network` with the cable in (card at the top, name, IP) and out (card gone or at the old place). Ask the user to test the details button and one IPv4 edit left to revert (no input injection here). `qs log` clean.

- [ ] **Step 5: Notes**: add a short entry to `docs/rice-progress.md`, including that iPhone tethering needs `usbmuxd` (for the future package list). Rerun the Task 1 test.
