# Wi-Fi QR code and connection quality Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (native execution, chosen by the user). Steps use checkbox syntax.

**Goal:** Share a saved Wi-Fi by QR code and show live connection quality in Settings > Network.

**Architecture:** Pure parsing in `services/NetShareLogic.js`; `modules/settings/WifiQr.qml` reads the secret and runs `qrencode`; `services/NetQuality.qml` owns the `ping` processes and byte counters; `modules/settings/QualityCard.qml` shows them.

**Tech Stack:** Quickshell (QML), nmcli, qrencode, iputils ping, `ip -j`.

**Spec:** `docs/superpowers/specs/2026-12-05-network-qr-latency-design.md`

## Global Constraints

- The password reaches `qrencode` on stdin only: never argv, log or file; read only while the view is open.
- QR is dark on white in every theme. No QR button for Enterprise profiles.
- Internet target `1.1.1.1`, one probe per second, loss over the last 30 probes.
- Nothing runs while the Network page is not visible.
- No commit unless the user asks.

## Review Focus

1. SSID or password containing `\ ; , : "`: escaped in the payload (Task 1 test).
2. Password not readable (agent-owned) or WEP: message, no code (Task 1 test).
3. Reply arriving after "no answer yet": replaces the lost sample (Task 1 test).
4. Link drops and `ping` goes silent: lost samples, never a stale value (Task 3).
5. Byte counter reset or interface change: no negative or spike rate (Task 1 test).

### Task 1: Pure logic

**Files:** Create `quickshell/.config/quickshell/services/NetShareLogic.js`, `tests/qml/net_share_logic_test.qml`.

**Produces:** `wifiPayload({ssid,keyMgmt,password,hidden}) -> {payload} | {error}`; `parseShare(nmcliText) -> {ssid,keyMgmt,password,hidden}`; `qrRuns(asciiText) -> {size, runs:[{x,y,w}]} | null`; `parsePing(line) -> {seq, ms|null} | null`; `addSample(samples, sample, max) -> samples`; `stats(samples) -> {ms|null, loss|null}`; `level(ms) -> "none"|"good"|"fair"|"bad"` (good < 50, fair < 150); `byteRate(prev, cur, seconds) -> bytes/s | null`; `formatRate(bytesPerSecond|null) -> string`; `gatewayOf(routes, ifname) -> string`.

- [ ] Write the failing test; run it; expect load failure.
- [ ] Implement; run; expect all PASS.

### Task 2: QR view

**Files:** Create `modules/settings/WifiQr.qml` (`property string uuid`); modify `modules/settings/NetworkPage.qml` (button `\u{f0432}` on the current and saved rows, key `qr:<uuid>`, Loader active only while the page is visible and Settings open).

- [ ] Implement, check `qs log`, verify the rendered code on screen.

### Task 3: Connection quality

**Files:** Create `services/NetQuality.qml` (`property bool active`, `ifname`, `gateway`, `router`/`internet` stats, `down`/`up` bytes/s), `modules/settings/QualityCard.qml`; modify `NetworkPage.qml` (card right after the Wi-Fi card).

- `ping` runs as `setpriv --pdeathsig TERM -- ping -n -O -i 1 -W 1 <target>` with `LC_ALL=C`; a target silent for 2.5 s gets a lost sample; an exited `ping` restarts after 2 s while active.

- [ ] Implement, check `qs log`, compare with `ping`, confirm no `ping` remains after closing Settings.
