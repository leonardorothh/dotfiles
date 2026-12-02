# Settings Network 3b-2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Network settings page, part 2: VPN profiles (WireGuard, OpenVPN import, up/down/remove, VPN mark in the network icon), system proxy (gsettings + environment, restored by Hyprland), and a Cloudflare speed test with an original "pulse" animation.

**Architecture:** VPN state and actions go into the existing `services/Network.qml` through its `nm()` / `run()` runner (spec: one `Network.qml`). Proxy and speed test get their own small services (`services/Proxy.qml`, `services/SpeedTest.qml`) backed by testable scripts (`scripts/apply-proxy.sh`, `scripts/speedtest.sh`). The page gains three card files appended to `NetworkPage.qml`'s column, so `NetworkPage.qml` (449 lines) does not grow much.

**Tech Stack:** Quickshell QML (`Quickshell.Io`), NetworkManager 1.58 `nmcli`, `gsettings`, systemd user env, `curl`, bash. Paths are relative to `quickshell/.config/quickshell/` unless they start with `docs/` or `hypr/`.

**Spec:** `docs/superpowers/specs/2026-12-02-settings-network-design.md` (sections "3b-2: VPN", "3b-2: Proxy", "3b-2: Speed test", "Paths and conventions", Verification 3b-2).

## Global Constraints
- Code, comments, commits in English; UI strings in English. No hex literals: colors from `Colors`, sizes from `Appearance`. No new dependency (`curl`, `zenity`, `gsettings`, `dbus-update-activation-environment` are installed; `wg` and `kdialog` are not). No root.
- No test framework: verify with IPC (`qs ipc call network ...`), `nmcli`, `gsettings get`, `systemctl --user show-environment`, running the scripts directly, `qs log`, screenshots (`grim`). Commit per task only when the user asks.
- Every `nmcli` call goes through `Network.nm()` / `run()` as argv. VPN secrets (`vpn.secrets`, `+vpn.secrets`, `password=...` values) are masked: extend `_isSecretKey` so the value after `+vpn.secrets` / `vpn.secrets` is `***`, and never log a `password=` argv element in clear.
- Never touch the profile "Roth 2.4G". Test VPN profiles are named `rice-test-*`, use `AllowedIPs = 10.99.0.0/24` only (never `0.0.0.0/0`: that would route all traffic into a dead tunnel), and are deleted at the end of the task.
- Imported VPN profiles get `connection.autoconnect no` right after import (a VPN comes up only when the user asks).
- OpenVPN plugin check: file `/usr/lib/NetworkManager/VPN/nm-openvpn-service.name`. It is absent on this machine. Hint text: `Install networkmanager-openvpn: sudo pacman -S networkmanager-openvpn`.
- Proxy env file: `~/.config/environment.d/90-rice-proxy.conf` (directory may not exist: create it). The card says: "Terminals and apps already open keep the old proxy until restarted."
- Speed test contacts Cloudflare only on Start / IPC. The datacenter comes from the response header `colo:` (verified 2026-12-02: `colo: POA`; `cf-meta-colo` is only listed in `access-control-expose-headers`). History: last 5 results.
- Animations follow `Look.animations` (off -> static drawing, numbers set without counting).

## Review Focus
- WireGuard file whose basename is not a valid interface name (longer than 15 chars, spaces): `nmcli connection import` fails; the user must see NM's message, not nothing. Test with `rice-test-wireguard-too-long.conf`.
- No network while the speed test runs (Wi-Fi off, DNS fails): the run ends within 15 s with "No connection to the speed test server", no partial result saved to history, animation stops.
- Cancel / closing the settings window mid-test: the `curl` process is killed (no orphan `curl` in `pgrep -a curl`), state back to idle.
- Proxy fields with junk ("host" without port, port 99999, spaces): Apply disabled with the field marked invalid; nothing written. None after Manual clears gsettings mode, the env file and the systemd env.
- Shell restart with a VPN up: `vpns` shows it active again (read from `nmcli`, not remembered), and the network icon keeps the VPN mark.

---

### Task 1: VPN in the service
**Files:** Modify `services/Network.qml`.
**Interfaces (produces):**
- `vpns: list<{uuid, name, type: "wireguard"|"openvpn"|"vpn", active: bool, state: "activated"|"activating"|"deactivating"|""}>`, refreshed by `refreshVpns()` from `nmcli -t -f NAME,UUID,TYPE,ACTIVE,STATE connection show` (types `wireguard` and `vpn`; for `vpn` read `vpn.service-type` in the existing second `connection show <uuids>` style call and map `org.freedesktop.NetworkManager.openvpn` to `"openvpn"`). Called wherever `refreshSaved()` is (same debounce timer and `nmcli monitor`).
- `vpnActive: bool` (any `active`), `vpnBusy: string` (uuid while an action runs), `vpnError: {uuid, text}` (cleared by the next VPN action).
- `openvpnAvailable: bool` (FileView or `test -e` probe on the plugin file at start).
- `vpnUp(uuid)`, `vpnDown(uuid)` (`connection up|down uuid <u>`), `vpnRemove(uuid)` (`connection delete uuid <u>`).
- `vpnImport(path: string, username: string, password: string)`: type from extension (`.conf` -> `wireguard`, `.ovpn` -> `openvpn`, else `vpnError` "Unsupported file"); `.ovpn` without plugin -> `vpnError` with the hint text. Runs `connection import type <t> file <path>`, takes the new UUID from nmcli's stdout (`Connection '<name>' (<uuid>) successfully added.`), then `connection modify uuid <u> connection.autoconnect no` and, for OpenVPN with a username, `vpn.user-name <user> +vpn.data password-flags=0 +vpn.secrets password=<pw>`.
- `vpnNeedsLogin(path, cb(bool))`: true when the `.ovpn` has a line `auth-user-pass`.
- `icon` / `status`: with `vpnActive`, `status` gets the suffix ` · VPN` and the bar/control center icon shows a VPN glyph (builder's call, e.g. `\u{f0582}` md-vpn, checked with `fc-match`'s Nerd font).
- IPC on target `network`: `vpn(action: string, name: string): string` - `list` returns JSON of `vpns`; `up|down <name>` by name or uuid; `import <path>` (no login). Add `vpns` and `vpnActive` to `info()`.
- [ ] Implement.
- [ ] Verify: write the test file `rice-test-wg.conf` in the session scratchpad (not `/tmp`) with `[Interface] PrivateKey = <head -c32 /dev/urandom | base64>`, `Address = 10.99.0.2/24`, `[Peer] PublicKey = <another random base64>`, `AllowedIPs = 10.99.0.0/24`, `Endpoint = 192.0.2.1:51820`. `qs ipc call network vpn import <path>` -> `nmcli -f connection.autoconnect connection show rice-test-wg` is `no`; `vpn up rice-test-wg` -> `nmcli connection show --active` lists it and `info` has `vpnActive: true`; `ping -c1 1.1.1.1` still works; `vpn down` -> inactive; Review Focus file `rice-test-wireguard-too-long.conf` -> `vpnError.text` is nmcli's message; `.ovpn` import -> hint error (no plugin); remove via the service -> gone from `nmcli connection show`. Restart test: up, `pkill -x qs; qs -d`, `info` shows it active; then down and remove. `qs log` clean, no private key or password in it.

### Task 2: Proxy service, apply script, Hyprland env
**Files:** Create `scripts/apply-proxy.sh`, `services/Proxy.qml`; modify `services/Settings.qml` (new `network` JsonObject), `hypr/.config/hypr/lua/config/rice.lua`.
**Interfaces (produces):**
- `Settings.network`: `JsonObject { proxy: JsonObject { mode: "none"; http: ""; https: ""; socks: ""; ignore: ["localhost", "127.0.0.0/8", "::1"]; pacUrl: "" }; speedHistory: [] }` (alias `network` like the others).
- `scripts/apply-proxy.sh <mode> <http> <https> <socks> <ignore-comma-list> <pacUrl>` (each "host:port" or ""): sets `org.gnome.system.proxy mode` (`none`|`manual`|`auto`), `autoconfig-url`, `ignore-hosts` (gsettings array syntax), `org.gnome.system.proxy.{http,https,socks} host|port` (empty -> host "" port 0); manual mode writes `~/.config/environment.d/90-rice-proxy.conf` with `http_proxy=http://<http>`, `https_proxy=http://<https>`, `all_proxy=socks5://<socks>` (each only if set), `no_proxy=<ignore>` plus upper-case copies, then `systemctl --user set-environment` the same pairs and `dbus-update-activation-environment --systemd` them; none/auto delete the file, `systemctl --user unset-environment` and `dbus-update-activation-environment --systemd` with empty values for all 8 names. Exit non-zero with a message on stderr if any step fails.
- `Proxy` singleton: `validHostPort(s): bool` (host non-empty without spaces, port 1..65535), `validPac(s)` (`http(s)://` or `file://`), `apply(cfg): bool` (validates, writes `Settings.network.proxy`, runs the script via argv, sets `lastError` on failure), `lastError: string`, `busy: bool`. IPC target `proxy`: `get(): string` (JSON of the setting), `set(mode, http, https, socks)` test hook.
- `rice.lua`: when `settings.network.proxy.mode == "manual"`, `hl.env` the same 8 variables (built the same way as the script; ignore list joined with `,`).
- [ ] Implement.
- [ ] Verify: run the script directly with manual `127.0.0.1:3128` x3 and ignore `localhost,127.0.0.0/8`: `gsettings get org.gnome.system.proxy mode` = `'manual'`, `gsettings get org.gnome.system.proxy.http port` = `3128`, file content, `systemctl --user show-environment | grep -i proxy` lists 8 lines. Then `none`: mode `'none'`, file gone, no proxy lines. Same through `qs ipc call proxy set manual ...` and `set none ...` (Settings file updated). Validation: `host`, `host:99999`, `a b:80` rejected. `hyprctl reload` with manual saved -> `hyprctl configerrors` empty (then set none again). Leave the system at `none`.

### Task 3: Speed test script and service
**Files:** Create `scripts/speedtest.sh`, `services/SpeedTest.qml`; modify `services/Network.qml` (IPC `speedtest`).
**Interfaces (produces):**
- `scripts/speedtest.sh` prints JSON lines on stdout, one per event, and exits 0 on success:
  `{"t":"colo","colo":"POA"}`, `{"t":"ping","ms":24.1}` (x10, each from `curl -w` `time_starttransfer - time_pretransfer` on `__down?bytes=0`), `{"t":"down","mbps":87.2,"bytes":1000000}` per chunk, `{"t":"up","mbps":20.1,"bytes":1000000}` per chunk, `{"t":"done"}`; on failure `{"t":"error","text":"No connection to the speed test server"}` and exit 1. Download chunks 100 kB, 1 MB, 10 MB, 25 MB, 50 MB, repeating the last, until 8 s total for the phase; upload the same sizes from a temp file in `$XDG_RUNTIME_DIR` (removed on exit via `trap`) POSTed to `__up`. Every curl gets `--max-time 15` and `--connect-timeout 5`. mbps from curl's `speed_download` / `speed_upload` (bytes/s * 8 / 1e6).
- `SpeedTest` singleton: `phase: "idle"|"ping"|"down"|"up"|"done"|"error"`, `pings: list<real>`, `pingMs`, `jitterMs` (mean absolute difference of consecutive pings), `downMbps`, `upMbps` (latest chunk = live value; final = mean of the chunks of the phase excluding the first), `colo`, `error`, `lastRun` (epoch s), `start()`, `cancel()` (kills the process), `history` = `Settings.network.speedHistory` (append `{time, pingMs, jitterMs, downMbps, upMbps, colo}` only on `done`, keep 5).
- IPC on `network`: `speedtest(action: string): string` - `start` starts it, `status` returns JSON of the state above, `cancel` stops it. Deviation from the spec ("runs it, prints the result"): an IPC call cannot block for 20 s, so the result is read with `status`.
- [ ] Implement.
- [ ] Verify: run the script directly -> 10 ping lines, down/up lines, done, exit 0, about 16-20 s total; with Wi-Fi off (`nmcli radio wifi off`, then on again right after) -> error line within 15 s, exit 1. Through IPC: start, poll status until done, `~/.config/rice/settings.json` has one history entry; start + `cancel` -> `pgrep -a curl` empty, phase idle, no history entry added. `qs log` clean.

### Task 4: Page cards (VPN, Proxy, Speed test with the pulse)
**Files:** Create `modules/settings/VpnCard.qml`, `modules/settings/ProxyCard.qml`, `modules/settings/SpeedTestCard.qml`, `modules/settings/SpeedPulse.qml`; modify `modules/settings/NetworkPage.qml` (append the three cards after Ethernet), `modules/settings/SettingsWindow.qml` (keywords: "WireGuard", "OpenVPN", "Import VPN", "Speed test", "PAC").
**Interfaces (consumes):** Tasks 1-3. **Produces:** `SpeedPulse { phase: string; rate: real (Mbps, 0 when idle); pings: list<real>; accent: color; animated: bool }`.
- [ ] VpnCard: header "VPN" + "Import..." `PillButton` (zenity `--file-selection --file-filter="VPN | *.conf *.ovpn"`; without zenity a path `TextField` + Import). `.ovpn` needing login (`vpnNeedsLogin`) opens an inline username/password row before import; `.ovpn` without the plugin shows the hint row instead. One row per `Network.vpns`: shield/vpn icon, name, type label, state ("Connected", "Connecting...", error in `Colors.red`), `Toggle` up/down, Remove -> inline "Remove <name>? Remove / Cancel". Empty list: "No VPN profiles". Uses the page's single `expanded` key.
- [ ] ProxyCard: `Segmented` None / Manual / Automatic; Manual: HTTP, HTTPS, SOCKS `TextField`s ("host:port", `valid` from `Proxy.validHostPort`, empty allowed), Ignored hosts (comma list); Automatic: PAC URL field. Draft copy of `Settings.network.proxy`; Apply enabled only when the draft differs and is valid; Revert resets the draft. Note line with the exact Global Constraints text.
- [ ] SpeedPulse (Canvas or Shapes, about 180 px square, centered in the card): a ring; ping phase: a sweep line rotating, one dot on the rim per received ping; down: particles move from the rim to the center; up: from the center to the rim; particle count and speed scale with `rate` (log scale, clamped); center text counts up to the live value (`Behavior` on a number, `Appearance` duration) with the unit below. Colors `Colors.primary` (down/ping) and `Colors.tertiary` (up). `animated: false` -> static ring and final numbers, no timer running. Idle: ring + "Start" hint; error: ring in `Colors.red`.
- [ ] SpeedTestCard: SpeedPulse, Start / Cancel / Run again `PillButton`, rows Ping (`<ms> ms · jitter <ms> ms`), Download, Upload (Mbps, one decimal), Server (`colo`), Last run (relative time); sparkline of the last 5 download results (Shape polyline, `Colors.primary`) with up values in `Colors.tertiary`. Cancel when the page hides or `ShellState.settingsOpen` goes false.
- [ ] Verify: `qs ipc call settings open network`, scroll to the new cards (the page's flickable `contentY` through a temporary hook or resize), screenshots in dark and light: VPN with a `rice-test-wg` profile up and with the plugin hint, Proxy Manual with an invalid field, speed test during download and after done. `Look.animations` off -> screenshot static. Delete the test profile afterwards. `qs log` clean. Clicks are user tests.

### Task 5: Docs
**Files:** Modify `docs/rice-progress.md`, `design/references/settings/brief.md` (3b-2 done).
- [ ] Progress entry with verified / not verified lists (OpenVPN import needs the plugin, real VPN endpoint, apps honoring the proxy, clicks) and new gotchas; Next = 3b-1 deferred minors, then the GTK/Qt font sync.
