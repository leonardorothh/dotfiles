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

    // Rules the screen has no row for.
    readonly property int otherRules: L.otherCount(rules, exceptions)
    readonly property string policyText: L.policyText(policy)

    function summary(specs) {
        return L.summary(specs);
    }

    // ---- Reading ----

    property bool _again: false

    // Waiting for a fresh read before it changes anything.
    property var _next: null

    function _fresh(next) {
        _next = next;
        refresh();
    }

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
        property int steps: 0
        onRunningChanged: if (running)
            steps = 0
        // Done once the process exited and stdout is read (either order).
        function step() {
            if (++steps === 2)
                Qt.callLater(root._read, state.text);
        }
        onExited: step()
        stdout: StdioCollector {
            id: state
            onStreamFinished: reader.step()
        }
    }

    function _read(text) {
        const part = text.split("\u001e");
        root.installed = part[0].trim() === "yes";
        root.enabled = root.installed && L.parseEnabled(part[1] ?? "");
        root.policy = L.parsePolicy(part[2] ?? "");
        root.rules = L.parseRules(part[3] ?? "");
        // A newer read was asked for while this one ran.
        if (_again) {
            _again = false;
            reader.running = true;
            return;
        }
        ready = true;
        if (_next) {
            const next = _next;
            _next = null;
            next();
        } else if (_finishing) {
            _finishing = false;
            busy = false;
        }
    }

    // ---- Changes ----

    // The password prompt can stay open for long: right before changing
    // anything, as root, each rule is checked again. An incoming rule open to
    // anywhere on the same ports with another comment means: touch nothing.
    readonly property string _guard: 'check() { cat "$1/user.rules" "$1/user6.rules" 2>/dev/null | awk -v p="$2" -v n="$3" -v c="comment=$4" \'$2 == "tuple" && (NF == 10 || NF == 11) && $10 == "in" && ($7 == "0.0.0.0/0" || $7 == "::/0") && $8 == "any" && $9 == $7 && $5 == p && $6 == n && $11 != c { bad = 1 } END { exit bad }\' || { echo "The rules changed outside this screen" >&2; exit 3; }; }; '
    // Arguments: rules dir, comment, its hex form, then proto/ports pairs.
    readonly property string _addScript: _guard + 'd=$1 c=$2 h=$3; shift 3; i=0; for a; do i=$((i+1)); [ $((i%2)) = 1 ] && { p=$a; continue; }; check "$d" "$p" "$a" "$h"; done; while [ $# -ge 2 ]; do ufw allow proto "$1" to any port "$2" comment "$c" || exit; shift 2; done'
    // Arguments: rules dir, then hex comment/proto/ports triples.
    readonly property string _deleteScript: _guard + 'd=$1; shift; i=0; for a; do case $((i%3)) in 0) h=$a ;; 1) p=$a ;; 2) check "$d" "$p" "$a" "$h" ;; esac; i=$((i+1)); done; while [ $# -ge 3 ]; do ufw delete allow proto "$2" to any port "$3" || exit; shift 3; done'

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

    // Delete arguments for everything these exception ids own.
    function _triples(ids) {
        const args = [];
        for (const id of ids)
            for (const s of L.owned(id, rules))
                args.push(L.hex("rice:" + id), s.proto, s.ports);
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
    // deletes what is ours, also when only part of it is there. Both decide on
    // a fresh read: the terminal may have changed the rules.
    function setException(id, on) {
        if (busy || !installed || !find(id))
            return;
        _begin();
        _fresh(() => {
            const e = root.find(id);
            const state = e ? L.state(e, root.rules) : "off";
            if (e && on && state === "off")
                root._root(root._addScript, [root.ufwDir, "rice:" + id, L.hex("rice:" + id)].concat(root._pairs(L.missing(e, root.rules))));
            else if (e && !on && L.owned(id, root.rules).length > 0)
                root._root(root._deleteScript, [root.ufwDir].concat(root._triples([id])));
            else {
                if ((on && state === "conflict") || (!on && state !== "off"))
                    root.lastError = "The rules changed outside this screen";
                root._finish();
            }
        });
    }

    function _store(list) {
        Settings.network.firewallExceptions = list;
    }

    function remove(id) {
        if (busy || !imported.some(e => e.id === id))
            return;
        const drop = () => root._store(root.imported.filter(e => e.id !== id));
        _begin();
        _fresh(() => {
            const args = root._triples([id]);
            if (args.length === 0) {
                drop();
                root._finish();
            } else {
                root._root(root._deleteScript, [root.ufwDir].concat(args), drop);
            }
        });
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
        const save = () => root._store(L.merge(root.imported, result.profiles));
        _fresh(() => {
            const args = root._triples(result.profiles.map(e => e.id));
            if (args.length === 0) {
                save();
                root._finish();
            } else {
                root._root(root._deleteScript, [root.ufwDir].concat(args), save);
            }
        });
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
                other: root.otherRules,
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
