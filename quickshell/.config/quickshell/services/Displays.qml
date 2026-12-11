pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "DisplayLogic.js" as L

// Screens (Settings > Displays): the connected outputs, one saved profile
// per set of screens (re-applied when the same set comes back), the
// projection popup for a set never seen, the keep/revert confirm after a
// risky change, the primary screen and clamshell (lid closed with an
// external screen on). Profiles live in Settings.displays; Hyprland gets
// them through hypr lua/lib/displays.lua (apply_file on a JSON file in
// $XDG_RUNTIME_DIR). Rules in DisplayLogic.js.
//
// qs ipc call displays info | popup | close | choose <mirror|extend|external|internal>
//   | keep | revert | set <identity> <field> <value> | primary <identity>
//   | identify | brightness <identity> <0-100> | brightnessStep <+N|-N>
Singleton {
    id: root

    // Outputs as `hyprctl monitors all -j` reports them (disabled ones too).
    property var outputs: []
    readonly property var ids: L.identities(outputs)
    readonly property string key: outputs.length > 0 ? L.setKey(outputs) : ""
    readonly property bool known: key !== "" && !!(Settings.displays.profiles ?? {})[key]
    readonly property var saved: known ? Settings.displays.profiles[key] : null
    // What is on screen now, as a profile.
    readonly property var profile: outputs.length > 0 ? L.profileFromOutputs(outputs, saved ? saved.primary : "") : null
    readonly property string primary: profile ? profile.primary : ""
    readonly property string primaryPort: portOf(primary)
    readonly property bool hasExternal: outputs.some(o => !L.isInternal(o.name))

    // Risky change waiting for Keep: { before, after } (profiles), or null.
    property var pending: null
    readonly property int confirmSeconds: 15
    property int secondsLeft: 0

    // A set never seen is connected: the island shows the popup (after
    // unlock when locked).
    property bool popupRequested: false
    property bool lidClosed: false
    property bool clamshell: false
    property bool identifying: false
    property string lastError: ""

    // The lid closed in clamshell and then the last external went away.
    signal clamshellEnded

    function portOf(identity) {
        for (const port in ids)
            if (ids[port] === identity)
                return port;
        return "";
    }

    function output(identity) {
        const port = portOf(identity);
        return outputs.find(o => o.name === port) ?? null;
    }

    function _copy(v) {
        return JSON.parse(JSON.stringify(v));
    }

    function _panelId() {
        const o = outputs.find(o => L.isInternal(o.name));
        return o ? ids[o.name] : "";
    }

    // ---- apply ----

    // Applies `p` (guarded). `save`: store it as this set's profile, at once
    // or, when `confirm` (default: the change is risky), on keep().
    function apply(p, save, confirm) {
        if (!p || outputs.length === 0)
            return;
        const before = L.beforeOf(_sent, _sentKey, key, profile);
        let g = L.guard(p, outputs);
        const panel = _panelId();
        if (clamshell && panel && g.outputs[panel]) {
            const others = Object.keys(g.outputs).filter(id => id !== panel && g.outputs[id].enabled);
            if (others.length > 0) {
                g.outputs[panel].enabled = false;
                for (const id of others)
                    if (g.outputs[id].mirror === panel)
                        g.outputs[id].mirror = "";
            }
        }
        g.primary = L.defaultPrimary(g, outputs);
        _send(g);
        if (!save)
            return;
        const risky = confirm === undefined ? L.needsConfirm(before, g) : confirm;
        const next = L.nextPending(pending, before, g, risky);
        if (next.save) {
            _save(g);
            return;
        }
        pending = next.pending;
        // A new risky change gets the full time; a calm one keeps the clock.
        if (risky || !countdown.running) {
            secondsLeft = confirmSeconds;
            countdown.restart();
        }
    }

    function keep() {
        if (!pending)
            return;
        const after = pending.after;
        _stopPending();
        _save(after);
    }

    function revert() {
        if (!pending)
            return;
        const before = pending.before;
        _stopPending();
        apply(before, false);
    }

    function _stopPending() {
        countdown.stop();
        pending = null;
        secondsLeft = 0;
    }

    function _save(g) {
        const p = _copy(g);
        // Clamshell turns the panel off at runtime only.
        const panel = _panelId();
        if (clamshell && panel && p.outputs[panel])
            p.outputs[panel].enabled = saved?.outputs?.[panel]?.enabled ?? true;
        p.lastUsed = Date.now();
        const all = _copy(Settings.displays.profiles ?? {});
        all[key] = p;
        Settings.displays.profiles = all;
        Settings.displays.active = key;
    }

    // Last layout sent and the set it was for (see DisplayLogic.beforeOf).
    property var _sent: null
    property string _sentKey: ""

    function _send(g) {
        _sent = _copy(g);
        _sentKey = key;
        const ports = {};
        for (const port in ids)
            ports[ids[port]] = port;
        _queued = JSON.stringify({
            profile: g,
            ports: ports
        });
        if (!sender.running)
            _flush();
    }

    property string _queued: ""
    readonly property string _file: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/atol-displays.json"

    function _flush() {
        if (_queued === "")
            return;
        sender.command = ["sh", "-c", 'printf "%s" "$1" > "$2" && hyprctl eval "return require(\\"lib.displays\\").apply_file(\\"$2\\")"', "sh", _queued, _file];
        _queued = "";
        sender.running = true;
    }

    Process {
        id: sender
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim();
                if (t !== "ok" && t !== "") {
                    root.lastError = t;
                    console.warn("Displays: apply:", t);
                } else {
                    root.lastError = "";
                }
            }
        }
        onExited: {
            root.refresh();
            settleSoon.restart();
            settleLate.restart();
            root._flush();
        }
    }

    // A real screen takes a moment to switch mode, scale or rotation: read
    // the screens again once it has (the page and the next Revert use them).
    Timer {
        id: settleSoon
        interval: 500
        onTriggered: root.refresh()
    }
    Timer {
        id: settleLate
        interval: 1500
        onTriggered: root.refresh()
    }

    // ---- page and popup actions ----

    // Base for an edit: the change waiting for Keep, else the screen state.
    function _base() {
        return _copy(pending ? pending.after : L.beforeOf(_sent, _sentKey, key, profile));
    }

    // Changes fields of one output (Settings > Displays). Refuses to turn
    // off the last enabled output.
    function setOutput(identity, changes) {
        const p = _base();
        if (!p || !p.outputs[identity])
            return false;
        if (changes.enabled === false) {
            const on = Object.keys(p.outputs).filter(id => id !== identity && p.outputs[id].enabled && p.outputs[id].mirror === "");
            if (on.length === 0)
                return false;
        }
        Object.assign(p.outputs[identity], changes);
        apply(p, true);
        return true;
    }

    // New positions from the arrangement ({ identity: { x, y } }); no
    // confirm needed.
    function setPositions(positions) {
        const p = _base();
        if (!p)
            return;
        for (const id in positions) {
            if (!p.outputs[id])
                continue;
            p.outputs[id].x = positions[id].x;
            p.outputs[id].y = positions[id].y;
        }
        apply(p, true);
    }

    // Short name for the UI: "Built-in display", "<make> <model>" or the port.
    function label(identity) {
        const o = output(identity);
        if (!o)
            return identity;
        if (L.isInternal(o.name))
            return I18n.tr("Built-in display");
        const name = ((o.make || "") + " " + (o.model || "")).trim();
        return name || o.name;
    }

    function setPrimary(identity) {
        const p = _base();
        if (!p || !p.outputs[identity])
            return;
        p.primary = identity;
        apply(p, true, false);
    }

    // Projection popup tile. Extend applies at once, the others confirm.
    function choose(name) {
        popupRequested = false;
        const p = L.choice(name, outputs);
        if (p)
            apply(p, true, name !== "extend");
    }

    function openPopup() {
        if (hasExternal)
            popupRequested = true;
    }

    function closePopup() {
        popupRequested = false;
    }

    function forget(setKey) {
        const all = _copy(Settings.displays.profiles ?? {});
        delete all[setKey];
        Settings.displays.profiles = all;
        if (Settings.displays.active === setKey)
            Settings.displays.active = "";
    }

    function identify() {
        identifying = true;
        identifyTimer.restart();
    }

    // Lid switch (services/PowerButtons.qml). True when handled here.
    function lidChanged(closed) {
        lidClosed = closed;
        const panel = _panelId();
        if (closed) {
            const externalOn = outputs.some(o => !L.isInternal(o.name) && !o.disabled);
            if (!panel || !externalOn)
                return false;
            clamshell = true;
            apply(profile, false);
            return true;
        }
        if (!clamshell)
            return false;
        clamshell = false;
        _applyKnownOrCurrent();
        return false;
    }

    function _applyKnownOrCurrent() {
        const p = saved ? _copy(saved) : _copy(profile);
        const panel = _panelId();
        if (panel && p.outputs[panel])
            p.outputs[panel].enabled = saved?.outputs?.[panel]?.enabled ?? true;
        apply(p, false);
    }

    // ---- brightness ----

    // 0..1, or -1 when the screen has no software brightness.
    function brightnessOf(identity) {
        const port = portOf(identity);
        if (L.isInternal(port))
            return Brightness.available ? Brightness.level : -1;
        const v = DdcBrightness.level(port);
        return DdcBrightness.supported(port) && v >= 0 ? v / 100 : -1;
    }

    function canSetBrightness(identity) {
        const port = portOf(identity);
        return L.isInternal(port) ? Brightness.available : DdcBrightness.supported(port);
    }

    function setBrightness(identity, percent, osd) {
        const port = portOf(identity);
        if (L.isInternal(port)) {
            Brightness.set(percent / 100);
            return;
        }
        if (!DdcBrightness.supported(port))
            return;
        DdcBrightness.set(port, percent, osd === true);
        const all = _copy(Settings.displays.brightness ?? {});
        all[identity] = Math.max(0, Math.min(100, Math.round(percent)));
        Settings.displays.brightness = all;
    }

    // Brightness keys (scripts/brightness-step.sh): "handled" when the
    // focused screen is an external one with DDC, else "internal" (the
    // script changes the backlight itself).
    function brightnessStep(delta) {
        const port = Hyprland.focusedMonitor?.name ?? "";
        if (!port || L.isInternal(port) || !DdcBrightness.supported(port))
            return "internal";
        const now = DdcBrightness.level(port);
        setBrightness(ids[port], (now >= 0 ? now : 50) + delta, true);
        return "handled";
    }

    // Saved levels come back when a screen with DDC appears.
    Connections {
        target: DdcBrightness
        function onDetected() {
            const saved = Settings.displays.brightness ?? {};
            for (const port in DdcBrightness.buses) {
                const id = root.ids[port];
                if (id !== undefined && saved[id] !== undefined)
                    DdcBrightness.set(port, saved[id], false);
                else
                    DdcBrightness.read(port);
            }
        }
    }

    // ---- outputs and hotplug ----

    function refresh() {
        if (!query.running)
            query.running = true;
        else
            _again = true;
    }
    property bool _again: false

    Process {
        id: query
        command: ["hyprctl", "monitors", "all", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let list = [];
                try {
                    list = JSON.parse(text);
                } catch (e) {
                    console.warn("Displays: bad hyprctl output");
                    return;
                }
                root._setOutputs(list);
            }
        }
        onExited: {
            if (root._again) {
                root._again = false;
                running = true;
            }
        }
    }

    // Set key seen at the last reconcile ("" before the first one).
    property string _lastKey: ""
    property var _lastPorts: []

    // Only a reload makes Hyprland ask a screen for its modes again: a few
    // tries, further and further apart.
    property int _modelessTries: 0
    Timer {
        id: modelessRetry
        interval: 3000 * Math.pow(2, root._modelessTries)
        onTriggered: {
            root._modelessTries++;
            Quickshell.execDetached(["hyprctl", "reload"]);
        }
    }

    function _setOutputs(list) {
        outputs = L.realOutputs(list);
        if (!L.modeless(outputs)) {
            _modelessTries = 0;
            modelessRetry.stop();
        } else if (_modelessTries < 5 && !modelessRetry.running) {
            modelessRetry.start();
        }
        if (!Settings.loaded)
            return;
        if (key !== _lastKey) {
            _reloaded = false;
            _reconcile();
        } else if (_reloaded) {
            _reloaded = false;
            _reapply();
        }
    }

    // A Hyprland reload (Settings, matugen's post hook...) puts the screens
    // back on the load-time rules, which leave out disabled and mirror:
    // the current layout goes back on top.
    property bool _reloaded: false

    // Screens as they were when the reload started (set before the refresh).
    property var _beforeReload: null

    function _reapply() {
        if (pending)
            _send(pending.after);
        else if (_beforeReload)
            apply(_beforeReload, false);
        _beforeReload = null;
    }

    Connections {
        target: Settings
        function onLoadedChanged() {
            if (Settings.loaded && root.outputs.length > 0 && root.key !== root._lastKey)
                root._reconcile();
        }
    }

    function _reconcile() {
        const first = _lastKey === "";
        const ports = outputs.map(o => o.name);
        const added = ports.filter(p => !_lastPorts.includes(p));
        _lastKey = key;
        _lastPorts = ports;
        if (pending)
            _stopPending();
        popupRequested = false;
        if (clamshell && !outputs.some(o => !L.isInternal(o.name) && !o.disabled)) {
            clamshell = false;
            _applyKnownOrCurrent();
            if (lidClosed)
                clamshellEnded();
        } else if (known) {
            apply(_copy(saved), false);
            const all = _copy(Settings.displays.profiles);
            all[key].lastUsed = Date.now();
            Settings.displays.profiles = all;
            Settings.displays.active = key;
        } else {
            // "External only" (saved or still unconfirmed) and the external
            // went away: nothing shows a picture, bring the panel back.
            if (L.needsRescue(profile))
                apply(_copy(profile), false);
            if (L.asksForMode(outputs) && Settings.displays.popupOnUnknown)
                popupRequested = true;
        }
        // Lid already closed (read at start, or closed while docked).
        if (lidClosed && !clamshell)
            lidChanged(true);
        if (!first && added.length > 0) {
            _fillPorts = added;
            fillTimer.restart();
        }
        DdcBrightness.detect();
    }

    property var _fillPorts: []

    // A new screen gets its wallpaper once Hyprland has placed it.
    Timer {
        id: fillTimer
        interval: 1500
        onTriggered: {
            for (const port of root._fillPorts)
                Wallpaper.fillOutput(port);
            root._fillPorts = [];
        }
    }

    Timer {
        id: debounce
        interval: 300
        onTriggered: root.refresh()
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded") {
                // Several reloads in a row: keep the layout from before the first.
                if (!root._reloaded)
                    root._beforeReload = L.beforeOf(root._sent, root._sentKey, root.key, root.profile);
                root._reloaded = true;
            }
            if (event.name.startsWith("monitor") || event.name === "configreloaded")
                debounce.restart();
        }
    }

    Timer {
        id: countdown
        interval: 1000
        repeat: true
        onTriggered: {
            root.secondsLeft--;
            if (root.secondsLeft <= 0)
                root.revert();
        }
    }

    Timer {
        id: identifyTimer
        interval: 3000
        onTriggered: root.identifying = false
    }

    Component.onCompleted: {
        lidReader.running = true;
        refresh();
    }

    // The lid may already be closed when the shell starts (docked login,
    // shell restart in clamshell): only switch events are seen after.
    Process {
        id: lidReader
        command: ["sh", "-c", "cat /proc/acpi/button/lid/*/state 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (L.parseLidState(text))
                    root.lidChanged(true);
            }
        }
    }

    // After a suspend (hypridle's after_sleep_cmd): the lid may have moved
    // while no switch event was delivered, and a screen may be back without a
    // mode.
    function resumed() {
        _modelessTries = 0;
        lidAfterResume.running = true;
        refresh();
    }

    Process {
        id: lidAfterResume
        command: lidReader.command
        stdout: StdioCollector {
            onStreamFinished: {
                const closed = L.parseLidState(text);
                if (closed !== root.lidClosed)
                    root.lidChanged(closed);
            }
        }
    }

    IpcHandler {
        target: "displays"

        function info(): string {
            return JSON.stringify({
                key: root.key,
                known: root.known,
                primary: root.primary,
                primaryPort: root.primaryPort,
                clamshell: root.clamshell,
                popupRequested: root.popupRequested,
                pending: root.pending,
                secondsLeft: root.secondsLeft,
                lastError: root.lastError,
                profile: root.profile
            });
        }
        function popup(): void {
            root.openPopup();
        }
        function resumed(): void {
            root.resumed();
        }
        function close(): void {
            root.closePopup();
        }
        function choose(name: string): void {
            root.choose(name);
        }
        function keep(): void {
            root.keep();
        }
        function revert(): void {
            root.revert();
        }
        // Numbers and booleans are parsed; anything else stays a string.
        function set(identity: string, field: string, value: string): string {
            let v = value;
            if (value === "true" || value === "false")
                v = value === "true";
            else if (value !== "" && !isNaN(Number(value)) && field !== "mode" && field !== "mirror")
                v = Number(value);
            const c = {};
            c[field] = v;
            return root.setOutput(identity, c) ? "ok" : "refused";
        }
        function primary(identity: string): void {
            root.setPrimary(identity);
        }
        function identify(): void {
            root.identify();
        }
        function brightness(identity: string, percent: int): void {
            root.setBrightness(identity, percent, false);
        }
        function brightnessStep(delta: string): string {
            return root.brightnessStep(Number(delta));
        }
    }
}
