pragma Singleton

import QtQuick
import Quickshell
import "DockLogic.js" as Logic
import "SettingsLogic.js" as SettingsLogic

// The dock's options (Settings > Bar & Dock), with a live preview.
//
// Settings.dock holds the saved values. This service holds a draft the dock
// follows at once, always inside the allowed ranges (DockLogic.sanitize).
// save() writes it, revert() goes back; closing the settings window with
// unsaved changes reverts them. The pinned apps are not part of the draft.
Singleton {
    id: root

    readonly property var keys: Logic.keys

    // Draft, filled from Settings.dock by revert().
    property bool enabled
    property string mode
    property string position
    property int iconSize
    property real magnification
    property bool appsButton
    property int edgeGap
    property bool fullWidth
    property bool customOpacity
    property real opacity

    function _saved(key) {
        return Logic.sanitize(key, Settings.dock[key], Settings.dock.defaults);
    }
    function _same(a, b) {
        return typeof a === "number" ? Math.abs(a - b) < 0.001 : a === b;
    }

    readonly property bool dirty: keys.some(k => !_same(root[k], _saved(k)))

    function set(key, value) {
        if (!keys.includes(key)) {
            console.warn("DockSettings: unknown key", key);
            return;
        }
        root[key] = Logic.sanitize(key, value, Settings.dock.defaults);
    }
    function save() {
        // Snapshot first: each write runs the change handler below.
        const draft = keys.map(k => [k, root[k]]);
        for (const [k, v] of draft)
            if (Settings.dock[k] !== v)
                Settings.dock[k] = v;
    }
    function revert() {
        for (const k of keys)
            root[k] = _saved(k);
        _remember();
    }

    // What was saved when the draft last looked (SettingsLogic.follow).
    property var _seen: ({})
    function _remember() {
        const seen = {};
        for (const k of keys)
            seen[k] = _saved(k);
        _seen = seen;
    }
    function _follow() {
        for (const k of keys) {
            const v = SettingsLogic.follow(_seen[k], root[k], _saved(k));
            if (v !== undefined && !_same(v, root[k]))
                root[k] = v;
        }
        _remember();
    }
    // Defaults file (~/.config/rice/defaults/dock.json).
    function resetDefaults() {
        for (const k of keys)
            root[k] = Logic.sanitize(k, Settings.dock.defaults[k], Settings.dock.defaults);
    }

    // Saved values changed (load, save, hand edit, a pin from the dock): take
    // them. With the window open, only where the draft was not edited.
    readonly property string _savedState: JSON.stringify(keys.map(k => _saved(k)))
    on_SavedStateChanged: ShellState.settingsOpen ? _follow() : revert()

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
}
