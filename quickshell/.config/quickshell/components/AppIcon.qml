import QtQuick
import Quickshell.Widgets
import qs.config
import qs.services

// Icon for a notification or app: the image if the name resolves, otherwise
// a fallback glyph from the icon font on a tinted circle.
Item {
    id: root

    property string source: ""                // name, path or URL
    property string fallback: "\u{f009a}"     // bell
    property int size: 24

    implicitWidth: size
    implicitHeight: size

    readonly property string resolved: Notifs.iconSource(source)

    IconImage {
        id: image
        anchors.fill: parent
        source: root.resolved
        asynchronous: true
        visible: root.resolved !== "" && status === Image.Ready
    }

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: Colors.alpha(Colors.primary, 0.18)
        visible: !image.visible

        Icon {
            anchors.centerIn: parent
            icon: root.fallback
            color: Colors.primary
            font.pixelSize: Math.round(root.size * 0.6)
        }
    }
}
