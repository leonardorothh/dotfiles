import QtQuick
import QtQuick.Effects
import Quickshell
import qs.services

// Monochrome SVG icon from `assets/icons/<name>.svg`, tinted with `color`.
// The SVGs are drawn white so colorization maps them to any theme color.
Item {
    id: root

    property string name
    property color color: Colors.foreground
    property int size: 20

    implicitWidth: size
    implicitHeight: size

    Image {
        id: svg
        anchors.fill: parent
        source: root.name ? Quickshell.shellPath("assets/icons/" + root.name + ".svg") : ""
        sourceSize.width: root.size * 2
        sourceSize.height: root.size * 2
        smooth: true
        visible: false
    }

    MultiEffect {
        anchors.fill: parent
        source: svg
        colorization: 1
        colorizationColor: root.color

        Behavior on colorizationColor {
            ColorAnimation {
                duration: 150
            }
        }
    }
}
