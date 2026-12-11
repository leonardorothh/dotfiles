pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import "NetworkLogic.js" as Logic

// Wi-Fi and Ethernet through NetworkManager. Live state (devices, scan,
// signal) comes from Quickshell.Networking; every action and everything the
// API lacks (saved profiles, Enterprise, IPv4/DNS) runs `nmcli` through
// run(), which logs failures with secret values masked. The control center
// tile uses `icon`, `tileTitle`, `status`, `wifiEnabled`, `wifiAvailable`,
// `toggleWifi`; the settings page (modules/settings/NetworkPage.qml) uses the
// rest. Pure wired rules live in NetworkLogic.js.
//
// qs ipc call network info | scan on|off | connect <ssid> <password> |
//                     disconnect | forget <name|uuid> |
//                     vpn list|up|down|remove <name> | vpn import <path> |
//                     speedtest start|status|cancel
Singleton {
    id: root

    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool wifiAvailable: Networking.wifiHardwareEnabled

    readonly property var wifiDevice: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wiredDevices: Logic.connectedFirst(Networking.devices.values.filter(d => d.type === DeviceType.Wired))
    readonly property var wiredDevice: wiredDevices[0] ?? null
    readonly property string wifiIfname: wifiDevice?.name ?? ""

    readonly property var activeWifi: wifiDevice?.networks.values.find(n => n.connected) ?? null
    readonly property string ssid: activeWifi?.name ?? ""
    readonly property real signal: activeWifi?.signalStrength ?? 0 // 0..1
    readonly property bool wired: wiredDevice?.connected ?? false

    // True while a cable carries the default route (a cable without a route,
    // such as a direct link to a device, leaves the Wi-Fi tile as it is).
    property string primaryIfname: ""
    readonly property bool wiredRoute: wiredDevices.some(d => d.connected && d.name === primaryIfname)
    readonly property var tileInfo: Logic.tile({
        wifiEnabled: wifiEnabled,
        ssid: ssid,
        wiredRoute: wiredRoute,
        vpn: vpnActive
    }, I18n.tr)
    readonly property string tileTitle: tileInfo.title

    // An active VPN shows the lock variant of the signal glyph (or the VPN
    // glyph when there is no Wi-Fi link) and " · VPN" in the status.
    readonly property string icon: {
        if (wiredRoute)
            return "\u{f0200}"; // ethernet
        if (vpnActive && (!wifiEnabled || !activeWifi))
            return "\u{f0582}"; // vpn
        if (!wifiEnabled)
            return "\u{f05aa}"; // wifi-off
        if (!activeWifi)
            return "\u{f092e}"; // wifi-strength-off
        return signalIcon(signal, vpnActive);
    }

    readonly property string status: tileInfo.status

    // Material Design wifi-strength-1..4; each "_lock" variant sits two
    // code points after its base glyph.
    function signalIcon(s, locked) {
        const base = s > 0.75 ? 0xf0928 : s > 0.5 ? 0xf0925 : s > 0.25 ? 0xf0922 : 0xf091f;
        return String.fromCodePoint(base + (locked ? 2 : 0));
    }

    function toggleWifi() {
        Networking.wifiEnabled = !Networking.wifiEnabled;
    }

    // ---- Restart --------------------------------------------------------

    property bool restarting: false
    property string restartError: ""
    signal restarted

    // scripts/wifi-restart.sh: lifts the software block and cycles the radio.
    function restartWifi() {
        if (restarting)
            return;
        restarting = true;
        restartError = "";
        restart.running = true;
    }

    Process {
        id: restart
        command: ["sh", Quickshell.shellDir + "/scripts/wifi-restart.sh"]
        onExited: code => {
            root.restartError = code === 0 ? "" : (code === 3 ? I18n.tr("Blocked by a hardware switch or key: unblock it on the computer") : I18n.tr("Wi-Fi did not come back on"));
            root.restarting = false;
            root.restarted();
        }
    }

    // ---- Scan results ---------------------------------------------------

    // Scanned networks, one per SSID (strongest), connected first, then by
    // signal. Hidden networks (empty name) are left out.
    readonly property var networks: {
        const list = wifiDevice?.networks.values ?? [];
        const best = {};
        for (const n of list) {
            if (!n.name)
                continue;
            const b = best[n.name];
            if (!b || n.connected || (!b.connected && n.signalStrength > b.signalStrength))
                best[n.name] = n;
        }
        return Object.values(best).sort((a, b) => {
            if (a.connected !== b.connected)
                return a.connected ? -1 : 1;
            return b.signalStrength - a.signalStrength;
        });
    }

    // Scanning while the settings page asks for it; bound so it also
    // applies when the Wi-Fi device appears or Wi-Fi turns on later.
    // Each caller (a page instance, IPC) holds its own request, so a page
    // destroyed after its replacement was created does not stop the scan.
    property var _scanOwners: []
    readonly property bool wantScan: _scanOwners.length > 0
    function scan(on, owner) {
        const id = owner ?? "ipc";
        const rest = _scanOwners.filter(o => o !== id);
        _scanOwners = on ? rest.concat([id]) : rest;
        _applyScan();
    }
    function _applyScan() {
        if (wifiDevice)
            wifiDevice.scannerEnabled = wantScan && wifiEnabled;
    }
    onWifiDeviceChanged: _applyScan()
    onWifiEnabledChanged: _applyScan()

    // "open" | "psk" | "enterprise" | "unsupported"
    function securityKind(n) {
        switch (n?.security) {
        case WifiSecurityType.Open:
        case WifiSecurityType.Owe:
            return "open";
        case WifiSecurityType.Sae:
        case WifiSecurityType.Wpa2Psk:
        case WifiSecurityType.WpaPsk:
            return "psk";
        case WifiSecurityType.WpaEap:
        case WifiSecurityType.Wpa2Eap:
        case WifiSecurityType.Wpa3SuiteB192:
            return "enterprise";
        default:
            return "unsupported";
        }
    }

    function securityLabel(n) {
        switch (n?.security) {
        case WifiSecurityType.Open:
            return I18n.tr("Open");
        case WifiSecurityType.Owe:
            return I18n.tr("Enhanced Open");
        case WifiSecurityType.Sae:
            return "WPA3";
        case WifiSecurityType.Wpa2Psk:
            return "WPA2";
        case WifiSecurityType.WpaPsk:
            return "WPA";
        case WifiSecurityType.WpaEap:
        case WifiSecurityType.Wpa2Eap:
        case WifiSecurityType.Wpa3SuiteB192:
            return I18n.tr("Enterprise");
        case WifiSecurityType.StaticWep:
        case WifiSecurityType.DynamicWep:
            return "WEP";
        case WifiSecurityType.Leap:
            return "LEAP";
        default:
            return I18n.tr("Unknown");
        }
    }

    // ---- Ethernet and connectivity --------------------------------------

    property var _wiredProfiles: ({})  // ifname -> {name, uuid}
    property var _addresses: ({})      // ifname -> IPv4

    // One row per wired device, connected first.
    readonly property var wiredRows: wiredDevices.map(d => ({
                ifname: d.name,
                hasLink: d.hasLink ?? false,
                connected: d.connected,
                speed: d.linkSpeed ?? 0,
                name: _wiredProfiles[d.name]?.name ?? "",
                uuid: _wiredProfiles[d.name]?.uuid ?? "",
                address: d.connected ? (_addresses[d.name] ?? "") : ""
            }))

    readonly property bool wiredUp: Logic.wiredUp(wiredRows)

    readonly property var ethernet: ({
            present: wiredDevice !== null,
            hasLink: wiredDevice?.hasLink ?? false,
            connected: wiredDevice?.connected ?? false,
            speed: wiredDevice?.linkSpeed ?? 0,
            profile: wiredRows[0]?.name ?? "",
            ifname: wiredDevice?.name ?? ""
        })

    function refreshWired() {
        run(["ip", "-j", "route", "show", "default"], (ok, text) => {
            if (ok)
                root.primaryIfname = Logic.primaryIfname(Logic.parseJson(text), [root.wifiIfname].concat(root.wiredDevices.map(d => d.name)));
        });
        run(["ip", "-j", "-4", "address"], (ok, text) => {
            if (ok)
                root._addresses = Logic.firstAddresses(Logic.parseJson(text));
        });
        run(["nmcli", "-t", "-f", "NAME,UUID,TYPE,DEVICE", "connection", "show", "--active"], (ok, text) => {
            if (ok)
                root._wiredProfiles = Logic.wiredProfiles(text);
        });
    }
    // Devices appear after startup and on hotplug.
    onWiredDevicesChanged: savedRefresh.restart()

    readonly property bool portal: Networking.connectivity === NetworkConnectivity.Portal

    // Open Wi-Fi without internet: let the network's own DNS answer until the
    // sign-in is done (scripts/portal-dns.sh).
    readonly property bool signInPending: activeWifi !== null && securityKind(activeWifi) === "open" && (portal || Networking.connectivity === NetworkConnectivity.Limited)
    onSignInPendingChanged: if (signInPending && wifiIfname)
        Quickshell.execDetached(["sh", Quickshell.shellDir + "/scripts/portal-dns.sh", wifiIfname])

    function openPortal() {
        Quickshell.execDetached(["sh", Quickshell.shellDir + "/scripts/captive-portal.sh"]);
    }

    // ---- nmcli runner ---------------------------------------------------

    // Keys whose following argv value is a secret.
    function _isSecretKey(a) {
        const k = String(a).toLowerCase();
        return k === "password" || k.includes("psk") || k.includes("password") || k.includes("secret");
    }

    function maskArgs(args) {
        const out = [];
        for (let i = 0; i < args.length; i++)
            out.push(i > 0 && _isSecretKey(args[i - 1]) ? "***" : args[i]);
        return out;
    }

    // Runs argv, calls onDone(ok, stdout, stderr) once the process exited
    // and both streams are read. `input` is written to its stdin.
    function run(args, onDone, input) {
        const p = procComponent.createObject(root, {
            cb: onDone ?? null,
            input: input ?? ""
        });
        p.command = args;
        p.running = true;
    }

    // nmcli translates states and errors, which are parsed here. C.UTF-8
    // rather than C keeps non-ASCII network names intact.
    readonly property var cLocale: ({ LC_ALL: "C.UTF-8" })

    // nmcli with a bound on how long activation may wait.
    function nm(args, onDone) {
        run(["nmcli", "--wait", "45"].concat(args), onDone);
    }

    Component {
        id: procComponent
        Process {
            id: proc
            environment: root.cLocale
            property var cb: null
            property string input: ""
            stdinEnabled: input !== ""
            onStarted: if (input !== "") {
                write(input);
                stdinEnabled = false; // closes the pipe
            }
            property int code: -1
            property int pending: 3
            function step() {
                if (--pending > 0)
                    return;
                const ok = code === 0;
                if (!ok) {
                    // nmcli may echo a secret back in its error (e.g. a bad
                    // vpn.secrets value): hide stderr for those commands.
                    const masked = root.maskArgs(command);
                    const secret = masked.some((a, i) => a !== command[i]);
                    console.warn("Network:", JSON.stringify(masked), "exited", code, "-", secret ? "(error text hidden: command carries a secret)" : err.text.trim());
                }
                const f = cb;
                const o = out.text, e = err.text;
                proc.destroy();
                if (f)
                    f(ok, o, e);
            }
            stdout: StdioCollector {
                id: out
                onStreamFinished: proc.step()
            }
            stderr: StdioCollector {
                id: err
                onStreamFinished: proc.step()
            }
            onExited: c => {
                code = c;
                step();
            }
        }
    }

    // Stores a password in a profile through the nmcli editor's stdin: an
    // argument would be readable in /proc by any local process. The editor
    // trims the value, so one with outer spaces goes the argv way. It exits
    // 0 even when it refuses, hence the look for "Error:" (the output also
    // echoes the secret, so only that line is passed on).
    function _setSecret(uuid, property, value, onDone) {
        if (value !== value.trim() || /[\r\n]/.test(value)) {
            nm(["connection", "modify", "uuid", uuid, property, value], onDone);
            return;
        }
        run(["nmcli", "connection", "edit", "uuid", uuid], (ok, out, err) => {
            const refused = (out + "\n" + err).match(/^.*Error:.*$/m);
            onDone(ok && !refused, "", refused ? refused[0].slice(refused[0].indexOf("Error:")) : err);
        }, "set " + property + " " + value + "\nsave\nquit\n");
    }

    // A new profile that autoconnects only once it has worked, and is removed
    // when it does not: no half-made "saved network" is left behind. `retry`
    // may take over a failure (it gets the error text and returns true).
    function _addAndUp(ssidName, fields, secretProperty, secret, enterprise, retry) {
        const args = ["connection", "add", "type", "wifi", "ifname", wifiIfname, "con-name", ssidName, "ssid", ssidName, "connection.autoconnect", "no"];
        nm(args.concat(fields), (ok, out, e) => {
            const m = out.match(/\(([0-9a-f-]{36})\)/);
            if (!ok || !m) {
                _finish(ssidName, false, e, enterprise);
                return;
            }
            const uuid = m[1];
            const fail = text => nm(["connection", "delete", "uuid", uuid], () => {
                if (!(retry && retry(text)))
                    _finish(ssidName, false, text, enterprise);
            });
            const up = () => nm(["connection", "up", "uuid", uuid], (ok2, o2, e2) => {
                if (!ok2) {
                    fail(e2);
                    return;
                }
                nm(["connection", "modify", "uuid", uuid, "connection.autoconnect", "yes"], () => _finish(ssidName, true, "", enterprise));
            });
            if (secretProperty === "")
                up();
            else
                _setSecret(uuid, secretProperty, secret, (ok3, o3, e3) => ok3 ? up() : fail(e3));
        });
    }

    // cb("sae") for a network that only announces WPA3, else cb("wpa-psk").
    function _pskKeyMgmt(ssidName, cb) {
        run(["nmcli", "-t", "-f", "SSID,SECURITY", "device", "wifi", "list", "ifname", wifiIfname, "--rescan", "no"], (ok, text) => cb(Logic.pskKeyMgmt(ok ? text.split("\n").filter(l => l).map(l => splitTerse(l)) : [], ssidName)));
    }

    // Splits an `nmcli -t` row on unescaped ':' and unescapes "\:" / "\\".
    function splitTerse(line) {
        const fields = [];
        let cur = "";
        for (let i = 0; i < line.length; i++) {
            const c = line[i];
            if (c === "\\" && i + 1 < line.length) {
                cur += line[++i];
            } else if (c === ":") {
                fields.push(cur);
                cur = "";
            } else {
                cur += c;
            }
        }
        fields.push(cur);
        return fields;
    }

    // `nmcli -t -f a,b connection|device show` -> [{a: v, b: v}, ...]; one
    // object per blank-line separated block. Indexed keys (IP4.ADDRESS[1])
    // are collected into arrays under the bare key.
    function parseShow(text) {
        const blocks = [];
        let cur = {};
        for (const line of text.split("\n")) {
            if (line === "") {
                if (Object.keys(cur).length)
                    blocks.push(cur);
                cur = {};
                continue;
            }
            const i = line.indexOf(":");
            if (i < 0)
                continue;
            let key = line.slice(0, i);
            const value = line.slice(i + 1);
            const m = key.match(/^(.*)\[\d+\]$/);
            if (m) {
                key = m[1];
                (cur[key] = cur[key] ?? []).push(value);
            } else {
                cur[key] = value;
            }
        }
        if (Object.keys(cur).length)
            blocks.push(cur);
        return blocks;
    }

    // ---- Saved profiles -------------------------------------------------

    // [{uuid, name, ssid, autoconnect, lastUsed, active, enterprise, hidden, keyMgmt}]
    property var saved: []

    function savedFor(ssidName) {
        // Most recently used first (saved is sorted that way).
        return saved.find(s => s.ssid === ssidName) ?? null;
    }

    function refreshSaved() {
        run(["nmcli", "-t", "-f", "NAME,UUID,TYPE,AUTOCONNECT,TIMESTAMP,ACTIVE", "connection", "show"], (ok, text) => {
            if (!ok)
                return;
            const rows = [];
            for (const line of text.split("\n")) {
                if (!line)
                    continue;
                const f = splitTerse(line);
                if (f[2] !== "802-11-wireless")
                    continue;
                rows.push({
                    name: f[0],
                    uuid: f[1],
                    autoconnect: f[3] === "yes",
                    lastUsed: parseInt(f[4]) || 0,
                    active: f[5] === "yes"
                });
            }
            if (rows.length === 0) {
                root.saved = [];
                return;
            }
            run(["nmcli", "-t", "-f", "connection.uuid,802-11-wireless.ssid,802-11-wireless.hidden,802-11-wireless-security.key-mgmt", "connection", "show"].concat(rows.map(r => r.uuid)), (ok2, text2) => {
                const extra = {};
                if (ok2)
                    for (const b of parseShow(text2))
                        extra[b["connection.uuid"]] = b;
                for (const r of rows) {
                    const b = extra[r.uuid] ?? {};
                    r.ssid = b["802-11-wireless.ssid"] ?? r.name;
                    r.hidden = b["802-11-wireless.hidden"] === "yes";
                    r.keyMgmt = b["802-11-wireless-security.key-mgmt"] ?? "";
                    r.enterprise = r.keyMgmt.includes("eap");
                }
                rows.sort((a, b) => b.lastUsed - a.lastUsed);
                root.saved = rows;
            });
        });
    }

    Component.onCompleted: {
        refreshSaved();
        refreshWired();
        refreshVpns();
        refreshRevert();
    }

    // Debounced refresh when NetworkManager's view changes.
    Timer {
        id: savedRefresh
        interval: 400
        onTriggered: {
            root.refreshSaved();
            root.refreshWired();
            root.refreshVpns();
        }
    }
    Connections {
        target: root.wifiDevice
        function onStateChanged() {
            savedRefresh.restart();
        }
    }
    onActiveWifiChanged: savedRefresh.restart()

    // Profiles added, changed or removed outside the shell.
    Process {
        id: nmMonitor
        environment: root.cLocale
        running: true
        // setpriv: ends with the shell, even when it is killed.
        command: ["setpriv", "--pdeathsig", "TERM", "--", "nmcli", "monitor"]
        stdout: SplitParser {
            onRead: line => {
                // Any change (also VPN and WireGuard device states).
                if (line.trim())
                    savedRefresh.restart();
            }
        }
        onExited: monitorRestart.start()
    }
    Timer {
        id: monitorRestart
        interval: 5000
        onTriggered: nmMonitor.running = true
    }

    // ---- Details --------------------------------------------------------

    // cb({ipv4, ipv6, gateway, dns, mac, frequency, security, ipv4Method,
    //     manualAddress, manualPrefix, manualGateway, manualDns, ignoreAutoDns})
    function details(uuid, cb) {
        run(["nmcli", "-t", "-f", "connection.interface-name,ipv4.method,ipv4.addresses,ipv4.gateway,ipv4.dns,ipv4.ignore-auto-dns,GENERAL.DEVICES,802-11-wireless.mac-address", "connection", "show", uuid], (ok, text) => {
            const c = ok ? (parseShow(text)[0] ?? {}) : {};
            const addr = (c["ipv4.addresses"] ?? "").split(",")[0].trim();
            const slash = addr.indexOf("/");
            const d = {
                ipv4: [],
                ipv6: [],
                gateway: "",
                dns: [],
                mac: "",
                frequency: "",
                security: "",
                ipv4Method: c["ipv4.method"] === "manual" ? "manual" : "auto",
                manualAddress: slash > 0 ? addr.slice(0, slash) : addr,
                manualPrefix: slash > 0 ? parseInt(addr.slice(slash + 1)) : 24,
                manualGateway: c["ipv4.gateway"] ?? "",
                manualDns: (c["ipv4.dns"] ?? "").split(",").map(s => s.trim()).filter(s => s),
                ignoreAutoDns: c["ipv4.ignore-auto-dns"] === "yes"
            };
            const dev = c["GENERAL.DEVICES"] ?? "";
            if (!dev) {
                cb(d);
                return;
            }
            run(["nmcli", "-t", "-f", "GENERAL.HWADDR,IP4.ADDRESS,IP4.GATEWAY,IP4.DNS,IP6.ADDRESS", "device", "show", dev], (ok2, text2) => {
                const s = ok2 ? (parseShow(text2)[0] ?? {}) : {};
                d.mac = s["GENERAL.HWADDR"] ?? "";
                d.ipv4 = s["IP4.ADDRESS"] ?? [];
                d.ipv6 = s["IP6.ADDRESS"] ?? [];
                d.gateway = s["IP4.GATEWAY"] ?? "";
                d.dns = s["IP4.DNS"] ?? [];
                if (dev !== root.wifiIfname) {
                    cb(d);
                    return;
                }
                run(["nmcli", "-t", "-f", "IN-USE,FREQ,SECURITY", "device", "wifi", "list", "ifname", dev, "--rescan", "no"], (ok3, text3) => {
                    for (const line of ok3 ? text3.split("\n") : []) {
                        const f = splitTerse(line);
                        if (f[0] === "*") {
                            d.frequency = f[1];
                            d.security = f[2];
                            break;
                        }
                    }
                    cb(d);
                });
            });
        });
    }

    // ---- Wi-Fi actions --------------------------------------------------

    property string busy: ""            // SSID being connected
    property var lastError: ({ text: "", ssid: "" })
    property string needsPassword: ""   // SSID whose password field is open
    property string needsEnterprise: "" // SSID whose Enterprise form is open

    // The Network page left the screen: a failure already read is not shown again.
    function clearError() {
        lastError = { text: "", ssid: "" };
        needsPassword = "";
        needsEnterprise = "";
    }

    function _start(ssidName) {
        lastError = { text: "", ssid: "" };
        needsPassword = "";
        needsEnterprise = "";
        busy = ssidName;
        busyTimeout.restart();
    }

    Timer {
        id: busyTimeout
        interval: 50000
        onTriggered: if (root.busy) {
            root.lastError = { text: I18n.tr("Connection timed out"), ssid: root.busy };
            root.busy = "";
        }
    }

    // Maps an nmcli failure to a message; a secrets failure reopens the
    // password field (or the Enterprise form).
    function _finish(ssidName, ok, stderrText, enterprise) {
        busyTimeout.stop();
        busy = "";
        refreshSaved();
        if (ok)
            return;
        const e = stderrText ?? "";
        let text;
        if (/Secrets were required|802-1X supplicant|no secrets|NoSecrets/i.test(e)) {
            text = I18n.tr("Wrong password");
            if (enterprise)
                needsEnterprise = ssidName;
            else
                needsPassword = ssidName;
        } else if (Logic.notFound(e)) {
            text = I18n.tr("Network not found");
        } else {
            const m = e.match(/Error:\s*(.*)/);
            text = m ? m[1].trim() : (e.trim().split("\n")[0] || I18n.tr("Connection failed"));
        }
        lastError = { text: text, ssid: ssidName };
    }

    function _network(ssidName) {
        return networks.find(n => n.name === ssidName) ?? null;
    }

    // Known: bring its profile up. Open: connect. Otherwise open the
    // password field or the Enterprise form.
    // `listed`: the row's own copy ({security}); with the scanner off the
    // device no longer lists networks that were never saved.
    function connectNetwork(ssidName, listed) {
        const known = savedFor(ssidName);
        if (known) {
            _start(ssidName);
            nm(["connection", "up", "uuid", known.uuid], (ok, o, e) => _finish(ssidName, ok, e, known.enterprise));
            return;
        }
        const kind = securityKind(_network(ssidName) ?? listed);
        lastError = { text: "", ssid: "" };
        if (kind === "open") {
            _start(ssidName);
            nm(["device", "wifi", "connect", ssidName, "ifname", wifiIfname], (ok, o, e) => _finish(ssidName, ok, e, false));
        } else if (kind === "psk") {
            needsEnterprise = "";
            needsPassword = ssidName;
        } else if (kind === "enterprise") {
            needsPassword = "";
            needsEnterprise = ssidName;
        } else {
            lastError = { text: I18n.tr("Unsupported security"), ssid: ssidName };
        }
    }

    // A saved row connects its own profile (a name may have several).
    function connectSaved(uuid, ssidName, enterprise) {
        _start(ssidName);
        nm(["connection", "up", "uuid", uuid], (ok, o, e) => _finish(ssidName, ok, e, enterprise));
    }

    function validPsk(psk) {
        return Logic.validPsk(psk);
    }

    function connectWithPassword(ssidName, psk) {
        if (!Logic.validPsk(psk)) {
            lastError = { text: I18n.tr("The password needs 8 to 63 characters"), ssid: ssidName };
            return;
        }
        const known = savedFor(ssidName);
        _start(ssidName);
        if (known) {
            _setSecret(known.uuid, "wifi-sec.psk", psk, (ok, o, e) => {
                if (!ok) {
                    _finish(ssidName, false, e, false);
                    return;
                }
                nm(["connection", "up", "uuid", known.uuid], (ok2, o2, e2) => _finish(ssidName, ok2, e2, false));
            });
        } else {
            _pskKeyMgmt(ssidName, keyMgmt => _addAndUp(ssidName, ["wifi-sec.key-mgmt", keyMgmt], "wifi-sec.psk", psk, false));
        }
    }

    // security: "open" | "psk" | "enterprise" (opts as connectEnterprise).
    function connectHidden(ssidName, security, psk, opts) {
        if (!ssidName)
            return false;
        if (security === "enterprise")
            return connectEnterprise(ssidName, Object.assign({}, opts, {
                hidden: true
            }));
        if (security === "psk" && !Logic.validPsk(psk)) {
            lastError = { text: I18n.tr("The password needs 8 to 63 characters"), ssid: ssidName };
            return false;
        }
        _start(ssidName);
        const secured = security === "psk";
        // A profile left by an earlier attempt is updated, never duplicated.
        const known = saved.find(s => s.ssid === ssidName && !s.enterprise);
        // A WPA3 profile keeps its key management.
        const sec = secured ? ["wifi-sec.key-mgmt", known?.keyMgmt === "sae" ? "sae" : "wpa-psk"] : [];
        if (known) {
            const up = () => nm(["connection", "up", "uuid", known.uuid], (ok, o, e) => _finish(ssidName, ok, e, false));
            nm(["connection", "modify", "uuid", known.uuid, "wifi.hidden", "yes"].concat(sec), (ok, o, e) => {
                if (!ok)
                    _finish(ssidName, false, e, false);
                else if (secured)
                    _setSecret(known.uuid, "wifi-sec.psk", psk, (ok2, o2, e2) => ok2 ? up() : _finish(ssidName, false, e2, false));
                else
                    up();
            });
            return true;
        }
        // A hidden network is not in the scan, so its security is unknown: one
        // that only takes WPA3 is "not found" with WPA2, and gets a second try.
        const add = (keys, retry) => _addAndUp(ssidName, ["wifi.hidden", "yes"].concat(keys), secured ? "wifi-sec.psk" : "", psk, false, retry);
        add(sec, !secured ? null : text => {
            if (!Logic.notFound(text))
                return false;
            _start(ssidName);
            add(["wifi-sec.key-mgmt", "sae"], null);
            return true;
        });
        return true;
    }

    // opts: {eap: "peap"|"ttls", phase2: "mschapv2"|"pap"|"gtc", identity,
    // anonymousIdentity, password, ca: "system"|"none"|"file", domain,
    // caFile, oldTls, hidden}. Returns false (and sets lastError) when invalid.
    function enterpriseError(o) {
        if (!o.identity?.trim())
            return I18n.tr("Enter your username");
        if (!o.password)
            return I18n.tr("Enter your password");
        if (o.ca === "system" && !o.domain?.trim())
            return I18n.tr("Enter the server domain");
        if (o.ca === "file" && !o.caFile?.trim())
            return I18n.tr("Choose a certificate file");
        if (o.phase2 === "gtc" && o.eap !== "peap")
            return I18n.tr("GTC needs PEAP");
        if (o.phase2 === "pap" && o.eap !== "ttls")
            return I18n.tr("PAP needs TTLS");
        return "";
    }

    function connectEnterprise(ssidName, o) {
        const problem = enterpriseError(o);
        if (problem) {
            lastError = { text: problem, ssid: ssidName };
            return false;
        }
        const fields = ["wifi-sec.key-mgmt", "wpa-eap", "802-1x.eap", o.eap, "802-1x.phase2-auth", o.phase2, "802-1x.identity", o.identity.trim(), "802-1x.anonymous-identity", (o.anonymousIdentity ?? "").trim(), "802-1x.password-flags", "0"];
        // Empty resets the flags, so turning the option off restores the default.
        fields.push("802-1x.phase1-auth-flags", o.oldTls ? "tls-1-0-enable,tls-1-1-enable" : "");
        if (o.ca === "system")
            fields.push("802-1x.ca-cert", "/etc/ssl/certs/ca-certificates.crt", "802-1x.domain-suffix-match", o.domain.trim());
        else if (o.ca === "file")
            fields.push("802-1x.ca-cert", o.caFile.trim(), "802-1x.domain-suffix-match", "");
        else
            fields.push("802-1x.ca-cert", "", "802-1x.domain-suffix-match", "");
        if (o.hidden)
            fields.push("wifi.hidden", "yes");

        _start(ssidName);
        const known = saved.find(s => s.ssid === ssidName && s.enterprise);
        if (!known) {
            _addAndUp(ssidName, fields, "802-1x.password", o.password, true);
            return true;
        }
        const failed = e => _finish(ssidName, false, e, true);
        nm(["connection", "modify", "uuid", known.uuid].concat(fields), (ok, out, e) => {
            if (!ok) {
                failed(e);
                return;
            }
            _setSecret(known.uuid, "802-1x.password", o.password, (ok2, o2, e2) => {
                if (!ok2) {
                    failed(e2);
                    return;
                }
                nm(["connection", "up", "uuid", known.uuid], (ok3, o3, e3) => _finish(ssidName, ok3, e3, true));
            });
        });
        return true;
    }

    function disconnectWifi() {
        if (wifiIfname)
            nm(["device", "disconnect", wifiIfname], () => refreshSaved());
    }

    function forget(uuid) {
        nm(["connection", "delete", "uuid", uuid], () => refreshSaved());
    }

    function setAutoconnect(uuid, on) {
        nm(["connection", "modify", "uuid", uuid, "connection.autoconnect", on ? "yes" : "no"], () => refreshSaved());
    }

    // ---- IPv4 / DNS -----------------------------------------------------

    function validIpv4(s) {
        const p = String(s).trim().split(".");
        return p.length === 4 && p.every(x => /^\d{1,3}$/.test(x) && parseInt(x) <= 255);
    }

    function validIpv6(s) {
        const t = String(s).trim();
        return /^[0-9a-fA-F:]+$/.test(t) && t.includes(":") && t.split("::").length <= 2;
    }

    function _ipNum(s) {
        return s.split(".").reduce((n, x) => n * 256 + parseInt(x), 0);
    }

    function inSubnet(ip, address, prefix) {
        if (!validIpv4(ip) || !validIpv4(address))
            return false;
        const size = Math.pow(2, 32 - prefix);
        return Math.floor(_ipNum(ip) / size) === Math.floor(_ipNum(address) / size);
    }

    // "" when cfg is valid, else the problem.
    function ipv4Error(cfg) {
        if (cfg.method === "manual") {
            if (!validIpv4(cfg.address))
                return I18n.tr("Invalid IP address");
            if (!(cfg.prefix >= 0 && cfg.prefix <= 32))
                return I18n.tr("Prefix must be 0 to 32");
            if (cfg.gateway && !validIpv4(cfg.gateway))
                return I18n.tr("Invalid gateway");
            if (cfg.gateway && !inSubnet(cfg.gateway, cfg.address, cfg.prefix))
                return I18n.tr("The gateway is outside the network");
        }
        for (const d of cfg.dns ?? []) {
            if (validIpv6(d))
                return I18n.tr("IPv6 DNS servers are not supported here: %1").arg(d);
            if (!validIpv4(d))
                return I18n.tr("Invalid DNS server: %1").arg(d);
        }
        return "";
    }

    function _ipv4Fields(cfg) {
        const manual = cfg.method === "manual";
        return ["ipv4.method", manual ? "manual" : "auto", "ipv4.addresses", manual ? cfg.address.trim() + "/" + cfg.prefix : "", "ipv4.gateway", manual ? (cfg.gateway ?? "").trim() : "", "ipv4.dns", (cfg.dns ?? []).join(","), "ipv4.ignore-auto-dns", cfg.ignoreAutoDns ? "yes" : "no"];
    }

    // {uuid, deadline (ms epoch)} while a revert timer is armed, else null.
    property var pendingRevert: null
    property string ipv4Message: ""

    function _revertUnit(uuid) {
        return "rice-net-revert-" + uuid;
    }

    // Applies cfg. On the active connection a systemd user timer reverts
    // to the previous values after 20 s unless keepIpv4() stops it; the
    // timer runs even if the shell dies.
    function setIpv4(uuid, cfg, active) {
        const problem = ipv4Error(cfg);
        ipv4Message = problem;
        if (problem)
            return false;
        const unit = _revertUnit(uuid);
        const disarm = () => {
            run(["systemctl", "--user", "stop", unit + ".timer"], () => refreshRevert());
            pendingRevert = null;
        };
        const apply = armed => nm(["connection", "modify", "uuid", uuid].concat(_ipv4Fields(cfg)), (ok, o, e) => {
                if (!ok) {
                    ipv4Message = (e.match(/Error:\s*(.*)/)?.[1] ?? I18n.tr("Could not apply")).trim();
                    if (armed)
                        disarm();
                    return;
                }
                if (active)
                    nm(["connection", "up", "uuid", uuid], () => {});
            });
        if (!active) {
            apply(false);
            return true;
        }
        // Snapshot the stored values verbatim; without them there is nothing
        // safe to revert to, so nothing is changed.
        const keys = ["ipv4.method", "ipv4.addresses", "ipv4.gateway", "ipv4.dns", "ipv4.ignore-auto-dns"];
        run(["nmcli", "-t", "-f", keys.join(","), "connection", "show", "uuid", uuid], (ok, text) => {
            const c = ok ? (parseShow(text)[0] ?? {}) : {};
            if (!ok || !c["ipv4.method"]) {
                ipv4Message = I18n.tr("Could not read the current settings; nothing changed");
                return;
            }
            const old = [];
            for (const k of keys)
                old.push(k, (c[k] ?? "").replace(/,\s+/g, ","));
            // systemd expands "$" in the command line: the revert runs a
            // script file, values are plain arguments.
            const script = 'systemctl --user stop "$1.timer" 2>/dev/null; systemctl --user reset-failed "$1.timer" "$1.service" 2>/dev/null; true';
            const arm = ["systemd-run", "--user", "--quiet", "--unit=" + unit, "--on-active=20s", "--timer-property=AccuracySec=1s", Quickshell.shellDir + "/scripts/net-revert.sh", uuid].concat(old);
            run(["sh", "-c", script, "sh", unit], () => run(arm, armed => {
                if (!armed) {
                    ipv4Message = I18n.tr("Could not arm the automatic revert; nothing changed");
                    return;
                }
                pendingRevert = {
                    uuid: uuid,
                    deadline: Date.now() + 20000
                };
                apply(true);
            }));
        });
        return true;
    }

    function keepIpv4() {
        if (!pendingRevert)
            return;
        run(["systemctl", "--user", "stop", _revertUnit(pendingRevert.uuid) + ".timer"], () => refreshRevert());
        pendingRevert = null;
    }

    function revertIpv4() {
        if (!pendingRevert)
            return;
        const unit = _revertUnit(pendingRevert.uuid);
        run(["systemctl", "--user", "start", unit + ".service"], () => run(["systemctl", "--user", "stop", unit + ".timer"], () => refreshRevert()));
        pendingRevert = null;
    }

    // Rebuilds pendingRevert from the armed timers (after a shell restart).
    function refreshRevert() {
        run(["systemctl", "--user", "list-timers", "rice-net-revert-*", "--output=json", "--no-pager"], (ok, text) => {
            let list = [];
            try {
                list = ok ? JSON.parse(text) : [];
            } catch (e) {}
            const t = list.find(x => x.unit?.startsWith("rice-net-revert-") && x.next);
            pendingRevert = t ? {
                uuid: t.unit.replace(/^rice-net-revert-/, "").replace(/\.timer$/, ""),
                deadline: Math.floor(t.next / 1000)
            } : null;
        });
    }

    // The prompt goes away when the countdown ends; the systemd timer does the
    // revert, and `nmcli monitor` reports the restarted connection.
    Timer {
        running: root.pendingRevert !== null
        interval: 250
        repeat: true
        onTriggered: if (root.pendingRevert && Logic.revertExpired(root.pendingRevert.deadline, Date.now()))
            root.pendingRevert = null
    }

    // ---- VPN ------------------------------------------------------------

    // [{uuid, name, type: "wireguard"|"openvpn"|"vpn", active, state}]
    property var vpns: []
    readonly property bool vpnActive: vpns.some(v => v.state === "activated")
    property string vpnBusy: ""         // uuid of the VPN an action runs on
    property var vpnError: ({ uuid: "", text: "" })
    property bool openvpnAvailable: false

    readonly property string openvpnHint: I18n.tr("Install networkmanager-openvpn: sudo pacman -S networkmanager-openvpn")

    FileView {
        path: "/usr/lib/NetworkManager/VPN/nm-openvpn-service.name"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.openvpnAvailable = true
        onLoadFailed: root.openvpnAvailable = false
    }

    function refreshVpns() {
        run(["nmcli", "-t", "-f", "NAME,UUID,TYPE,ACTIVE,STATE", "connection", "show"], (ok, text) => {
            if (!ok)
                return;
            const rows = [];
            for (const line of text.split("\n")) {
                if (!line)
                    continue;
                const f = splitTerse(line);
                if (f[2] !== "wireguard" && f[2] !== "vpn")
                    continue;
                rows.push({
                    name: f[0],
                    uuid: f[1],
                    type: f[2],
                    active: f[3] === "yes",
                    state: f[4] ?? ""
                });
            }
            const plugins = rows.filter(r => r.type === "vpn");
            if (plugins.length === 0) {
                root.vpns = rows;
                return;
            }
            run(["nmcli", "-t", "-f", "connection.uuid,vpn.service-type", "connection", "show"].concat(plugins.map(r => r.uuid)), (ok2, text2) => {
                const types = {};
                if (ok2)
                    for (const b of parseShow(text2))
                        types[b["connection.uuid"]] = b["vpn.service-type"] ?? "";
                for (const r of plugins)
                    if ((types[r.uuid] ?? "").endsWith(".openvpn"))
                        r.type = "openvpn";
                root.vpns = rows;
            });
        });
    }

    function _vpnStart(uuid) {
        vpnError = { uuid: "", text: "" };
        vpnBusy = uuid;
    }

    function _vpnFinish(uuid, ok, stderrText) {
        vpnBusy = "";
        refreshVpns();
        if (ok)
            return;
        const e = stderrText ?? "";
        const m = e.match(/Error:\s*(.*)/);
        vpnError = { uuid: uuid, text: m ? m[1].trim() : (e.trim().split("\n")[0] || I18n.tr("VPN action failed")) };
    }

    function vpnUp(uuid) {
        _vpnStart(uuid);
        nm(["connection", "up", "uuid", uuid], (ok, o, e) => _vpnFinish(uuid, ok, e));
    }

    function vpnDown(uuid) {
        _vpnStart(uuid);
        nm(["connection", "down", "uuid", uuid], (ok, o, e) => _vpnFinish(uuid, ok, e));
    }

    function vpnRemove(uuid) {
        _vpnStart(uuid);
        nm(["connection", "delete", "uuid", uuid], (ok, o, e) => _vpnFinish(uuid, ok, e));
    }

    function vpnFileType(path) {
        const p = String(path).toLowerCase();
        return p.endsWith(".conf") ? "wireguard" : p.endsWith(".ovpn") ? "openvpn" : "";
    }

    // cb(true) when the .ovpn asks for a username and password.
    function vpnNeedsLogin(path, cb) {
        if (vpnFileType(path) !== "openvpn") {
            cb(false);
            return;
        }
        run(["grep", "-qE", "^[[:space:]]*auth-user-pass", path], ok => cb(ok));
    }

    // Imports a WireGuard .conf or an OpenVPN .ovpn. The new profile never
    // autoconnects; OpenVPN credentials are stored system-owned.
    function vpnImport(path, username, password) {
        const type = vpnFileType(path);
        _vpnStart("import");
        if (!type) {
            _vpnFinish("import", false, I18n.tr("Unsupported file: choose a .conf (WireGuard) or .ovpn (OpenVPN)"));
            return;
        }
        if (type === "openvpn" && !openvpnAvailable) {
            _vpnFinish("import", false, openvpnHint);
            return;
        }
        nm(["connection", "import", "type", type, "file", path], (ok, out, e) => {
            const m = out.match(/\(([0-9a-f-]{36})\)/);
            if (!ok || !m) {
                _vpnFinish("import", false, (e || I18n.tr("Import failed")).replace(/failed to import '[^']*': /, ""));
                return;
            }
            const uuid = m[1];
            const args = ["connection", "modify", "uuid", uuid, "connection.autoconnect", "no"];
            // vpn.secrets is a comma separated key=value list: escape '\'
            // and ',' in the password.
            if (type === "openvpn" && username)
                args.push("vpn.user-name", username, "+vpn.data", "password-flags=0", "+vpn.secrets", "password=" + password.replace(/[\\,]/g, "\\$&"));
            nm(args, (ok2, o2, e2) => {
                // Its error text may contain the password: never show it.
                if (!ok2 && username)
                    e2 = I18n.tr("Could not store the VPN login");
                // NetworkManager activates an imported profile at once (it
                // autoconnected before the modify): a VPN comes up only
                // when the user asks, so take it down again.
                run(["nmcli", "-t", "-f", "UUID", "connection", "show", "--active"], (ok3, active) => {
                    if (ok3 && active.split("\n").includes(uuid))
                        run(["nmcli", "connection", "down", "uuid", uuid], () => _vpnFinish("import", ok2, e2));
                    else
                        _vpnFinish("import", ok2, e2);
                });
            });
        });
    }

    function _vpnByName(nameOrUuid) {
        return vpns.find(v => v.uuid === nameOrUuid || v.name === nameOrUuid) ?? null;
    }

    // ---- IPC ------------------------------------------------------------

    IpcHandler {
        target: "network"
        function info(): string {
            const a = root.activeWifi;
            return JSON.stringify({
                wifiEnabled: root.wifiEnabled,
                scanning: root.wifiDevice?.scannerEnabled ?? false,
                wantScan: root.wantScan,
                current: a ? {
                    ssid: a.name,
                    signal: Math.round(a.signalStrength * 100),
                    security: root.securityLabel(a)
                } : null,
                networks: root.networks.map(n => ({
                            ssid: n.name,
                            signal: Math.round(n.signalStrength * 100),
                            security: root.securityLabel(n),
                            kind: root.securityKind(n),
                            known: n.known
                        })),
                saved: root.saved,
                vpns: root.vpns,
                vpnActive: root.vpnActive,
                vpnError: root.vpnError,
                openvpnAvailable: root.openvpnAvailable,
                ethernet: root.ethernet,
                portal: root.portal,
                busy: root.busy,
                lastError: root.lastError,
                needsPassword: root.needsPassword,
                needsEnterprise: root.needsEnterprise,
                pendingRevert: root.pendingRevert
            }, null, 1);
        }
        function scan(on: string) {
            root.scan(on === "on");
        }
        function connect(ssid: string, password: string) {
            if (password)
                root.connectWithPassword(ssid, password);
            else
                root.connectNetwork(ssid);
        }
        function disconnect() {
            root.disconnectWifi();
        }
        // speedtest start | status | cancel; the result is read with status.
        function speedtest(action: string): string {
            if (action === "start")
                SpeedTest.start();
            else if (action === "cancel")
                SpeedTest.cancel();
            return JSON.stringify(SpeedTest.status(), null, 1);
        }
        // vpn list | up <name> | down <name> | remove <name> | import <path>
        function vpn(action: string, name: string): string {
            if (action === "list")
                return JSON.stringify(root.vpns, null, 1);
            if (action === "import") {
                root.vpnImport(name, "", "");
                return "importing";
            }
            const v = root._vpnByName(name);
            if (!v)
                return "no VPN named " + name;
            if (action === "up")
                root.vpnUp(v.uuid);
            else if (action === "down")
                root.vpnDown(v.uuid);
            else if (action === "remove")
                root.vpnRemove(v.uuid);
            else
                return "unknown action " + action;
            return "ok";
        }
        function forget(nameOrUuid: string) {
            const s = root.saved.find(x => x.uuid === nameOrUuid || x.name === nameOrUuid);
            if (s)
                root.forget(s.uuid);
        }
    }
}
