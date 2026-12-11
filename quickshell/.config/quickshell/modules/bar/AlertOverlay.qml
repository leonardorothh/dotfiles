import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.components
import qs.config
import qs.services

// The island's alert over a fullscreen window. The bar stays on the Top
// layer, which such a window covers, and moving it to Overlay does not work:
// a covered surface gets no frames, so Qt never commits the new layer. A
// surface mapped straight onto Overlay does show.
PanelWindow {
    id: root

    // The island on this screen is showing an alert.
    property bool active: false
    // Not read back from `screen`: mapping the window changes that property,
    // which looped the `visible` binding.
    required property var target

    screen: target
    visible: active && (Hyprland.monitorFor(target)?.activeWorkspace?.hasFullscreen ?? false)

    anchors.top: true
    margins.top: Appearance.island.gap
    exclusionMode: ExclusionMode.Ignore
    // Room for the notch corners on both sides.
    implicitWidth: view.implicitWidth + shape.ear * 2
    implicitHeight: view.implicitHeight
    color: "transparent"

    // Same namespace as the bar: same blur and no layer animation.
    WlrLayershell.namespace: "atol-bar"
    WlrLayershell.layer: WlrLayer.Overlay

    IslandShape {
        id: shape
        anchors.horizontalCenter: parent.horizontalCenter
        width: view.implicitWidth
        height: view.implicitHeight

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: Alerts.dismiss()
        }
        AlertView {
            id: view
        }
    }
}
