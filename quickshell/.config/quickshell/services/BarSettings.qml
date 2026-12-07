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

    readonly property var keys: Logic.keys

    // Draft, filled from Settings.bar by revert().
    property bool notch
    property bool showWeather
    property bool showDate
    property bool showTime
    property bool showBattery
    property int topGap
    property int height
    property int padding
    property bool customOpacity
    property real opacity
    property bool pillWorkspaces
    property int workspaceMin
    property bool visualizer
    // Pill groups, left to right (BarLogic.orderItems).
    property var order

    function _saved(key) {
        return Logic.sanitize(key, Settings.bar[key], Settings.bar.defaults);
    }
    function _same(a, b) {
        if (typeof a === "number")
            return Math.abs(a - b) < 0.001;
        return typeof a === "object" ? JSON.stringify(a) === JSON.stringify(b) : a === b;
    }

    readonly property bool dirty: keys.some(k => !_same(root[k], _saved(k)))

    function set(key, value) {
        if (!keys.includes(key)) {
            console.warn("BarSettings: unknown key", key);
            return;
        }
        const v = Logic.sanitize(key, value, Settings.bar.defaults);
        // The pill keeps at least one item.
        if (Logic.canSet(root, key, v, Power.hasBattery))
            root[key] = v;
    }
    function save() {
        // Snapshot first: each write runs the change handler below.
        const draft = keys.map(k => [k, root[k]]);
        for (const [k, v] of draft)
            if (!_same(Settings.bar[k], v))
                Settings.bar[k] = v;
    }
    function revert() {
        for (const k of keys)
            root[k] = _saved(k);
    }
    // Defaults file (~/.config/rice/defaults/bar.json).
    function resetDefaults() {
        for (const k of keys)
            root[k] = Logic.sanitize(k, Settings.bar.defaults[k], Settings.bar.defaults);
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
            root.set(key, Logic.parse(key, value, Settings.bar.defaults));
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
