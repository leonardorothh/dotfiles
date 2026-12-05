pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "FirewallLogic.js" as L

// ufw (Settings > Network > Firewall). State is read from the files in
// /etc/ufw, which needs no root. Each change is one `pkexec` call (the shell's
// polkit agent asks for the password) running a constant script: ports and
// names only travel as arguments. Rules made here carry the comment
// "rice:<id>"; other rules are never touched. Imported exceptions live in
// `Settings.network.firewallExceptions`.
//
// qs ipc call firewall get | enable <bool> | exception <id> <bool>
//   | importFile <path> | remove <id>
Singleton {
    id: root

    // RICE_UFW_DIR / RICE_UFW_DEFAULTS: for the tests.
    readonly property string ufwDir: Quickshell.env("RICE_UFW_DIR") || "/etc/ufw"
    readonly property string defaultsFile: Quickshell.env("RICE_UFW_DEFAULTS") || "/etc/default/ufw"

    // True once the state was read for the first time.
    property bool ready: false
    property bool installed: false
    property bool enabled: false
    property var policy: ({
            input: "",
            output: ""
        })
    property var rules: ({
            mine: {},
            foreign: [],
            other: 0
        })
    property bool busy: false
    property string lastError: ""

    // Imported exceptions as stored; broken hand edits are left out.
    readonly property var imported: {
        const list = JSON.parse(JSON.stringify(Settings.network.firewallExceptions ?? []));
        return Array.isArray(list) ? list.filter(e => /^imp-[a-z0-9-]+$/.test(e?.id) && Array.isArray(e.specs) && e.specs.length > 0) : [];
    }
    readonly property var exceptions: L.builtins().map(e => Object.assign(e, {
                imported: false
            })).concat(imported.map(e => Object.assign({}, e, {
                imported: true
            })))

    function find(id) {
        return exceptions.find(e => e.id === id) ?? null;
    }

    // "on" | "off" | "partial" | "conflict" (see FirewallLogic.state).
    function stateOf(id) {
        const e = find(id);
        return e ? L.state(e, rules) : "off";
    }

    function summary(specs) {
        return L.summary(specs);
    }

    // ---- Reading ----

    property bool _again: false

    function refresh() {
        if (reader.running)
            _again = true;
        else
            reader.running = true;
    }

    Component.onCompleted: refresh()

    Process {
        id: reader
        // Sections split by the record separator character.
        command: ["sh", "-c", 'command -v ufw >/dev/null && echo yes; printf "\\036"; cat "$1/ufw.conf"; printf "\\036"; cat "$2"; printf "\\036"; cat "$1/user.rules" "$1/user6.rules"', "sh", root.ufwDir, root.defaultsFile]
        stdout: StdioCollector {
            onStreamFinished: {
                const part = text.split("\u001e");
                root.installed = part[0].trim() === "yes";
                root.enabled = root.installed && L.parseEnabled(part[1] ?? "");
                root.policy = L.parsePolicy(part[2] ?? "");
                root.rules = L.parseRules(part[3] ?? "");
                if (root._again) {
                    root._again = false;
                    Qt.callLater(() => reader.running = true);
                    return;
                }
                root.ready = true;
                if (root._finishing) {
                    root._finishing = false;
                    root.busy = false;
                }
            }
        }
    }

    // ---- Changes ----

    readonly property string _addScript: 'c=$1; shift; while [ $# -ge 2 ]; do ufw allow proto "$1" to any port "$2" comment "$c" || exit; shift 2; done'
    readonly property string _deleteScript: 'while [ $# -ge 2 ]; do ufw delete allow proto "$1" to any port "$2" || exit; shift 2; done'

    // Called after a successful root command.
    property var _then: null
    // Set while the re-read that ends an action is pending.
    property bool _finishing: false

    function _begin() {
        busy = true;
        lastError = "";
    }

    // Re-reads the state; `busy` ends when it arrived.
    function _finish() {
        _finishing = true;
        refresh();
    }

    function _root(script, args, then) {
        _then = then ?? null;
        action.command = ["pkexec", "sh", "-c", script, "rice-firewall"].concat(args);
        action.running = true;
    }

    function _pairs(specs) {
        const args = [];
        for (const s of specs)
            args.push(s.proto, s.ports);
        return args;
    }

    // Finishes once the process exited and stderr is read (either order).
    Process {
        id: action
        property int code: -1
        property int steps: 0
        onRunningChanged: if (running)
            steps = 0
        function step() {
            if (++steps < 2)
                return;
            const then = root._then;
            root._then = null;
            if (code === 0) {
                if (then)
                    then();
            } else {
                const lines = err.text.trim().split("\n");
                root.lastError = code === 126 || code === 127 ? "Cancelled" : (lines[lines.length - 1] || "ufw failed");
                console.warn("Firewall: command exited with", code, "-", err.text.trim());
            }
            root._finish();
        }
        stderr: StdioCollector {
            id: err
            onStreamFinished: action.step()
        }
        onExited: c => {
            code = c;
            step();
        }
    }

    function setEnabled(on) {
        if (busy || !installed)
            return;
        _begin();
        _root(on ? "ufw --force enable && systemctl enable ufw.service" : "ufw disable", []);
    }

    // On only from "off": ports another rule owns are never taken over. Off
    // deletes what is ours, also when only part of it is there.
    function setException(id, on) {
        const e = find(id);
        if (busy || !installed || !e)
            return;
        if (on) {
            if (L.state(e, rules) !== "off")
                return;
            _begin();
            _root(_addScript, ["rice:" + id].concat(_pairs(L.missing(e, rules))));
        } else {
            const mine = L.owned(id, rules);
            if (mine.length === 0)
                return;
            _begin();
            _root(_deleteScript, _pairs(mine));
        }
    }

    function _store(list) {
        Settings.network.firewallExceptions = list;
    }

    function remove(id) {
        if (busy || !imported.some(e => e.id === id))
            return;
        const drop = () => root._store(root.imported.filter(e => e.id !== id));
        const mine = L.owned(id, rules);
        _begin();
        if (mine.length === 0) {
            drop();
            _finish();
        } else {
            _root(_deleteScript, _pairs(mine), drop);
        }
    }

    // ---- Import ----

    function importFile(path) {
        if (busy || !installed || !path)
            return;
        _begin();
        // A regular file of at most 64 KiB: nothing is read from devices or
        // pipes, and nothing is cut short and then accepted.
        importer.command = ["sh", "-c", '[ -f "$1" ] && [ "$(wc -c <"$1")" -le 65536 ] && cat -- "$1"', "sh", path];
        importer.running = true;
    }

    function _imported(text) {
        const result = L.parseProfiles(text);
        if (result.error) {
            lastError = result.error;
            _finish();
            return;
        }
        // Replaced exceptions that are open are closed first.
        const open = [];
        for (const e of result.profiles)
            open.push(...L.owned(e.id, rules));
        const save = () => root._store(L.merge(root.imported, result.profiles));
        if (open.length === 0) {
            save();
            _finish();
        } else {
            _root(_deleteScript, _pairs(open), save);
        }
    }

    Process {
        id: importer
        property int code: -1
        property int steps: 0
        onRunningChanged: if (running)
            steps = 0
        function step() {
            if (++steps < 2)
                return;
            if (code === 0) {
                root._imported(content.text);
            } else {
                root.lastError = "The file cannot be read or is too large";
                root._finish();
            }
        }
        stdout: StdioCollector {
            id: content
            onStreamFinished: importer.step()
        }
        onExited: c => {
            code = c;
            step();
        }
    }

    IpcHandler {
        target: "firewall"
        function get(): string {
            const states = {};
            for (const e of root.exceptions)
                states[e.id] = root.stateOf(e.id);
            return JSON.stringify({
                installed: root.installed,
                enabled: root.enabled,
                other: root.rules.other,
                states: states,
                error: root.lastError
            });
        }
        function enable(on: bool): void {
            root.setEnabled(on);
        }
        function exception(id: string, on: bool): void {
            root.setException(id, on);
        }
        function importFile(path: string): void {
            root.importFile(path);
        }
        function remove(id: string): void {
            root.remove(id);
        }
    }
}
