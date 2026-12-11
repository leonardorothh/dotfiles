import QtQuick
import Quickshell
import Quickshell.Wayland

// An invisible full screen surface that reports clicks, used to close the
// control center. `hole` (screen coordinates) is left to the surface below:
// the island, whatever order the two were mapped in.
PanelWindow {
    id: root

    required property var modelData
    property rect hole: Qt.rect(0, 0, 0, 0)

    signal clicked

    screen: modelData
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "atol-catcher"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {
        width: root.width
        height: root.height

        Region {
            x: root.hole.x
            y: root.hole.y
            width: root.hole.width
            height: root.hole.height
            intersection: Intersection.Subtract
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: root.clicked()
    }
}
