# Settings Network 3b-1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Network settings page, part 1: Wi-Fi (toggle, current network, scan, connect, password, hidden networks), saved networks (auto-connect, forget), Ethernet, Enterprise/eduroam, connection details with IPv4/DNS edit and a revert that survives the shell.

**Architecture:** `services/Network.qml` keeps its current API and adds live Wi-Fi/Ethernet state from `Quickshell.Networking` plus every action through one central `nmcli` runner (argv arrays, secrets masked in the log). `modules/settings/NetworkPage.qml` renders it as a column of cards. Manual IPv4/DNS changes on the active connection arm a `systemd-run --user` timer that reverts them unless the user keeps them.

**Tech Stack:** Quickshell QML (`Quickshell.Networking`, `Quickshell.Io`), NetworkManager 1.58 `nmcli`, systemd user units. Paths are relative to `quickshell/.config/quickshell/` unless they start with `docs/`.

**Spec:** `docs/superpowers/specs/2026-12-02-settings-network-design.md` (3b-1 parts and "Rulings after the builder check").

## Global Constraints
- Code, comments, commits in English; UI strings in English. No hex literals: colors from `Colors`, sizes from `Appearance`. No new dependency. No root.
- No test framework: verify with IPC (`qs ipc call network ...`), `nmcli`, `systemctl --user`, `qs log`, screenshots (`grim`). Commit per task only when the user asks (they asked for per-module commits in earlier phases; ask once before the first commit).
- Every `nmcli` call is an argv array through the central runner. The service never passes `-s` / `--show-secrets`. The runner logs argv with the value after `password`, `wifi-sec.psk`, `802-1x.password` (and any key containing `secret` or `psk`) replaced by `***`.
- Never delete or modify the user's profile "Roth 2.4G" except: disconnect/reconnect, auto-connect toggled and restored, IPv4/DNS edit test that is reverted in the same step. Test profiles are named `rice-test-*` and deleted at the end of each task.
- Revert unit name: `rice-net-revert-<uuid>`, delay 20 s.
- Scan (`scannerEnabled`) only while the Network page is visible and Wi-Fi is on.

## Review Focus
- Wi-Fi turned off (or rfkill) while the page is open: lists empty, no scan, no errors; turning it on resumes scanning.
- SSIDs with `:`, `\`, spaces, non-ASCII: `nmcli -t` escaping (`\:`, `\\`) parsed back exactly; connect works by UUID, not by name. Test with a `rice-test-a:b c` profile.
- Two profiles with the same SSID (e.g. an old duplicate): saved list shows both, connect picks the most recently used, Forget removes only the chosen UUID.
- NetworkManager restarted or `nmcli` failing (non-zero exit with no stderr): `lastError` set with a generic message, no stuck "Connecting..." state (timeout 45 s).
- Shell reload during the 20 s revert countdown: the systemd timer still reverts; the page on reopen shows no stale countdown (it reads `systemctl --user is-active rice-net-revert-<uuid>.timer`).

---

### Task 1: nmcli runner, saved profiles, details, IPC info
**Files:** Modify `services/Network.qml`.
**Interfaces (produces):**
- `run(args: list<string>, onDone: function(ok: bool, out: string, err: string))` - queued, one `Process` per call is fine; logs masked argv on failure.
- `splitTerse(line: string): list<string>` - splits an `nmcli -t` line on unescaped `:` and unescapes `\:` and `\\`.
- `saved: list<{uuid, name, ssid, autoconnect: bool, lastUsed: int, active: bool, enterprise: bool}>` - Wi-Fi profiles, last used first; `refreshSaved()`. Source: `nmcli -t -f NAME,UUID,TYPE,AUTOCONNECT,TIMESTAMP,ACTIVE connection show` filtered to `802-11-wireless`, then per profile `nmcli -t -f 802-11-wireless.ssid,802-11-wireless-security.key-mgmt connection show <uuid>` (one call per profile on refresh is acceptable).
- `networks: list<WifiNetwork>` deduped by name (strongest), connected first then signal; `scan(on: bool)`; `wifiDevice`, `wiredDevice` (existing), `ethernet: {present, hasLink, speed, profile}`.
- `details(uuid: string, cb: function(obj))` -> `{ipv4: [cidr], ipv6: [cidr], gateway, dns: [string], mac, frequency, security, ipv4Method: "auto"|"manual", manualAddress, manualPrefix, manualGateway, manualDns: [string], ignoreAutoDns: bool}`. Active values from `nmcli -t device show <dev>`, configured ones from `connection show <uuid>` fields `ipv4.method,ipv4.addresses,ipv4.gateway,ipv4.dns,ipv4.ignore-auto-dns`.
- `portal: bool` (connectivity == Portal), `openPortal()` -> `xdg-open http://neverssl.com`.
- IPC target `network`: `info(): string` (JSON: wifiEnabled, current {ssid, signal, security}, networks [{ssid, signal, security, known}], saved, ethernet), `scan(on: string)`.
- [ ] Implement; existing `icon`, `status`, `toggleWifi`, `wifiEnabled`, `wifiAvailable` unchanged. Refresh `saved` on start, on `Networking` device state changes and after every runner action.
- [ ] Create `nmcli connection add type wifi ifname wlp2s0 con-name 'rice-test-a:b c' ssid 'rice-test-a:b c' autoconnect no`; verify `qs ipc call network info` lists it with the exact name and "Roth 2.4G" as active; `scan on` then `info` matches `nmcli -t -f SSID,SIGNAL,SECURITY device wifi list` (signals within a few points); `scan off`. Delete the test profile. `qs log` clean.

### Task 2: Wi-Fi actions and errors
**Files:** Modify `services/Network.qml`.
**Interfaces (consumes):** Task 1. **Produces:**
- `connectNetwork(ssid: string)` - known: `connection up uuid <most recent>`; open/OWE: `device wifi connect <ssid> ifname <dev>`; PSK/SAE unknown: sets `needsPassword = ssid` and returns.
- `connectWithPassword(ssid, psk)` - known: `connection modify uuid <u> wifi-sec.psk <psk>` then `connection up uuid <u>`; unknown: `device wifi connect <ssid> password <psk> ifname <dev>`.
- `connectHidden(ssid, security: "open"|"psk"|"enterprise", psk: string, opts: var)` - `connection add type wifi ifname <dev> con-name <ssid> ssid <ssid> wifi.hidden yes [wifi-sec.key-mgmt wpa-psk wifi-sec.psk <psk>]` then `up`; enterprise delegates to `connectEnterprise` with `hidden: true`.
- `disconnectWifi()` (`device disconnect <dev>`), `forget(uuid)` (`connection delete uuid <u>`), `setAutoconnect(uuid, on)` (`connection modify uuid <u> connection.autoconnect yes|no`).
- `busy: string` (SSID being connected, "" otherwise; cleared on finish or after 45 s), `lastError: {text, ssid}` (cleared by the next action), `needsPassword: string`.
- `securityKind(n: WifiNetwork): "open"|"psk"|"enterprise"|"unsupported"` per the spec's mapping (`WpaEap`, `Wpa2Eap`, `Wpa3SuiteB192` enterprise; `Sae`, `Wpa2Psk`, `WpaPsk` psk; `Open`, `Owe` open; `Leap`, `StaticWep`, `DynamicWep`, `Unknown` unsupported).
- Error mapping: stderr containing "Secrets were required" or "802-1X supplicant" auth failure or reason NoSecrets -> `needsPassword = ssid`, text "Wrong password"; "No network with SSID" -> "Network not found"; otherwise the first line of stderr after "Error: ", or "Connection failed" when empty.
- IPC: `connect(ssid: string, password: string)` (empty password = `connectNetwork`), `disconnect()`, `forget(nameOrUuid: string)`.
- [ ] Implement.
- [ ] Verify: `qs ipc call network disconnect` -> `nmcli device` shows wlp2s0 disconnected; `qs ipc call network connect "Roth 2.4G" ""` reconnects with the stored secret. Create `rice-test-psk` (`ssid 'Roth 2.4G' wifi-sec.key-mgmt wpa-psk wifi-sec.psk wrongpass123 autoconnect no`), connect it by UUID through a temporary IPC hook or `connectWithPassword` path, expect `lastError.text == "Wrong password"` and `needsPassword == "Roth 2.4G"`; afterwards make sure "Roth 2.4G" is active again and delete `rice-test-psk`. `setAutoconnect` on "Roth 2.4G" off then on (`nmcli -f connection.autoconnect connection show "Roth 2.4G"` follows). `qs log` contains `***` and never `wrongpass123`.

### Task 3: Enterprise profiles
**Files:** Modify `services/Network.qml`.
**Interfaces (produces):** `connectEnterprise(ssid: string, opts: {eap: "peap"|"ttls", phase2: "mschapv2"|"pap"|"gtc", identity, anonymousIdentity, password, ca: "system"|"none"|"file", domain, caFile, hidden: bool})`. Existing profile for the SSID with `enterprise: true` is modified, else created.
- Args: `type wifi ifname <dev> con-name <ssid> ssid <ssid> wifi-sec.key-mgmt wpa-eap 802-1x.eap <eap> 802-1x.phase2-auth <phase2> 802-1x.identity <identity> 802-1x.password <password> 802-1x.password-flags 0` plus `802-1x.anonymous-identity` when set; `ca: "system"` -> `802-1x.ca-cert /etc/ssl/certs/ca-certificates.crt 802-1x.domain-suffix-match <domain>`; `"file"` -> `802-1x.ca-cert <caFile>`; `"none"` -> `802-1x.ca-cert ""` and no domain; `hidden` -> `wifi.hidden yes`. Then `connection up`. A failure keeps the profile (spec).
- Validation in the service (returns false + `lastError`): identity and password non-empty; `ca: "system"` needs a domain; `"file"` needs an existing file; GTC only with PEAP.
- [ ] Implement.
- [ ] Verify (no eduroam in range: the `up` fails with "not found", which is expected): for each ca option create `rice-test-eduroam` via a temporary IPC hook, then `nmcli -t -f 802-1x.eap,802-1x.phase2-auth,802-1x.identity,802-1x.ca-cert,802-1x.domain-suffix-match,802-1x.password-flags connection show rice-test-eduroam` shows `peap`, `mschapv2`, the identity, the expected cert/domain, flags `0 (none)`; calling it twice leaves one profile; validation rejects a missing domain. Remove the hook and the profile. Password absent from `qs log`.

### Task 4: IPv4/DNS edit with a revert that survives the shell
**Files:** Modify `services/Network.qml`.
**Interfaces (produces):** `setIpv4(uuid: string, cfg: {method: "auto"|"manual", address, prefix: int, gateway, dns: list<string>, ignoreAutoDns: bool}): bool`; `pendingRevert: {uuid, deadline}` or null; `keepIpv4()`; `revertIpv4()`; `validIpv4(s)`, `inSubnet(ip, address, prefix)` helpers.
- Validation: dotted IPv4, prefix 0..32, gateway inside the subnet (when given), each DNS a valid IPv4 (IPv6 DNS allowed if it parses as IPv6), manual needs an address.
- Active connection: read current configured values (`details`), start `systemd-run --user --unit=rice-net-revert-<uuid> --on-active=20s nmcli connection modify uuid <uuid> ipv4.method <old> ipv4.addresses <old> ipv4.gateway <old> ipv4.dns <old> ipv4.ignore-auto-dns <old>` - the up after modify needs a second command: use `--on-active=20s sh -c 'nmcli ... && nmcli connection up uuid <uuid>'` with every value passed as a positional parameter (`sh -c '... "$1" ...' rice-revert <values>`), never interpolated. Then modify + `connection up`. `keepIpv4()` -> `systemctl --user stop rice-net-revert-<uuid>.timer`; `revertIpv4()` -> `systemctl --user start rice-net-revert-<uuid>.service`. Inactive connection: modify only, no timer.
- On start and when the page opens, `pendingRevert` is rebuilt from `systemctl --user list-timers 'rice-net-revert-*' --output=json` (deadline from `next` time).
- [ ] Implement.
- [ ] Verify on "Roth 2.4G" (currently DHCP 192.168.100.10/24): set manual `192.168.100.10/24`, gateway from `ip route`, DNS `1.1.1.1` -> `nmcli -f ipv4.method,ipv4.dns connection show "Roth 2.4G"` manual / 1.1.1.1 and `ping -c1 1.1.1.1` works; `systemctl --user list-timers` lists the unit; then `pkill -x qs; qs -d` and wait 25 s -> method back to `auto`, DNS empty, connectivity restored. Repeat, call `keepIpv4()` (timer gone, manual stays), then `setIpv4` back to auto and `keepIpv4()` again (that change also arms a timer) -> profile is DHCP as before. Validation rejects `192.168.100.300`, prefix 33, gateway `10.0.0.1` with `/24`.

### Task 5: TextField component and NetworkPage (Wi-Fi, available, saved, hidden, Ethernet)
**Files:** Create `components/TextField.qml`, `modules/settings/NetworkPage.qml`; modify `modules/settings/SettingsWindow.qml` (`network` ready: true, keywords add "Hidden network", "Enterprise", "Forget network", "Auto-connect", "Gateway", "Captive portal"; `network: networkPage` in the loader map).
**Interfaces (produces):** `TextField { text; placeholder: string; password: bool (echo mode + show/hide eye button); valid: bool (red border when false and not empty); signal accepted() }` styled like the existing inline `TextInput`s (`BluetoothPage.qml:50`). Existing inline inputs are not migrated.
- [ ] Cards per the spec sketch: Wi-Fi (Toggle `Network.wifiEnabled`/`toggleWifi()`; current network row: signal icon, SSID, "Connected · <security>", Details, Disconnect; portal row "Sign-in required" + Open when `Network.portal`); Available networks (header with spinner while scanning; rows from `Network.networks` without the connected one: signal glyph, lock for secured, "Saved" mark, "Unsupported security" dimmed; click -> `connectNetwork`; inline password row when `needsPassword` matches or the network is PSK and unknown; Enterprise networks open the Enterprise form from Task 6 - a placeholder row until then; "Connecting..." while `busy`; `lastError` under the row in `Colors.red`); "Join other network..." row expanding to SSID + Segmented Open/Password/Enterprise + password; Saved networks (name, last used, Auto-connect Toggle, Forget -> inline "Forget <name>? Forget / Cancel"); Ethernet card only when `Network.ethernet.present`.
- [ ] One expanded row at a time (page property `expanded: string` key). Scan lifecycle: `Network.scan(true)` when visible and Wi-Fi on, `scan(false)` on hide, on destruction and when `ShellState.settingsOpen` goes false.
- [ ] Verify: `qs ipc call settings open network`, screenshots dark and light (`qs ipc call theme setMode light`, then back); `nmcli -f WIFI-PROPERTIES device show` is not needed - check scanning via `qs ipc call network info` updating while open and a log line or property showing scanner off after `qs ipc call settings close`; `qs log` clean.

### Task 6: Enterprise form, details and IPv4/DNS editor on the page
**Files:** Create `modules/settings/EnterpriseForm.qml`, `modules/settings/ConnectionDetails.qml`; modify `modules/settings/NetworkPage.qml`.
**Interfaces (consumes):** Tasks 3 and 4. **Produces:** `EnterpriseForm { ssid: string; hidden: bool; signal done() }`, `ConnectionDetails { uuid: string; active: bool }`.
- [ ] EnterpriseForm: EAP Segmented PEAP/TTLS; inner auth Dropdown (PEAP: MSCHAPv2, GTC; TTLS: MSCHAPv2, PAP); identity ("Username or e-mail"); anonymous identity (optional); password TextField; Certificate Dropdown in this order: "System certificates + domain" (default; Domain field prefilled from the identity after `@`, updated while the domain field is untouched), "Don't validate", "Certificate file" (path field + Browse via zenity/kdialog like `WallpaperPage`). "Don't validate" shows exactly: "Without validation, a fake network with the same name can capture your password." Connect disabled until the service validation would pass. On failure the form stays open with its values and an empty password.
- [ ] ConnectionDetails (fold-out from Details on the current network, Ethernet and saved rows): read-only rows IPv4, IPv6, Gateway, DNS, MAC, Frequency, Security; Edit -> IPv4 Segmented Automatic/Manual (address, prefix, gateway fields), DNS Segmented Automatic/Custom (comma-separated servers + "Ignore automatic DNS" Toggle), Apply. While `Network.pendingRevert.uuid === uuid`: row "Keep these settings? Reverting in N s" + Keep / Revert.
- [ ] Verify: screenshots of the form (each certificate option) and of details + the countdown row (driven by Task 4's IPC/hook path); Escape closes the window without leaving a running countdown other than the systemd timer; `qs log` clean. Clicks are not verifiable here: list them as user tests.

### Task 7: Docs
**Files:** Modify `docs/rice-progress.md`, `design/references/settings/brief.md` (3b split into 3b-1 / 3b-2 with the speed test).
- [ ] Progress entry with verified / not verified lists (real eduroam at the university, Ethernet, captive portal, clicks) and gotchas; Next = Settings phase 3b-2 (VPN, proxy, speed test), then the GTK/Qt font sync.
