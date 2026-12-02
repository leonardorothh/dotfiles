# Settings: Network section (phase 3b)

## Intent
The user wants to manage networking from the settings window instead of relying on GNOME tools. Day to day that means home Wi-Fi and the university's eduroam (login + password, "no CA certificate is required" in GNOME today). VPN, proxy and IP/DNS editing are wanted so the rice is complete, not for a current need. Part of the settings center brief (`design/references/settings/brief.md`, phase 3).

Delivered in two parts, each with its own plan and commit:
- **3b-1:** Wi-Fi, saved networks, Ethernet, Enterprise / eduroam, connection details with IP/DNS view and edit.
- **3b-2:** VPN (WireGuard, OpenVPN) and system proxy.

## Goals
3b-1:
- Wi-Fi card: on/off toggle, current network with signal, security and a Disconnect button, captive portal notice ("Sign-in required" + Open).
- Available networks: scanned while the page is visible, sorted by signal, icon per signal level, lock for secured, "Saved" mark. Click connects: open networks at once, WPA/WPA2/WPA3 Personal with an inline password field, Enterprise with the Enterprise form.
- "Join other network..." for hidden SSIDs (SSID, security, password or Enterprise form).
- Saved networks: every saved Wi-Fi profile, also out of range, with Auto-connect toggle and Forget (with inline confirmation).
- Ethernet card when a wired device exists: link state, speed, connected profile.
- Connection details (fold-out per active or saved connection): IPv4/IPv6 addresses, gateway, DNS, MAC, frequency/band, security. Edit IPv4: Automatic (DHCP) or Manual (address/prefix, gateway); DNS: Automatic or custom servers (with "ignore automatic DNS").
- Failures are shown: wrong password brings the password field back, others show NetworkManager's reason.

3b-2:
- VPN card: list of VPN and WireGuard profiles with connect toggle, state, Remove (confirmation). "Import..." takes a `.conf` (WireGuard) or `.ovpn` (OpenVPN). OpenVPN import asks for username/password when the file needs them.
- Proxy card: None / Manual (HTTP, HTTPS, SOCKS host + port, ignored hosts) / Automatic (PAC URL).
- Network icon in the bar/control center reflects an active VPN.

## Non-goals
- A NetworkManager secret agent (approach B, rejected by the user for now). Secrets are given in the page and stored by NetworkManager in the profile.
- EAP-TLS (client certificates), OpenConnect/Cisco, L2TP, PPTP, other VPN plugins.
- IPv6 editing (view only), routes, MTU, MAC randomization, connection priority, metered flag.
- Wi-Fi hotspot, multiple Wi-Fi adapters (first Wi-Fi device only).
- Changing the control center Wi-Fi tile behavior.

## Anti-goals
- A connection attempt that fails silently.
- Leaving the user offline after a manual IP/DNS edit: the change must be easy to undo (see "Keep these settings?").
- Credentials in the shell's own files or logs (`settings.json`, `qs log`). Passwords go only to NetworkManager.

## Constraints
- NetworkManager 1.58; Quickshell `Quickshell.Networking` covers devices, Wi-Fi scan (`WifiDevice.scannerEnabled`), networks (`name`, `signalStrength`, `security`, `connected`, `known`, `state`, `stateChanging`, `connect()`, `connectWithPsk(psk)`, `disconnect()`, `forget()`, signal `connectionFailed(reason)`), wired device (`linkSpeed`, `hasLink`), `Networking.wifiEnabled`, `connectivity` (with portal state). It does not cover Enterprise, hidden networks, out-of-range saved profiles, IP/DNS, VPN or proxy: those use `nmcli` through `Process` (argv arrays, never a shell string with user input).
- No secret agent runs on the system (no GNOME, no nm-applet). Without one, NetworkManager cannot ask for a password later: every secret must be stored in the profile at creation (`*-flags 0`, system-owned).
- No VPN plugin installed. WireGuard is native to NetworkManager. OpenVPN needs `networkmanager-openvpn` (AUR-free, in `extra`): without it, `.ovpn` import is disabled with a hint giving the install command.
- The machine has Wi-Fi only (`wlp2s0`), no Ethernet adapter; current profile "Roth 2.4G" (WPA-PSK, DHCP).
- Screen 1366x768; settings window 900x600. UI strings in English.

## Approaches
1. **Quickshell.Networking for live Wi-Fi/Ethernet state + `nmcli` for the rest (chosen by the user).** Live signals for the common path, CLI for what the API lacks. Same pattern as Bluetooth (service + CLI). Cost: no prompt when NetworkManager needs a secret on its own (changed password, VPN with one-time password); covered by showing the password field again on failure.
2. Approach 1 plus an own secret agent (`scripts/nm-agent.py`, like `bt-agent.py`): GNOME-like prompts anywhere. Rejected for now; can be added later on top of 1 without changing the page.
3. Everything through `nmcli` with polling: rejected, slower and loses the live signals the API already gives.

## Design

### Service `services/Network.qml` (extended)
- Keeps every current property (bar and control center use `icon`, `status`, `wifiEnabled`, `wifiAvailable`, `toggleWifi`).
- `networks`: scanned Wi-Fi networks, deduplicated by SSID (strongest wins), sorted connected first then by signal. `scan(on)` sets `scannerEnabled`.
- `saved`: Wi-Fi profiles from `nmcli -t -f NAME,UUID,TYPE,AUTOCONNECT,TIMESTAMP connection show`, refreshed on start, after every change made by the service, and when the API's `known`/device state changes.
- `connectNetwork(network)`, `connectWithPassword(network, psk)`, `connectEnterprise(ssid, opts)`, `connectHidden(ssid, security, secret | opts)`, `disconnectWifi()`, `forget(uuid)`, `setAutoconnect(uuid, on)`.
- `details(uuid | device)`: addresses, gateway, DNS, MAC, frequency, security, IPv4 method (from `nmcli -t -f ... connection show <uuid>` and `device show <dev>`).
- `setIpv4(uuid, {method, address, prefix, gateway, dns: [], ignoreAutoDns})`: validates input (IPv4 syntax, prefix 0-32, gateway inside the subnet), `nmcli connection modify`, then `nmcli connection up` if active.
- `lastError` ({text, ssid}), cleared on the next action. Wrong password (reason from `connectionFailed` or `nmcli` exit / message) sets `needsPassword` for that SSID so the page reopens the field.
- `portal`: true when `Networking.connectivity` reports a portal; `openPortal()` runs `xdg-open http://neverssl.com`.
- IPC target `network`: `info` (devices, networks, saved, active details as JSON, no secrets), `scan on|off`, `connect <ssid> [password]`, `disconnect`, `forget <name|uuid>`.

### Enterprise / eduroam
- Form fields: SSID (prefilled), EAP method (PEAP default, TTLS), inner authentication (MSCHAPv2 default, PAP, GTC; MSCHAPv2/PAP for TTLS), identity (user or e-mail), anonymous identity (optional), password, certificate:
  - **"Don't validate"** - matches what the user does in GNOME today. Shows a one-line warning: a fake "eduroam" can capture the password.
  - **"System certificates + domain"** (recommended, shown first) - `802-1x.ca-cert /etc/ssl/certs/ca-certificates.crt` + `802-1x.domain-suffix-match <domain>`; domain field prefilled from the part after `@` in the identity.
  - **"Certificate file"** - path to a CA file.
- Created with `nmcli connection add type wifi ssid <ssid> wifi-sec.key-mgmt wpa-eap 802-1x.eap <peap|ttls> 802-1x.phase2-auth <inner> 802-1x.identity ... 802-1x.password ... 802-1x.password-flags 0 ...`, then `nmcli connection up`. On failure the profile stays, the form reopens with its values (password empty) so the user can fix and retry; Forget removes it.
- A scanned network whose `security` is an Enterprise type opens this form instead of the password field.

### "Keep these settings?" (IPv4/DNS edit)
- After applying a manual IPv4/DNS change on the active connection, a 20 s countdown row: "Keep these settings?" Keep / Revert. No answer reverts to the previous values (saved before the change) and reconnects. Changes to inactive profiles apply without countdown.

### Page `modules/settings/NetworkPage.qml`
- Cards: Wi-Fi, Available networks, Saved networks, Ethernet (only with a wired device), then in 3b-2 VPN and Proxy. Uses `SettingsCard`, `SettingRow` (with icon), `Toggle`, `PillButton`, `Dropdown`, `Segmented`, text fields as in the existing pages.
- Scanning only while the page is visible and Wi-Fi is on.
- One expanded row at a time (password field, Enterprise form, details/edit, forget confirmation).
- Section `network` registered `ready: true`; keywords extended (Hidden network, Enterprise, Forget, Auto-connect, Gateway, Captive portal, WireGuard, OpenVPN).

```
Wi-Fi                                             [ on ]
 wifi  Roth 2.4G   Connected · WPA2   [Details] [Disconnect]
AVAILABLE NETWORKS                              scanning...
 wifi  eduroam            Enterprise              >
 wifi  Vizinho 5G         WPA2                     >
        Password [••••••••        ]   [Connect] [Cancel]
 Join other network...
SAVED NETWORKS
 Roth 2.4G                  Auto-connect [on]   [Forget]
 eduroam                    Auto-connect [on]   [Forget]
```

### 3b-2: VPN
- `Network.vpns` from `nmcli connection show` (type `vpn` or `wireguard`), active state from `nmcli connection show --active`. `vpnUp(uuid)`, `vpnDown(uuid)`, `vpnRemove(uuid)`, `vpnImport(path, username?, password?)`: `nmcli connection import type wireguard|openvpn file <path>`; for OpenVPN with user/password auth, `connection modify <uuid> vpn.user-name ... +vpn.secrets password=... vpn.data password-flags=0` after import.
- Plugin check: `/usr/lib/NetworkManager/VPN/nm-openvpn-service.name` exists. Missing: Import of `.ovpn` disabled with "Install networkmanager-openvpn" and the exact `sudo pacman -S networkmanager-openvpn` command.
- File picker: zenity or kdialog like the Wallpaper page, else a path field.
- `Network.vpnActive` drives a VPN mark in `Network.icon`/`status` (builder's call on the glyph).
- IPC `network vpn list|up <name>|down <name>`.

### 3b-2: Proxy
- Saved in `Settings.network.proxy` ({mode: none|manual|auto, http, https, socks (each "host:port"), ignore: [], pacUrl}). No credentials field (non-goal).
- Applied on Save of the card (it has its own Apply button; no live preview):
  - `gsettings set org.gnome.system.proxy mode|autoconfig-url|ignore-hosts` and `org.gnome.system.proxy.http|https|socks host|port` (GTK apps, Firefox, GIO).
  - `~/.config/environment.d/90-rice-proxy.conf` with `http_proxy`/`https_proxy`/`all_proxy`/`no_proxy` (+ upper-case) for manual mode, removed for none/auto; plus `systemctl --user set-environment` / `unset-environment` and `dbus-update-activation-environment` so services and newly activated apps see it.
  - `lua/config/rice.lua` sets the same env with `hl.env` at Hyprland start.
  - The card says that terminals and apps already open keep the old values until restarted.

### 3b-2: Speed test (added 2026-12-02, approved by the user)
- The user asked for a basic speed test, "creative, with a small animation". Last card of the Network page.
- Backend: `curl` against Cloudflare's public endpoints (`https://speed.cloudflare.com/__down?bytes=<n>`, POST `https://speed.cloudflare.com/__up`). No new dependency (`speedtest-cli` is not installed). Contacts Cloudflare only when the user presses Start.
- Measures: ping and jitter (about 10 small requests), download and upload (chunks of growing size, about 8 s each, live value updated after each chunk), server datacenter from the `cf-meta-colo` response header.
- Animation (original, no gauge): a circular "pulse". Ping phase: a radar sweep, each reply a dot on the rim. Download: particles flow from the edge to the center. Upload: particles flow from the center outward. Particle speed and density follow the measured rate; the center number counts up to the value. Colors `Colors.primary` / `Colors.tertiary`; static when `Look` animations are off.
- Result rows: Ping (+ jitter), Download, Upload, server, time of last run, Run again / Cancel. Clear error with no network.
- Last 5 results kept in `Settings.network.speedHistory` ({time, pingMs, jitterMs, downMbps, upMbps, colo}) with a small sparkline.
- IPC `network speedtest` (runs it, prints the result as JSON).

### Paths and conventions
- Scripts, if any are needed, live in `quickshell/.config/quickshell/scripts/`. Every `nmcli` call is an argv array; passwords are passed as argv to `nmcli` (visible in `/proc` for a moment to the same user only; accepted) and never logged: the service logs the command with secret values replaced by `***`.

## Rulings after the builder check (author's calls, not discussed with the user)
- **Actions go through `nmcli`, state through the API.** Every connect, disconnect, forget and profile change runs `nmcli` (`connection up uuid <uuid>`, `device wifi connect <ssid> [password <psk>] ifname <dev>`, `connection add/modify/delete`). Its exit code and stderr are the single error source; `connectionFailed` from the API is used only as a hint for connections started elsewhere. A wrong password is recognised from `nmcli`'s message ("Secrets were required, but not provided" / reason NoSecrets).
- **Saved networks reconnect with the stored secret.** Clicking a known network runs `connection up` on its profile; the password field appears only after an auth failure. A new password for an SSID that already has a profile modifies that profile (`wifi-sec.psk`), never creates a duplicate.
- **Revert survives the shell.** Applying a manual IPv4/DNS change on the active connection first starts a detached `systemd-run --user --on-active=20s --unit=rice-net-revert-<uuid>` job that runs `nmcli connection modify` with the previous values + `connection up`. Keep stops that unit; Revert runs it at once. Closing the settings window or reloading the shell does not cancel the countdown; the timer reverts on its own. The revert command holds no secrets (IPv4/DNS only).
- **Secrets:** one central runner in `Network.qml` executes every `nmcli` argv and logs it with the value after any secret key (`password`, `wifi-sec.psk`, `802-1x.password`, `vpn.secrets`, `+vpn.secrets`) replaced by `***`. The service never calls `nmcli -s`. IPC `connect <ssid> <password>` is a test hook; accepted that the password lands in shell history.
- **Enterprise detection from the API:** `WifiSecurityType` has `WpaEap`, `Wpa2Eap`, `Wpa3SuiteB192` -> Enterprise form; `Leap`, `DynamicWep`, `StaticWep` are shown as "Unsupported security" (no connect); `Sae`, `Wpa2Psk`, `WpaPsk` -> password field; `Open`, `Owe` -> connect at once.
- **Domain:** with "System certificates + domain", Connect is disabled until the domain field is filled (prefilled from the identity's `@` part when present). No silent fall back to "Don't validate".
- **Hidden networks and Enterprise profiles** are created with `ifname` set to the Wi-Fi device (`wifi.hidden yes` for hidden).
- **One `Network.qml`** for both parts; 3b-1 adds no VPN or proxy stubs. `NetworkPage` is a column of cards so 3b-2 only appends two.

## Left to the builder
Exact layout and spacing, signal glyph thresholds (reuse `Network.icon`'s), the dedupe rule details, parsing of `nmcli -t` escaping (`\:`), how `details` refreshes, sort of saved networks (last used first), the VPN glyph.

## Verification
3b-1:
- `qs ipc call network info` agrees with `nmcli device wifi list` and `nmcli connection show`.
- Disconnect and reconnect "Roth 2.4G" through IPC; wrong password on a test profile shows the error and the field.
- Create an eduroam-like profile through the service (not in range): `nmcli -s connection show eduroam` shows the expected 802-1x keys for each certificate option; delete it after.
- Manual IPv4/DNS on a copy of the home profile or with the countdown: revert restores DHCP and connectivity.
- Auto-connect toggle and Forget on a test profile.
- Page screenshots in dark and light; `qs log` clean and free of secrets.
- Not verifiable here: real eduroam (user tests at the university), Ethernet (no adapter), a captive portal, clicks.

3b-2:
- Import a WireGuard `.conf` (a local test config with a dummy peer), up/down/remove through IPC and `nmcli`.
- OpenVPN: disabled state without the plugin; with it installed by the user, import a test `.ovpn`.
- Proxy manual: `gsettings get`, the `environment.d` file and `systemctl --user show-environment` match; None clears all three.
