pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "BarLogic.js" as Logic

// The bar's options (Settings > Bar & Dock), with a live preview.
//
// Settings.bar holds the saved values. This service holds a draft the bar
// follows at once, always inside the allowed ranges (BarLogic.sanitize).
// save() writes it, revert() goes back; closing the settings window with
// unsaved changes reverts them.
//
// IPC: `qs ipc call bar get <key> | set <key> <value> | save | revert |
// reset | dirty`.
Singleton {
    id: root

    readonly property var keys: Object.keys(Logic.defaults)

    property bool notch: false
    property bool showWeather: false
    property bool showDate: false
    property bool showTime: true
    property bool clock24h: false
    property bool showBattery: false
    property int topGap: 6
    property int height: 30
    property int padding: 14
    property bool customOpacity: false
    property real opacity: 0.72
    property bool pillWorkspaces: false
    property int workspaceMin: 5
    property bool visualizer: true

    function _saved(key) {
        return Logic.sanitize(key, Settings.bar[key]);
    }
    function _same(a, b) {
        return typeof a === "number" ? Math.abs(a - b) < 0.001 : a === b;
    }

    readonly property bool dirty: keys.some(k => !_same(root[k], _saved(k)))

    function set(key, value) {
        if (!keys.includes(key)) {
            console.warn("BarSettings: unknown key", key);
            return;
        }
        const v = Logic.sanitize(key, value);
        // The pill keeps at least one item.
        if (Logic.canSet(root, key, v, Power.hasBattery))
            root[key] = v;
    }
    function save() {
        // Snapshot first: each write runs the change handler below.
        const draft = keys.map(k => [k, root[k]]);
        for (const [k, v] of draft)
            if (Settings.bar[k] !== v)
                Settings.bar[k] = v;
    }
    function revert() {
        for (const k of keys)
            root[k] = _saved(k);
    }
    function resetDefaults() {
        for (const k of keys)
            root[k] = Logic.defaults[k];
    }

    // Saved values changed (load, save, hand edit): take them, unless the
    // settings window is open with a draft of its own.
    readonly property string _savedState: JSON.stringify(keys.map(k => _saved(k)))
    on_SavedStateChanged: if (!ShellState.settingsOpen)
        revert()

    // A reload keeps the settings window open, and this draft starts before
    // the files are read: take the saved values once they are there.
    Connections {
        target: Settings
        function onLoadedChanged() {
            if (Settings.loaded)
                root.revert();
        }
    }

    Connections {
        target: ShellState
        function onSettingsOpenChanged() {
            if (!ShellState.settingsOpen && root.dirty)
                root.revert();
        }
    }

    Component.onCompleted: revert()

    IpcHandler {
        target: "bar"
        function get(key: string): string {
            return root.keys.includes(key) ? String(root[key]) : "unknown key " + key + " (" + root.keys.join(", ") + ")";
        }
        function set(key: string, value: string): string {
            if (!root.keys.includes(key))
                return "unknown key " + key + " (" + root.keys.join(", ") + ")";
            root.set(key, Logic.parse(key, value));
            return String(root[key]);
        }
        function save(): void {
            root.save();
        }
        function revert(): void {
            root.revert();
        }
        function reset(): void {
            root.resetDefaults();
        }
        function dirty(): bool {
            return root.dirty;
        }
    }
}
