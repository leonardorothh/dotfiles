import QtQuick
import Quickshell.Io

// One sparse domain file of the settings store,
// ~/.config/rice/settings/<domain>.json, as plain JSON (no adapter): it
// holds only what the user changed; the rest comes from
// ~/.config/rice/defaults/<domain>.json. `read(value)` fires with the
// parsed object on load and on every outside edit; write(value) stores
// one, skipping a write that only echoes the file. A missing file is not
// created.
FileView {
    id: file

    required property string domain
    // Empty until Settings has run the migration and made the folder.
    property string dir: ""
    // True once the file has been read (or found missing or broken).
    property bool done: false

    signal read(var value)

    // Last text read from or written to the file.
    property string _text: ""

    function write(value) {
        if (!done)
            return;
        const t = JSON.stringify(value ?? {}, null, 4) + "\n";
        if (t === _text)
            return;
        _text = t;
        setText(t);
    }

    path: dir === "" ? "" : dir + "/" + domain + ".json"
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
        let v = {};
        try {
            v = JSON.parse(text() || "{}");
        } catch (e) {
            console.warn("Settings: bad " + domain + ".json:", e);
            done = true;
            return;
        }
        if (typeof v !== "object" || v === null || Array.isArray(v))
            v = {};
        _text = JSON.stringify(v, null, 4) + "\n";
        done = true;
        read(v);
    }
    onLoadFailed: error => {
        if (error !== FileViewError.FileNotFound)
            console.warn("Settings: cannot read " + domain + ".json -", FileViewError.toString(error));
        done = true;
    }
}
