import QtQuick
import Quickshell
import Quickshell.Io

// One domain file of the settings store,
// ~/.config/rice/settings/<domain>.json, backed by the JsonAdapter given as
// its child (see services/Settings.qml). Edits to the file apply live;
// assignments to the adapter's properties are written back, coalesced so
// code that sets several keys in a row writes once. A missing file is
// created with the adapter's defaults, so the user can see every key.
FileView {
    id: file

    required property string domain
    // Empty until Settings has run the migration and made the folder.
    property string dir: ""
    // True once the file has been read, or created because it was missing.
    property bool done: false

    path: dir === "" ? "" : dir + "/" + domain + ".json"
    watchChanges: true
    // Keep the file readable when edited by hand.
    atomicWrites: true
    printErrors: false

    function _write() {
        writeAdapter();
    }

    onFileChanged: reload()
    onLoaded: done = true
    // Coalesce: one write per key let the watcher reload an intermediate
    // file over the keys set after it.
    onAdapterUpdated: Qt.callLater(_write)
    onLoadFailed: error => {
        if (error === FileViewError.FileNotFound)
            writeAdapter();
        else
            console.warn("Settings: cannot read", path, "-", FileViewError.toString(error));
        done = true;
    }
}
