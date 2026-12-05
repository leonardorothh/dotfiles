import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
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
    implicitWidth: view.implicitWidth
    implicitHeight: view.implicitHeight
    color: "transparent"

    // Same namespace as the bar: same blur and no layer animation.
    WlrLayershell.namespace: "rice-bar"
    WlrLayershell.layer: WlrLayer.Overlay

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Colors.alpha(Colors.background, Appearance.island.backgroundOpacity)
        border.width: 1
        border.color: Colors.alpha(Colors.border, 0.6)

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
