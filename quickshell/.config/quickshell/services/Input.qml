pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "KeyboardLogic.js" as Keyboard
import "SettingsLogic.js" as SettingsLogic

// Keyboard, pointer, touchpad and global shortcuts (Settings > Keyboard &
// Mouse), with a live preview like `Look`.
//
// Saved values: Settings.input (sparse: only changed keys) and
// Settings.shortcuts {overrides, custom}. Hyprland applies them at start
// (hypr lua/config/settings.lua). This service holds a draft that Hyprland
// follows at once through `hyprctl eval` calls into hypr lua/lib/input.lua
// and lua/lib/binds.lua (same Lua state as the config). save() writes the
// draft; revert() (or closing the settings window) goes back.
//
// Base values come from ~/.config/atol/defaults/input.json (versioned,
// stow package atol; keys the page does not show, such as extraOptions,
// followMouseMode and devices, pass through untouched) and the bind
// catalog from ~/.cache/atol/binds.json, written by Hyprland on load.
//
// qs ipc call input get <key> | set <key> <json> | layouts "br us:intl" | reset <key> | save | revert | dirty | cancelCapture
// qs ipc call shortcuts list | set <id> <keys> | disable <id> | enable <id> <bool> | reset <id> | add <name> <keys> <command> | remove <id>
Singleton {
    id: root

    // ---- Sources ----
    property var defaults: ({})
    property var catalog: []
    property var layoutsAvailable: []   // [{layout, variant, description}]
    property bool hasTouchpad: false
    property var touchpadNames: []
    // Turned off by the touchpad keys (XF86TouchpadToggle/On/Off). Not
    // saved: a new session starts with the touchpad on.
    property bool touchpadOff: false

    // ---- Draft ----
    property var draftInput: ({})
    property var draftOverrides: []
    property var draftCustom: []

    readonly property bool dirty: _canon(draftInput) !== _canon(Settings.input) || _canon(draftOverrides) !== _canon(Settings.shortcuts.overrides) || _canon(draftCustom) !== _canon(Settings.shortcuts.custom)

    // The 3-finger swipe cannot change live: saving it reloads Hyprland.
    readonly property bool needsReload: _get(draftInput, "touchpad.swipeWorkspaces") !== _get(Settings.input, "touchpad.swipeWorkspaces")

    // Shortcut catalog with the draft applied, base binds first in catalog
    // order, then custom ones: [{id, name, category, keys, defaultKeys,
    // action, editable, disabled, custom, group, conflict}].
    readonly property var shortcuts: _merge(catalog, draftOverrides, draftCustom)

    property bool capturing: false
    signal captureCancelled

    // ---- Helpers ----
    function _clone(v) {
        return v === undefined ? undefined : JSON.parse(JSON.stringify(v));
    }

    // JSON with sorted keys, so equal objects compare equal.
    function _canon(v) {
        if (v === undefined || v === null)
            return "null";
        // Lists read from a JsonAdapter (Settings.shortcuts) are not JS
        // arrays: without this they compare as {"0": ...} objects.
        if (typeof v === "object" && !Array.isArray(v) && typeof v.length === "number")
            v = Array.prototype.slice.call(v);
        if (Array.isArray(v))
            return "[" + v.map(_canon).join(",") + "]";
        if (typeof v === "object")
            return "{" + Object.keys(v).sort().filter(k => v[k] !== undefined).map(k => JSON.stringify(k) + ":" + _canon(v[k])).join(",") + "}";
        return JSON.stringify(v);
    }

    function _get(obj, key) {
        let v = obj;
        for (const p of key.split(".")) {
            if (v === null || typeof v !== "object")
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

    // Same rule as hypr lua/lib/binds.lua normalize(); the key is compared
    // case-insensitively by conflict checks.
    readonly property var _modOrder: ["SUPER", "CTRL", "ALT", "SHIFT"]
    readonly property var _modAlias: ({
            SUPER: "SUPER",
            WIN: "SUPER",
            LOGO: "SUPER",
            MOD4: "SUPER",
            CTRL: "CTRL",
            CONTROL: "CTRL",
            ALT: "ALT",
            MOD1: "ALT",
            SHIFT: "SHIFT"
        })
    function normalize(keys) {
        const mods = {};
        let key = "";
        for (const raw of String(keys ?? "").split("+")) {
            const part = raw.trim();
            const mod = _modAlias[part.toUpperCase()];
            if (mod)
                mods[mod] = true;
            else if (part)
                key = part;
        }
        const out = _modOrder.filter(m => mods[m]);
        if (key)
            out.push(key);
        return out.join(" + ");
    }
    function _norm(keys) {
        const n = normalize(keys);
        const i = n.lastIndexOf(" + ");
        return i < 0 ? n.toLowerCase() : n.slice(0, i + 3) + n.slice(i + 3).toLowerCase();
    }

    // ---- Input ----
    function value(key) {
        const v = _get(draftInput, key);
        return v !== undefined ? v : _get(defaults, key);
    }
    function isSet(key) {
        return _get(draftInput, key) !== undefined;
    }
    function set(key, value) {
        // Slider values carry float noise (0.30000000000000004).
        if (typeof value === "number")
            value = Math.round(value * 1000) / 1000;
        // Setting the hand-written value back is no change: drop the key, so
        // nothing is stored (and the swipe toggled back on needs no reload).
        if (_canon(value) === _canon(_get(defaults, key))) {
            if (isSet(key))
                resetKey(key);
            return;
        }
        const d = _clone(draftInput) ?? {};
        const parts = key.split(".");
        let t = d;
        for (let i = 0; i < parts.length - 1; i++) {
            if (typeof t[parts[i]] !== "object" || t[parts[i]] === null)
                t[parts[i]] = {};
            t = t[parts[i]];
        }
        t[parts[parts.length - 1]] = value;
        draftInput = d;
        _applyInput();
    }
    function resetKey(key) {
        const d = _clone(draftInput) ?? {};
        const parts = key.split(".");
        let t = d;
        for (let i = 0; i < parts.length - 1 && t; i++)
            t = t[parts[i]];
        if (t)
            delete t[parts[parts.length - 1]];
        if (d.touchpad && Object.keys(d.touchpad).length === 0)
            delete d.touchpad;
        draftInput = d;
        _applyInput();
    }

    // Full effective values (defaults + sparse), so a removed key goes back.
    function _effectiveInput(sparse) {
        const e = _clone(defaults) ?? {};
        const d = sparse ?? {};
        for (const k of Object.keys(d)) {
            if (k === "touchpad" && typeof d.touchpad === "object")
                e.touchpad = Object.assign({}, e.touchpad ?? {}, d.touchpad);
            else
                e[k] = d[k];
        }
        return e;
    }
    // Debounced: a slider drag sends many values.
    function _applyInput() {
        inputTimer.restart();
    }
    // Effective input values Hyprland has now; null = the saved ones (after
    // a load or a Hyprland reload).
    property var _appliedInput: null

    // Keys of `next` that differ from `prev`, sparse. Caps Lock and the
    // layout switch share kb_options: both go when one changed. Only changed
    // keys are sent, so a slider drag does not re-send kb_layout (that resets
    // the active layout).
    function _inputDiff(prev, next) {
        const out = {};
        for (const k of Object.keys(next)) {
            if (k === "touchpad")
                continue;
            if (_canon(next[k]) !== _canon(prev[k]))
                out[k] = next[k];
        }
        if (out.capsLock !== undefined || out.switchKeys !== undefined) {
            out.capsLock = next.capsLock;
            out.switchKeys = next.switchKeys;
        }
        const tp = {}, pt = prev.touchpad ?? {}, nt = next.touchpad ?? {};
        for (const k of Object.keys(nt))
            if (_canon(nt[k]) !== _canon(pt[k]))
                tp[k] = nt[k];
        if (Object.keys(tp).length > 0)
            out.touchpad = tp;
        return out;
    }

    Timer {
        id: inputTimer
        interval: 80
        onTriggered: {
            if (Object.keys(root.defaults).length === 0)
                return; // nothing to fall back to yet
            const next = root._effectiveInput(root.draftInput);
            const diff = root._inputDiff(root._appliedInput ?? root._effectiveInput(Settings.input), next);
            root._appliedInput = next;
            if (Object.keys(diff).length === 0)
                return;
            // Hyprland rebuilds the keymap on any keyboard option and drops
            // back to the first layout: put the active one back, unless the
            // layouts themselves changed.
            const kb = ["repeatRate", "repeatDelay", "numlock", "capsLock", "switchKeys"].some(k => diff[k] !== undefined) && diff.layouts === undefined;
            if (kb)
                root._run(["hyprctl", "devices", "-j"], out => {
                    try {
                        const main = JSON.parse(out).keyboards.find(k => k.main);
                        root._layoutIndex = main ? main.active_layout_index : -1;
                    } catch (e) {
                        root._layoutIndex = -1;
                    }
                });
            root._eval('require("lib.input").apply_input(' + root._lua(diff) + ")");
            if (kb)
                root._run(() => root._layoutIndex > 0 ? ["hyprctl", "switchxkblayout", "all", String(root._layoutIndex)] : null);
        }
    }

    // ---- Layout switching ----
    // The first layout of the list is the one in use, so switching rotates the
    // list: Settings shows it and it survives reloads and restarts. The island
    // shows the new name, or that there is only one.
    property string layoutName: ""
    property bool layoutAlone: false
    signal layoutSwitched

    function nextLayout() {
        if (!Settings.loaded || Object.keys(defaults).length === 0)
            return;
        const saved = _effectiveInput(Settings.input);
        const shown = value("layouts") ?? [];
        if (shown.length === 0)
            return;
        layoutAlone = shown.length < 2;
        const next = Keyboard.rotate(shown);
        layoutName = Keyboard.label(next[0], layoutsAvailable);
        if (!layoutAlone) {
            _appliedInput = _appliedInput ?? saved;
            // An unsaved edit of the list stays a draft.
            if (_canon(shown) === _canon(saved.layouts)) {
                const input = _clone(Settings.input) ?? {};
                if (_canon(next) === _canon(defaults.layouts))
                    delete input.layouts;
                else
                    input.layouts = next;
                _saving = true;
                Settings.input = input;
                _saving = false;
            }
            set("layouts", next);
        }
        layoutSwitched();
    }

    // ---- Shortcuts ----
    function _merge(cat, overrides, custom) {
        const ov = {};
        for (const o of overrides ?? [])
            if (o && o.id)
                ov[o.id] = o;
        const list = [];
        for (const e of cat ?? []) {
            const o = ov[e.id];
            const disabled = !!(o && o.disabled);
            list.push({
                id: e.id,
                name: e.name,
                category: e.category,
                keys: disabled ? "" : (o && o.keys) ? o.keys : e.keys,
                defaultKeys: e.keys,
                action: e.action,
                editable: e.editable,
                disabled: disabled,
                changed: !!o,
                custom: false,
                group: !!e.members,
                members: e.members ?? [],
                conflict: false
            });
        }
        for (const c of custom ?? [])
            list.push({
                id: c.id,
                name: c.name,
                category: "Custom",
                keys: c.disabled ? "" : c.keys,
                defaultKeys: c.keys,
                action: _describe(c.action),
                editable: true,
                disabled: !!c.disabled,
                changed: false,
                custom: true,
                group: false,
                members: [],
                conflict: false,
                customAction: c.action
            });
        const count = {};
        for (const s of list)
            for (const k of _activeKeys(s))
                count[k] = (count[k] ?? 0) + 1;
        for (const s of list)
            s.conflict = _activeKeys(s).some(k => count[k] > 1);
        return list;
    }
    function _activeKeys(s) {
        if (s.disabled)
            return [];
        return (s.group ? s.members : [s.keys]).filter(k => k).map(_norm);
    }
    function _describe(a) {
        if (!a)
            return "";
        if (a.type === "exec")
            return a.command;
        if (a.type === "shell")
            return ["qs ipc call", a.target, a.fn].concat(a.args ?? []).join(" ");
        if (a.type === "window")
            return a.action + (a.arg !== undefined && a.arg !== "" ? " " + a.arg : "");
        return "";
    }

    function shortcut(id) {
        return shortcuts.find(s => s.id === id) ?? null;
    }

    // The active bind that already uses `keys`, other than exceptId:
    // {id, name, fixed} or null.
    function conflictFor(keys, exceptId) {
        const n = _norm(keys);
        if (!n)
            return null;
        for (const s of shortcuts)
            if (s.id !== exceptId && _activeKeys(s).includes(n))
                return {
                    id: s.id,
                    name: s.name,
                    // Cannot be disabled from the window (read-only or a
                    // workspace group): Replace is not offered.
                    fixed: !s.custom && (!s.editable || s.group)
                };
        return null;
    }

    function _setOverride(id, o) {
        const list = (draftOverrides ?? []).filter(x => x.id !== id);
        if (o)
            list.push(o);
        draftOverrides = list;
        _applyShortcuts();
    }
    function setKeys(id, keys) {
        keys = normalize(keys);
        const c = (draftCustom ?? []).find(x => x.id === id);
        if (c) {
            updateCustom(id, c.name, keys, c.action);
            return true;
        }
        const e = (catalog ?? []).find(x => x.id === id);
        if (!e || !e.editable || e.members || !keys)
            return false;
        _setOverride(id, _norm(keys) === _norm(e.keys) ? null : {
            id: id,
            keys: keys
        });
        return true;
    }
    function disable(id) {
        const e = (catalog ?? []).find(x => x.id === id);
        if (!e || !e.editable || e.members)
            return false;
        _setOverride(id, {
            id: id,
            disabled: true
        });
        return true;
    }
    function resetShortcut(id) {
        _setOverride(id, null);
    }
    function addCustom(name, keys, action) {
        const id = "custom." + Date.now().toString(36);
        draftCustom = (draftCustom ?? []).concat([
            {
                id: id,
                name: name,
                keys: normalize(keys),
                action: action
            }
        ]);
        _applyShortcuts();
        return id;
    }
    function updateCustom(id, name, keys, action) {
        draftCustom = (draftCustom ?? []).map(c => c.id === id ? {
                id: id,
                name: name,
                keys: normalize(keys),
                action: action
            } : c);
        _applyShortcuts();
    }
    // A custom bind turned off keeps its keys and action (Replace turns the
    // other bind off instead of deleting it).
    function setCustomEnabled(id, on) {
        draftCustom = (draftCustom ?? []).map(c => {
            if (c.id !== id)
                return c;
            const n = _clone(c);
            if (on)
                delete n.disabled;
            else
                n.disabled = true;
            return n;
        });
        _applyShortcuts();
    }
    // Turns a bind off whichever kind it is.
    function turnOff(id) {
        if ((draftCustom ?? []).some(c => c.id === id)) {
            setCustomEnabled(id, false);
            return true;
        }
        return disable(id);
    }
    function removeCustom(id) {
        draftCustom = (draftCustom ?? []).filter(c => c.id !== id);
        _applyShortcuts();
    }

    // What Hyprland has bound right now, as {overrides, custom}: the saved
    // state after a load or reload, then the last draft applied.
    property var _applied: ({
            overrides: [],
            custom: []
        })

    // Brings Hyprland from _applied to the draft: first every changed bind
    // is unbound, then the new keys are bound, so a swap (Replace) never
    // unbinds the bind it just made.
    function _applyShortcuts() {
        const byId = list => {
            const m = {};
            for (const x of list ?? [])
                if (x && x.id)
                    m[x.id] = x;
            return m;
        };
        const oldO = byId(_applied.overrides), newO = byId(draftOverrides);
        const oldC = byId(_applied.custom), newC = byId(draftCustom);
        const off = [], on = [];
        for (const id of new Set(Object.keys(oldO).concat(Object.keys(newO)))) {
            if (_canon(oldO[id]) === _canon(newO[id]))
                continue;
            off.push("B.disable(" + _lua(id) + ")");
            const o = newO[id];
            if (!o)
                on.push("B.restore(" + _lua(id) + ")");
            else if (!o.disabled)
                on.push("B.rebind(" + _lua(id) + ", " + _lua(o.keys) + ")");
        }
        for (const id of new Set(Object.keys(oldC).concat(Object.keys(newC)))) {
            if (_canon(oldC[id]) === _canon(newC[id]))
                continue;
            off.push("B.custom_unbind(" + _lua(id) + ")");
            if (newC[id] && !newC[id].disabled)
                on.push("B.custom_bind(" + _lua(newC[id]) + ")");
        }
        _applied = {
            overrides: _clone(draftOverrides) ?? [],
            custom: _clone(draftCustom) ?? []
        };
        if (off.length + on.length > 0)
            _eval('local B = require("lib.binds"); ' + off.concat(on).join("; "));
    }

    // ---- Save / revert ----
    // Each assignment below fires _sync(); the guard keeps it from
    // resetting the draft before the next key is written.
    property bool _saving: false
    function save() {
        const reload = needsReload;
        const input = _clone(draftInput) ?? {};
        const overrides = _clone(draftOverrides) ?? [];
        const custom = _clone(draftCustom) ?? [];
        _saving = true;
        Settings.input = input;
        Settings.shortcuts.overrides = overrides;
        Settings.shortcuts.custom = custom;
        _saving = false;
        _remember();
        if (reload)
            reloadTimer.restart();
    }
    function revert() {
        draftInput = _clone(Settings.input) ?? {};
        draftOverrides = _clone(Settings.shortcuts.overrides) ?? [];
        draftCustom = _clone(Settings.shortcuts.custom) ?? [];
        _remember();
        _applyInput();
        _applyShortcuts();
    }

    // What was saved when the draft last looked (SettingsLogic.follow).
    property var _seen: ({
            input: {},
            overrides: [],
            custom: []
        })
    function _remember() {
        _seen = {
            input: _clone(Settings.input) ?? {},
            overrides: _clone(Settings.shortcuts.overrides) ?? [],
            custom: _clone(Settings.shortcuts.custom) ?? []
        };
    }

    // Settings.json is written with Qt.callLater; reload after it landed.
    Timer {
        id: reloadTimer
        interval: 400
        onTriggered: Quickshell.execDetached(["hyprctl", "reload"])
    }

    // Saved values changed (load, hand edit): follow them; with the settings
    // window open, only where the draft was not edited.
    function _sync() {
        if (_saving)
            return;
        const take = (seen, draft, saved) => ShellState.settingsOpen ? SettingsLogic.follow(seen, draft, saved) : (_clone(saved) ?? draft);
        draftInput = take(_seen.input, draftInput, Settings.input);
        draftOverrides = take(_seen.overrides, draftOverrides, Settings.shortcuts.overrides);
        draftCustom = take(_seen.custom, draftCustom, Settings.shortcuts.custom);
        _remember();
    }
    Connections {
        target: Settings
        function onInputChanged() {
            root._sync();
        }
        // Hyprland applied the saved settings at its start: that is what is bound
        // now. Taken here, not at creation (Settings is still empty then).
        function onLoadedChanged() {
            root._appliedSaved();
        }
    }
    Connections {
        target: Settings.shortcuts
        function onOverridesChanged() {
            root._sync();
        }
        function onCustomChanged() {
            root._sync();
        }
    }
    Connections {
        target: ShellState
        function onSettingsOpenChanged() {
            if (!ShellState.settingsOpen) {
                if (root.capturing)
                    root.endCapture();
                if (root.dirty)
                    root.revert();
            }
        }
    }

    // A Hyprland reload (hand edit, matugen post_hook, save of the swipe)
    // re-applies the saved state and drops capture: re-apply the draft.
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "configreloaded")
                return;
            if (root.capturing) {
                captureTimeout.stop();
                root.capturing = false;
                root.captureCancelled();
            }
            root._appliedSaved();
            if (root.dirty) {
                root._applyInput();
                root._applyShortcuts();
            }
            devices.running = true;
        }
    }

    // ---- Key capture ----
    // Hyprland goes to an empty submap so bound combos reach the window.
    // Esc in that submap leaves it even without the shell.
    function beginCapture() {
        _eval('require("lib.binds").begin_capture()');
        capturing = true;
        captureTimeout.restart();
    }
    function endCapture() {
        captureTimeout.stop();
        capturing = false;
        _eval('require("lib.binds").end_capture()');
    }
    Timer {
        id: captureTimeout
        interval: 15000
        onTriggered: {
            root.endCapture();
            root.captureCancelled();
        }
    }

    // ---- hyprctl queue (in order, one at a time) ----
    // Items: {argv (array, or a function returning one or null to skip),
    // onOut(text)}.
    property var _queue: []
    property var _current: null
    property int _layoutIndex: -1
    function _run(argv, onOut) {
        _queue = _queue.concat([
            {
                argv: argv,
                onOut: onOut
            }
        ]);
        _next();
    }
    function _eval(lua) {
        _run(["hyprctl", "eval", lua], text => {
            if (text.trim() !== "ok")
                console.warn("Input: hyprctl eval:", text.trim(), "for", lua);
        });
    }
    function _next() {
        while (!evalProc.running && _queue.length > 0) {
            const item = _queue[0];
            _queue = _queue.slice(1);
            const argv = typeof item.argv === "function" ? item.argv() : item.argv;
            if (!argv)
                continue;
            _current = item;
            evalProc.command = argv;
            evalProc.running = true;
        }
    }
    Process {
        id: evalProc
        stdout: StdioCollector {
            onStreamFinished: {
                const item = root._current;
                if (item && item.onOut)
                    item.onOut(text);
            }
        }
        // runningChanged also fires when hyprctl cannot start (no exited
        // signal then), so the queue never stalls.
        onRunningChanged: if (!running)
            Qt.callLater(root._next)
    }

    // ---- Sources ----
    FileView {
        path: Quickshell.env("HOME") + "/.config/atol/defaults/input.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.defaults = JSON.parse(text());
            } catch (e) {
                console.warn("Input: bad defaults/input.json:", e);
            }
        }
    }
    FileView {
        path: Quickshell.env("HOME") + "/.cache/atol/binds.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.catalog = JSON.parse(text());
            } catch (e) {
                console.warn("Input: bad binds.json:", e);
            }
        }
    }
    FileView {
        path: "/usr/share/X11/xkb/rules/evdev.lst"
        onLoaded: {
            const out = [];
            let section = "";
            for (const line of text().split("\n")) {
                if (line.startsWith("! ")) {
                    section = line.slice(2).trim();
                    continue;
                }
                const m = line.match(/^\s+(\S+)\s+(.*)$/);
                if (!m)
                    continue;
                if (section === "layout")
                    out.push({
                        layout: m[1],
                        variant: "",
                        description: m[2].trim()
                    });
                else if (section === "variant") {
                    const v = m[2].match(/^(\S+):\s*(.*)$/);
                    if (v)
                        out.push({
                            layout: v[1],
                            variant: m[1],
                            description: v[2].trim()
                        });
                }
            }
            out.sort((a, b) => a.description.localeCompare(b.description));
            root.layoutsAvailable = out;
        }
    }
    Process {
        id: devices
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.touchpadNames = (JSON.parse(text).mice ?? []).map(m => m.name).filter(n => /touchpad/i.test(n));
                    root.hasTouchpad = root.touchpadNames.length > 0;
                } catch (e) {}
            }
        }
    }

    // on: true, false, or undefined to toggle.
    function setTouchpad(on) {
        if (touchpadNames.length === 0)
            return;
        touchpadOff = on === undefined ? !touchpadOff : !on;
        // JSON string literals are valid Lua strings for these ASCII names.
        const lua = touchpadNames.map(n => "hl.device({ name = " + JSON.stringify(n) + ", enabled = " + !touchpadOff + " })").join("; ");
        Quickshell.execDetached(["hyprctl", "eval", lua]);
        // mouse-off / mouse
        OsdMessage.show(touchpadOff ? "\u{f037e}" : "\u{f037d}", touchpadOff ? I18n.tr("Touchpad off") : I18n.tr("Touchpad on"));
    }

    function _appliedSaved() {
        _applied = {
            overrides: _clone(Settings.shortcuts.overrides) ?? [],
            custom: _clone(Settings.shortcuts.custom) ?? []
        };
        _appliedInput = null;
    }

    Component.onCompleted: {
        _sync();
        if (Settings.loaded)
            _appliedSaved();
        // A shell that died mid-capture must not leave the keyboard there.
        _eval('require("lib.binds").end_capture()');
        devices.running = true;
    }

    // ---- IPC ----
    IpcHandler {
        target: "input"
        function get(key: string): string {
            return JSON.stringify(root.value(key) ?? null);
        }
        function set(key: string, value: string): string {
            let v;
            try {
                v = JSON.parse(value);
            } catch (e) {
                v = value;
            }
            root.set(key, v);
            return JSON.stringify(root.value(key));
        }
        // "br us:intl" (qs ipc splits arguments on commas, so no JSON lists).
        function layouts(spec: string): string {
            root.set("layouts", spec.trim().split(/\s+/).filter(x => x).map(x => ({
                        layout: x.split(":")[0],
                        variant: x.split(":")[1] ?? ""
                    })));
            return JSON.stringify(root.value("layouts"));
        }
        function reset(key: string): string {
            root.resetKey(key);
            return JSON.stringify(root.value(key) ?? null);
        }
        function save(): void {
            root.save();
        }
        function nextLayout(): void {
            root.nextLayout();
        }
        // touchpad on | off | toggle
        function touchpad(state: string): void {
            root.setTouchpad(state === "on" ? true : (state === "off" ? false : undefined));
        }
        function revert(): void {
            root.revert();
        }
        function dirty(): bool {
            return root.dirty;
        }
        function capture(on: bool): void {
            if (on)
                root.beginCapture();
            else
                root.endCapture();
        }
        function cancelCapture(): void {
            if (root.capturing) {
                captureTimeout.stop();
                root.capturing = false;
                root.captureCancelled();
            }
        }
    }
    IpcHandler {
        target: "shortcuts"
        function list(): string {
            return JSON.stringify(root.shortcuts);
        }
        function set(id: string, keys: string): bool {
            return root.setKeys(id, keys);
        }
        function disable(id: string): bool {
            return root.disable(id);
        }
        function reset(id: string): void {
            root.resetShortcut(id);
        }
        function add(name: string, keys: string, command: string): string {
            return root.addCustom(name, keys, {
                type: "exec",
                command: command
            });
        }
        function remove(id: string): void {
            root.removeCustom(id);
        }
        // Off, or back on with its own keys (no conflict check: the
        // settings page asks first).
        function enable(id: string, on: bool): bool {
            if (!on)
                return root.turnOff(id);
            if ((root.draftCustom ?? []).some(c => c.id === id))
                root.setCustomEnabled(id, true);
            else
                root.resetShortcut(id);
            return true;
        }
        function conflict(keys: string, exceptId: string): string {
            return JSON.stringify(root.conflictFor(keys, exceptId));
        }
    }
}
