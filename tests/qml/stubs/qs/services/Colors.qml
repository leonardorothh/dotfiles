pragma Singleton
import QtQuick

QtObject {
    readonly property color background: "black"
    readonly property color border: "gray"
    readonly property color foreground: "white"
    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }
}
