pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "SettingsLogic.js" as SettingsLogic

// Hyprland window options (Settings > Windows), with a live preview like
// `Look` and `Input`.
//
// Saved values: Settings.hyprland (sparse: only changed keys, in Hyprland's
// option tree, e.g. {general: {gaps_in: 4}}) over
// ~/.config/atol/defaults/hyprland.json. Hyprland applies them at start
// (hypr lua/config/settings.lua). This service holds a draft that Hyprland
// follows at once through `hyprctl eval` into lib.settings.preview; save()
// writes it, revert() (or closing the settings window) goes back.
//
// Keys are dotted paths: "general.gaps_in", "decoration.blur.passes",
// "animations.speed" (not a Hyprland option: lib/settings.lua scales the
// animations in theme/animations.lua with it).
//
// qs ipc call windows get <key> | set <key> <json> | reset <key> | save | revert | dirty
Singleton {
    id: root

    property var defaults: ({})
    property var draft: ({})

    readonly property bool dirty: _canon(draft) !== _canon(Settings.hyprland)

    // ---- Helpers ----
    function _clone(v) {
        return v === undefined ? undefined : JSON.parse(JSON.stringify(v));
    }

    // JSON with sorted keys, so equal objects compare equal.
    function _canon(v) {
        if (v === undefined || v === null)
            return "null";
        if (Array.isArray(v))
            return "[" + v.map(_canon).join(",") + "]";
        if (typeof v === "object")
            return "{" + Object.keys(v).sort().filter(k => v[k] !== undefined).map(k => JSON.stringify(k) + ":" + _canon(v[k])).join(",") + "}";
        return JSON.stringify(v);
    }

    function _isObject(v) {
        return v !== null && typeof v === "object" && !Array.isArray(v);
    }

    function _get(obj, key) {
        let v = obj;
        for (const p of key.split(".")) {
            if (!_isObject(v))
                return undefined;
            v = v[p];
        }
        return v;
    }

    // Lua literal for a JSON-like value.
    function _lua(v) {
        if (v === null || v === undefined)
            return "nil";
        if (typeof v === "string")
            return '"' + v.replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\n/g, "\\n").replace(/\r/g, "\\r") + '"';
        if (typeof v === "number")
            return isFinite(v) ? String(v) : "0";
        if (typeof v === "boolean")
            return String(v);
        if (Array.isArray(v))
            return "{" + v.map(_lua).join(", ") + "}";
        return "{" + Object.keys(v).map(k => "[" + _lua(k) + "] = " + _lua(v[k])).join(", ") + "}";
    }

    // `over` deep-merged onto a copy of `base` (objects key by key).
    function _merge(base, over) {
        const out = _clone(base) ?? {};
        for (const k of Object.keys(over ?? {})) {
            if (_isObject(over[k]) && _isObject(out[k]))
                out[k] = _merge(out[k], over[k]);
            else
                out[k] = _clone(over[k]);
        }
        return out;
    }

    // Leaves of `next` that differ from `prev`, as a sparse tree.
    function _diff(prev, next) {
        const out = {};
        for (const k of Object.keys(next ?? {})) {
            const a = prev ? prev[k] : undefined;
            const b = next[k];
            if (_isObject(b)) {
                const d = _diff(_isObject(a) ? a : {}, b);
                if (Object.keys(d).length > 0)
                    out[k] = d;
            } else if (_canon(a) !== _canon(b)) {
                out[k] = b;
            }
        }
        return out;
    }

    // ---- Draft ----
    function value(key) {
        const v = _get(draft, key);
        return v !== undefined ? v : _get(defaults, key);
    }
    function isSet(key) {
        return _get(draft, key) !== undefined;
    }
    function set(key, value) {
        // Slider values carry float noise (0.30000000000000004).
        if (typeof value === "number")
            value = Math.round(value * 1000) / 1000;
        // The default value is no change: drop the key, so nothing is stored.
        if (_canon(value) === _canon(_get(defaults, key))) {
            if (isSet(key))
                resetKey(key);
            return;
        }
        const d = _clone(draft) ?? {};
        const parts = key.split(".");
        let t = d;
        for (let i = 0; i < parts.length - 1; i++) {
            if (!_isObject(t[parts[i]]))
                t[parts[i]] = {};
            t = t[parts[i]];
        }
        t[parts[parts.length - 1]] = value;
        draft = d;
        _preview();
    }
    function resetKey(key) {
        const d = _clone(draft) ?? {};
        const parts = key.split(".");
        // Delete the leaf, then every parent it left empty.
        const chain = [d];
        for (let i = 0; i < parts.length - 1 && _isObject(chain[i]); i++)
            chain.push(chain[i][parts[i]]);
        if (chain.length === parts.length && _isObject(chain[chain.length - 1])) {
            delete chain[chain.length - 1][parts[parts.length - 1]];
            for (let i = parts.length - 2; i >= 0; i--)
                if (Object.keys(chain[i + 1]).length === 0)
                    delete chain[i][parts[i]];
        }
        draft = d;
        _preview();
    }

    // ---- Preview ----
    // Effective values Hyprland has now; null = the saved ones (after a
    // load or a Hyprland reload).
    property var _applied: null

    // Debounced: a slider drag sends many values.
    function _preview() {
        previewTimer.restart();
    }
    // Sends the draft's changes now. Before a save too: the diff is taken
    // against the saved values, which the save is about to change.
    function _flush() {
        previewTimer.stop();
        if (Object.keys(defaults).length === 0)
            return; // nothing to fall back to yet
        const next = _merge(defaults, draft);
        const diff = _diff(_applied ?? _merge(defaults, Settings.hyprland), next);
        _applied = next;
        // Game mode keeps animations off; it applies this value when it ends.
        if (GameMode.enabled && diff.animations) {
            delete diff.animations.enabled;
            if (Object.keys(diff.animations).length === 0)
                delete diff.animations;
        }
        if (Object.keys(diff).length > 0)
            _eval('require("lib.settings").preview("hyprland", ' + _lua(diff) + ")");
    }
    Timer {
        id: previewTimer
        interval: 80
        onTriggered: root._flush()
    }

    // ---- Save / revert ----
    property bool _saving: false
    function save() {
        if (previewTimer.running)
            _flush();
        _saving = true;
        Settings.hyprland = _clone(draft) ?? {};
        _saving = false;
        _seen = _clone(Settings.hyprland) ?? {};
    }
    function revert() {
        draft = _clone(Settings.hyprland) ?? {};
        _seen = _clone(draft);
        _preview();
    }

    // What was saved when the draft last looked (SettingsLogic.follow).
    property var _seen: ({})

    // Saved values changed (load, hand edit): follow them; with the settings
    // window open, only where the draft was not edited.
    function _sync() {
        if (_saving)
            return;
        const saved = _clone(Settings.hyprland) ?? {};
        draft = ShellState.settingsOpen ? SettingsLogic.follow(_seen, draft, saved) : saved;
        _seen = _clone(saved);
    }
    Connections {
        target: Settings
        function onHyprlandChanged() {
            root._sync();
        }
        // Hyprland applied the saved file at its start: that is what it has.
        function onLoadedChanged() {
            root._applied = null;
            root._sync();
        }
    }
    Connections {
        target: ShellState
        function onSettingsOpenChanged() {
            if (!ShellState.settingsOpen && root.dirty)
                root.revert();
        }
    }
    // A Hyprland reload re-applies the saved file: re-apply the draft.
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "configreloaded")
                return;
            root._applied = null;
            if (root.dirty)
                root._preview();
        }
    }

    // ---- hyprctl eval queue (in order, one at a time) ----
    property var _queue: []
    function _eval(lua) {
        _queue = _queue.concat([lua]);
        _next();
    }
    function _next() {
        if (evalProc.running || _queue.length === 0)
            return;
        evalProc.lua = _queue[0];
        _queue = _queue.slice(1);
        evalProc.command = ["hyprctl", "eval", evalProc.lua];
        evalProc.running = true;
    }
    Process {
        id: evalProc
        property string lua: ""
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() !== "ok")
                console.warn("WindowSettings: hyprctl eval:", text.trim(), "for", evalProc.lua)
        }
        // runningChanged also fires when hyprctl cannot start (no exited
        // signal then), so the queue never stalls.
        onRunningChanged: if (!running)
            Qt.callLater(root._next)
    }

    // ---- Sources ----
    FileView {
        path: Quickshell.env("HOME") + "/.config/atol/defaults/hyprland.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.defaults = JSON.parse(text());
            } catch (e) {
                console.warn("WindowSettings: bad defaults/hyprland.json:", e);
            }
        }
    }

    IpcHandler {
        target: "windows"
        function get(key: string): string {
            return JSON.stringify(root.value(key) ?? null);
        }
        function set(key: string, json: string): void {
            try {
                root.set(key, JSON.parse(json));
            } catch (e) {
                console.warn("WindowSettings: set", key, "- bad JSON:", json);
            }
        }
        function reset(key: string): void {
            root.resetKey(key);
        }
        function save(): void {
            root.save();
        }
        function revert(): void {
            root.revert();
        }
        function dirty(): bool {
            return root.dirty;
        }
    }
}
