pragma Singleton
import QtQuick

// Records the actions DockMenu asks for.
QtObject {
    property var calls: []
    function entry(item) {
        return item && item.id ? ({}) : null;
    }
    function pin(id) {
        calls.push("pin " + id);
    }
    function unpin(id) {
        calls.push("unpin " + id);
    }
    function launchNew(item) {
        calls.push("new " + (item ? item.key : item));
    }
    function closeAll(item) {
        calls.push("close " + (item ? item.key : item));
    }
}
