import QtQuick
import Quickshell
import Quickshell.Io
import "SettingsLogic.js" as Logic

// One domain of the settings store (see services/Settings.qml). Declare its
// keys as typed properties with no values:
//
//     SettingsDomain { domain: "idle"; property int lockMinutes }
//
// The values come from ~/.config/atol/defaults/<domain>.json (versioned,
// stow package atol), merged with ~/.config/atol/settings/<domain>.json
// (the user's changes). Both files are watched, so editing either one
// changes the running shell. Assigning a property writes the user file
// with only the keys that differ from their default; keys the defaults do
// not know are kept, and a user file that does not parse is never written.
// A nested group is a QtObject property and merges key by key; a `var`
// (list, free map) is taken and written whole. Every declared key needs a
// value in the defaults file.
Scope {
    id: root

    required property string domain
    // Empty until Settings has run the migrations and made the folder.
    property string dir: ""
    property string defaultsDir: Quickshell.env("HOME") + "/.config/atol/defaults"
    // True once the user file has been read (or found missing or broken).
    property bool done: false
    // The parsed defaults file.
    property var defaults: ({})

    // Last user object read or written, and its text.
    property var _user: ({})
    property string _text: ""
    property bool _exists: false
    // The user file does not parse: keep the values, write nothing.
    property bool _broken: false
    // Nested groups, in SettingsLogic's form; found once, from the first
    // defaults read.
    property var _groups: ({})
    property bool _hooked: false
    property bool _applying: false

    function _warn(path, message) {
        console.warn("Settings: " + domain + "." + path + ": " + message);
    }

    function _isGroup(value, def) {
        return Logic.isObject(def) && value !== null && typeof value === "object" && typeof value.objectName === "string";
    }

    // Connects each key's change signal to the writer; returns the groups.
    function _hook(obj, defaults, prefix) {
        const groups = {};
        for (const k of Object.keys(defaults)) {
            const path = prefix ? prefix + "." + k : k;
            if (!(k in obj)) {
                _warn(path, "in the defaults file but not declared, ignored");
                continue;
            }
            if (_isGroup(obj[k], defaults[k]))
                groups[k] = _hook(obj[k], defaults[k], path);
            else
                obj[k + "Changed"].connect(root._changed);
        }
        return groups;
    }

    function _assign(obj, values, groups, prefix) {
        for (const k of Object.keys(values)) {
            if (!(k in obj))
                continue;
            const path = prefix ? prefix + "." + k : k;
            if (Object.prototype.hasOwnProperty.call(groups, k)) {
                _assign(obj[k], values[k], groups[k], path);
                continue;
            }
            if (Logic.equal(_plain(obj[k]), values[k]))
                continue;
            try {
                obj[k] = values[k];
            } catch (e) {
                _warn(path, String(e));
            }
        }
    }

    // A deep copy free of QML wrappers (lists and maps held in a `var`).
    function _plain(v) {
        return v !== null && typeof v === "object" ? JSON.parse(JSON.stringify(v)) : v;
    }

    function _collect(obj, defaults, groups) {
        const out = {};
        for (const k of Object.keys(defaults)) {
            if (!(k in obj))
                continue;
            out[k] = Object.prototype.hasOwnProperty.call(groups, k) ? _collect(obj[k], defaults[k], groups[k]) : _plain(obj[k]);
        }
        return out;
    }

    function _apply() {
        _applying = true;
        _assign(root, Logic.effective(defaults, _user, _groups, _warn, ""), _groups, "");
        _applying = false;
    }

    function _changed() {
        if (!_applying)
            Qt.callLater(root._write);
    }

    function _write() {
        if (!done || dir === "")
            return;
        if (_broken) {
            console.warn("Settings: " + domain + ".json does not parse; the change is not saved");
            return;
        }
        const s = Logic.sparse(_collect(root, defaults, _groups), defaults, _user, _groups);
        const t = Logic.text(s);
        if (t === _text || (!_exists && Object.keys(s).length === 0))
            return;
        _user = s;
        _text = t;
        _exists = true;
        userFile.setText(t);
    }

    function _readDefaults(text) {
        let v;
        try {
            v = JSON.parse(text);
        } catch (e) {
            console.warn("Settings: bad defaults/" + domain + ".json:", e);
            return;
        }
        if (!Logic.isObject(v)) {
            console.warn("Settings: defaults/" + domain + ".json is not a JSON object");
            return;
        }
        defaults = v;
        if (!_hooked) {
            _groups = _hook(root, v, "");
            _hooked = true;
        }
        _apply();
    }

    function _readUser(text) {
        let v;
        try {
            v = JSON.parse(text || "{}");
        } catch (e) {
            v = undefined;
        }
        _exists = true;
        if (!Logic.isObject(v)) {
            console.warn("Settings: " + userFile.path + " is not a JSON object; it is left as is and not written");
            _broken = true;
            done = true;
            return;
        }
        _broken = false;
        _user = v;
        _text = Logic.text(v);
        _apply();
        done = true;
    }

    // Read at creation, so the values are there before anything binds them.
    FileView {
        id: defaultsFile
        path: root.defaultsDir + "/" + root.domain + ".json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root._readDefaults(text())
        onLoadFailed: error => console.warn("Settings: cannot read", path, "-", FileViewError.toString(error), "(is the atol package stowed?)")
    }

    FileView {
        id: userFile
        path: root.dir === "" ? "" : root.dir + "/" + root.domain + ".json"
        watchChanges: true
        // Keep the file whole for anyone reading it while it is written.
        atomicWrites: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root._readUser(text())
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) {
                root._exists = false;
                root._broken = false;
                root._user = {};
                root._text = "";
                root._apply();
            } else {
                console.warn("Settings: cannot read", path, "-", FileViewError.toString(error));
            }
            root.done = true;
        }
    }

    Component.onCompleted: {
        if (!_hooked) {
            const t = defaultsFile.text();
            if (t !== "")
                _readDefaults(t);
        }
    }
}
