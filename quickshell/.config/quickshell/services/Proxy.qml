pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// System proxy (Settings > Network > Proxy). The choice is saved in
// `Settings.network.proxy` and applied by scripts/apply-proxy.sh (gsettings,
// environment.d, systemd user environment); Hyprland restores the variables
// at start from the same setting (hypr lua/config/settings.lua).
//
// qs ipc call proxy get | set <mode> <http> <https> <socks>
Singleton {
    id: root

    property bool busy: false
    property string lastError: ""

    // "host:port": host without spaces or quotes, port 1..65535.
    function validHostPort(s) {
        const m = String(s).match(/^([^\s'"\\]+):(\d+)$/);
        if (!m)
            return false;
        const port = parseInt(m[2]);
        return port >= 1 && port <= 65535;
    }

    function validPac(s) {
        return /^(https?|file):\/\/[^\s'"\\]+$/.test(String(s));
    }

    function _list(v) {
        return Array.isArray(v) ? v : String(v ?? "").split(",").map(x => x.trim()).filter(x => x);
    }

    // Returns "" or the first problem with cfg {mode, http, https, socks,
    // ignore (array or comma list), pacUrl}.
    function error(cfg) {
        if (!["none", "manual", "auto"].includes(cfg.mode))
            return I18n.tr("Unknown proxy mode");
        if (cfg.mode === "manual") {
            for (const k of ["http", "https", "socks"])
                if (cfg[k] && !validHostPort(cfg[k]))
                    return I18n.tr("%1 must be host:port").arg(k.toUpperCase());
            if (!cfg.http && !cfg.https && !cfg.socks)
                return I18n.tr("Enter at least one proxy");
            if (_list(cfg.ignore).some(h => /['"\s\\]/.test(h)))
                return I18n.tr("Ignored hosts cannot contain spaces, quotes or backslashes");
        }
        if (cfg.mode === "auto" && !validPac(cfg.pacUrl))
            return I18n.tr("Enter a PAC URL (http, https or file)");
        return "";
    }

    // Validates and applies; the setting is saved only once the script
    // succeeded, so the network settings never claim a proxy state the system is
    // not in. Returns false when invalid or busy.
    property var _pending: null

    function apply(cfg) {
        if (busy)
            return false;
        const e = error(cfg);
        if (e) {
            lastError = e;
            return false;
        }
        const manual = cfg.mode === "manual";
        _pending = {
            mode: cfg.mode,
            http: (cfg.http ?? "").trim(),
            https: (cfg.https ?? "").trim(),
            socks: (cfg.socks ?? "").trim(),
            ignore: _list(cfg.ignore),
            pacUrl: (cfg.pacUrl ?? "").trim()
        };
        const p = _pending;
        lastError = "";
        busy = true;
        // Only manual mode passes hosts: junk left in a field of another
        // mode must not block turning the proxy off.
        proc.command = [Quickshell.shellDir + "/scripts/apply-proxy.sh", p.mode, manual ? p.http : "", manual ? p.https : "", manual ? p.socks : "", manual ? p.ignore.join(",") : "", p.pacUrl];
        proc.running = true;
        return true;
    }

    // Finishes once the process exited and stderr is read (either order).
    Process {
        id: proc
        property int code: -1
        property int steps: 0
        onRunningChanged: if (running)
            steps = 0
        function step() {
            if (++steps < 2)
                return;
            root._done(code, err.text);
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

    function _done(code, errText) {
        busy = false;
        const p = _pending;
        _pending = null;
        if (code !== 0) {
            lastError = errText.trim().replace(/^apply-proxy:\s*/, "") || I18n.tr("Could not apply the proxy");
            console.warn("Proxy: apply failed -", lastError);
            return;
        }
        const s = Settings.network.proxy;
        s.mode = p.mode;
        s.http = p.http;
        s.https = p.https;
        s.socks = p.socks;
        s.ignore = p.ignore;
        s.pacUrl = p.pacUrl;
    }

    IpcHandler {
        target: "proxy"
        function get(): string {
            const p = Settings.network.proxy;
            return JSON.stringify({
                mode: p.mode,
                http: p.http,
                https: p.https,
                socks: p.socks,
                ignore: p.ignore,
                pacUrl: p.pacUrl,
                lastError: root.lastError
            });
        }
        // Test hook: keeps the saved ignore list and PAC URL.
        function set(mode: string, http: string, https: string, socks: string): string {
            const p = Settings.network.proxy;
            const ok = root.apply({
                mode: mode,
                http: http,
                https: https,
                socks: socks,
                ignore: p.ignore,
                pacUrl: p.pacUrl
            });
            return ok ? "ok" : root.lastError;
        }
    }
}
