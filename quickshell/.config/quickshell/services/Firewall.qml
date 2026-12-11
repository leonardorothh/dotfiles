pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "FirewallLogic.js" as L

// ufw (Settings > Network > Firewall). State is read from the files in
// /etc/ufw, which needs no root on Arch; where only root may read them,
// unlock() reads them once and every change brings them back. Each change is one `pkexec` call (the shell's
// polkit agent asks for the password) running a constant script: ports and
// names only travel as arguments. Rules made here carry the comment
// "atol:<id>"; other rules are never touched. Imported exceptions live in
// `Settings.network.firewallExceptions`.
//
// qs ipc call firewall get | enable <bool> | exception <id> <bool>
//   | importFile <path> | remove <id> | unlock | addresses
Singleton {
    id: root

    // ATOL_UFW_DIR / ATOL_UFW_DEFAULTS: for the tests.
    readonly property string ufwDir: Quickshell.env("ATOL_UFW_DIR") || "/etc/ufw"
    readonly property string defaultsFile: Quickshell.env("ATOL_UFW_DEFAULTS") || "/etc/default/ufw"

    // True once the state was read for the first time.
    property bool ready: false
    property bool installed: false
    property bool enabled: false
    property var policy: ({
            input: "",
            output: ""
        })
    property var rules: L.parseRules("", false)
    // `locked`: only root may read the rule files. `known`: the state shown is
    // real (readable, or already read as root).
    property bool locked: false
    readonly property bool known: !locked || _rootText !== ""
    property string _rootText: ""
    property bool busy: false
    property string lastError: ""

    // Imported exceptions as stored; broken hand edits are left out.
    readonly property var imported: L.cleanStored(JSON.parse(JSON.stringify(Settings.network.firewallExceptions ?? [])))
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
    readonly property string policyText: L.policyText(policy, I18n.tr)

    function noteOf(id) {
        const e = find(id);
        return e ? L.note(e, rules) : "";
    }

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

    // Prints the state in sections split by the record separator: ufw
    // installed, ufw.conf, the defaults, the rules, "locked" when a file is
    // there but not readable. Arguments: rules dir, defaults file.
    readonly property string _dump: 'PATH="$PATH:/usr/sbin:/sbin"; command -v ufw >/dev/null && echo yes; printf "\\036"; cat "$1/ufw.conf"; printf "\\036"; cat "$2"; printf "\\036"; cat "$1/user.rules" "$1/user6.rules"; printf "\\036"; [ -d "$1" ] && [ ! -x "$1" ] && echo locked; for f in "$1/ufw.conf" "$1/user.rules" "$1/user6.rules"; do [ -e "$f" ] && [ ! -r "$f" ] && echo locked; done'

    Process {
        id: reader
        command: ["sh", "-c", root._dump, "sh", root.ufwDir, root.defaultsFile]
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

    function _apply(text) {
        const part = text.split("\u001e");
        installed = part[0].trim() === "yes";
        enabled = installed && L.parseEnabled(part[1] ?? "");
        policy = L.parsePolicy(part[2] ?? "");
        rules = L.parseRules(part[3] ?? "", L.parseIpv6(part[2] ?? ""));
    }

    function _read(text) {
        locked = (text.split("\u001e")[4] ?? "").trim() !== "";
        // What root saw last beats a partial read.
        _apply(locked && _rootText !== "" ? _rootText : text);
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

    // ---- Addresses (to reach this machine, e.g. over SSH) ----

    property var addresses: ({
            lan: "",
            tailscale: ""
        })
    readonly property string addressLines: L.addressLines(addresses, I18n.tr)

    function refreshAddresses() {
        addressReader.running = true;
    }

    Process {
        id: addressReader
        command: ["sh", "-c", 'ip -j -4 addr show; printf "\\036"; ip -j -4 route show default']
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const part = text.split("\u001e");
                root.addresses = L.addresses(part[0], part[1] ?? "");
            }
        }
    }

    // Connect or disconnect in a terminal (scripts/tailscale.sh); the state
    // is read back from the addresses.
    function setTailscale(on) {
        Quickshell.execDetached([Quickshell.shellDir + "/scripts/tailscale.sh", on ? "up" : "down"]);
    }

    // ---- Changes ----

    // The password prompt can stay open for long: right before changing
    // anything, as root, each rule is checked again. An incoming rule open to
    // anywhere on the same ports with another comment means: touch nothing.
    // check <dir> <proto> <ports> <comment hex> <family: any|0.0.0.0/0|::/0>
    readonly property string _guard: 'check() { cat "$1/user.rules" "$1/user6.rules" 2>/dev/null | awk -v p="$2" -v n="$3" -v c="comment=$4" -v g="$5" \'$2 == "tuple" && (NF == 10 || NF == 11) && $10 == "in" && (g == "any" ? ($7 == "0.0.0.0/0" || $7 == "::/0") : $7 == g) && $8 == "any" && $9 == $7 && $5 == p && $6 == n && $11 != c { bad = 1 } END { exit bad }\' || { echo "The rules changed outside this screen" >&2; exit 3; }; }; '
    // Arguments: rules dir, comment, its hex form, family to check, then
    // proto/ports pairs. A failure takes back what this run added.
    readonly property string _addScript: _guard + 'd=$1 c=$2 h=$3 g=$4; shift 4; i=0; for a; do i=$((i+1)); [ $((i%2)) = 1 ] && { p=$a; continue; }; check "$d" "$p" "$a" "$h" "$g"; done; added=; while [ $# -ge 2 ]; do if ufw allow proto "$1" to any port "$2" comment "$c"; then added="$added $1 $2"; shift 2; else r=$?; set -- $added; while [ $# -ge 2 ]; do ufw delete allow proto "$1" to any port "$2" >/dev/null; shift 2; done; exit $r; fi; done'
    // Arguments: rules dir, then per rule: comment hex, family to check,
    // family to delete ("any": both), proto, ports.
    readonly property string _deleteScript: _guard + 'd=$1; shift; i=0; for a; do case $((i%5)) in 0) h=$a ;; 1) g=$a ;; 3) p=$a ;; 4) check "$d" "$p" "$a" "$h" "$g" ;; esac; i=$((i+1)); done; while [ $# -ge 5 ]; do if [ "$3" = any ]; then ufw delete allow proto "$4" to any port "$5"; else ufw delete allow proto "$4" from "$3" to any port "$5"; fi || exit; shift 5; done'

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
        let command = ["pkexec", "sh", "-c", script, "atol-firewall"];
        // Only root can read the rules: the same prompt brings them back.
        if (locked)
            command = ["pkexec", "sh", "-c", 'u=$1 v=$2; shift 2; (' + script + '); r=$?; printf "\\035"; set -- "$u" "$v"; ' + _dump + '; exit $r', "atol-firewall", ufwDir, defaultsFile];
        action.command = command.concat(args);
        action.running = true;
    }

    function unlock() {
        if (busy || !locked)
            return;
        _begin();
        _then = null;
        action.command = ["pkexec", "sh", "-c", 'printf "\\035"; ' + _dump + '; true', "atol-firewall", ufwDir, defaultsFile];
        action.running = true;
    }

    function _pairs(specs) {
        const args = [];
        for (const s of specs)
            args.push(s.proto, s.ports);
        return args;
    }

    // With IPv6 off only the IPv4 rules count.
    function _family(from) {
        return rules.ipv6 ? from : "0.0.0.0/0";
    }

    // _deleteScript arguments for everything these exception ids own.
    function _deleteArgs(ids) {
        const args = [];
        for (const d of L.deletions(ids, rules))
            args.push(L.hex(d.tag + ":" + d.id), _family(d.from), d.from, d.proto, d.ports);
        return args;
    }

    // Finishes once the process exited and both streams are read (any order).
    Process {
        id: action
        property int code: -1
        property int steps: 0
        onRunningChanged: if (running)
            steps = 0
        function step() {
            if (++steps < 3)
                return;
            const mark = out.text.indexOf("\u001d");
            if (mark >= 0) {
                root._rootText = out.text.slice(mark + 1);
                root._apply(root._rootText);
            }
            const then = root._then;
            root._then = null;
            if (code === 0) {
                if (then)
                    then();
            } else {
                const lines = err.text.trim().split("\n");
                // pkexec: 126 the prompt was dismissed, 127 not authorized.
                root.lastError = code === 126 ? I18n.tr("Cancelled") : (code === 127 ? I18n.tr("Not authorized") : (lines[lines.length - 1] || I18n.tr("ufw failed")));
                console.warn("Firewall: command exited with", code, "-", err.text.trim());
            }
            root._finish();
        }
        stdout: StdioCollector {
            id: out
            onStreamFinished: action.step()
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
        if (busy || !installed || !known)
            return;
        _begin();
        _root(on ? "ufw --force enable && systemctl enable ufw.service" : "ufw disable && systemctl disable ufw.service", []);
    }

    // On only from "off": ports another rule owns are never taken over. Off
    // deletes what is ours, also when only part of it is there. Both decide on
    // a fresh read: the terminal may have changed the rules.
    function setException(id, on) {
        if (busy || !installed || !known || !find(id))
            return;
        _begin();
        _fresh(() => {
            const e = root.find(id);
            const state = e ? L.state(e, root.rules) : "off";
            if (e && on && state === "off")
                root._root(root._addScript, [root.ufwDir, "atol:" + id, L.hex("atol:" + id), root._family("any")].concat(root._pairs(L.missing(e, root.rules))));
            else if (e && !on && L.owned(id, root.rules).length > 0)
                root._root(root._deleteScript, [root.ufwDir].concat(root._deleteArgs([id])));
            else {
                if ((on && state === "conflict") || (!on && state !== "off"))
                    root.lastError = I18n.tr("The rules changed outside this screen");
                root._finish();
            }
        });
    }

    function _store(list) {
        Settings.network.firewallExceptions = list;
    }

    function remove(id) {
        if (busy || !known || !imported.some(e => e.id === id))
            return;
        const drop = () => root._store(root.imported.filter(e => e.id !== id));
        _begin();
        _fresh(() => {
            const args = root._deleteArgs([id]);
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
        if (busy || !installed || !known || !path.trim())
            return;
        _begin();
        // Only a regular file, read once: what is checked is what is parsed.
        importer.command = ["sh", "-c", '[ -e "$1" ] || exit 2; [ -f "$1" ] || exit 3; t=$(mktemp) || exit 1; trap \'rm -f "$t"\' EXIT; head -c 65537 -- "$1" >"$t" || exit 1; [ "$(wc -c <"$t")" -le 65536 ] || exit 4; cat "$t"', "sh", L.expandHome(path, Quickshell.env("HOME"))];
        importer.running = true;
    }

    function _imported(text) {
        const result = L.parseProfiles(text, I18n.tr);
        if (result.error) {
            lastError = result.error;
            _finish();
            return;
        }
        const profiles = L.assignIds(imported, result.profiles);
        const save = () => root._store(L.merge(root.imported, profiles));
        // Replaced exceptions that are open are closed first.
        _fresh(() => {
            const args = root._deleteArgs(profiles.map(e => e.id));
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
                root.lastError = ({
                        2: I18n.tr("File not found"),
                        3: I18n.tr("Not a regular file"),
                        4: I18n.tr("The file is larger than 64 KiB")
                    })[code] ?? I18n.tr("The file cannot be read");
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
                locked: !root.known,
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
        function addresses(): string {
            return JSON.stringify(root.addresses);
        }
        function unlock(): void {
            root.unlock();
        }
        function remove(id: string): void {
            root.remove(id);
        }
    }
}
