import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.components
import qs.config
import qs.services

// The island's notification popup over a fullscreen window, for the same
// reason as AlertOverlay: the bar's layer is covered by that window.
PanelWindow {
    id: root

    // The island on this screen is showing a popup that may cover fullscreen.
    property bool active: false
    property var notification: null
    // Not read back from `screen`: mapping the window changes that property,
    // which looped the `visible` binding.
    required property var target

    signal dismissed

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
    WlrLayershell.namespace: "rice-bar"
    WlrLayershell.layer: WlrLayer.Overlay

    IslandShape {
        id: shape
        anchors.horizontalCenter: parent.horizontalCenter
        width: view.implicitWidth
        height: view.implicitHeight

        // The expanded island would open behind the window: only dismiss.
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.dismissed()
        }
        NotificationEventView {
            id: view
            notification: root.notification
        }
    }
}
