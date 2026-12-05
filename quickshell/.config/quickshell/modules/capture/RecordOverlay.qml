import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.services

// The recording indicator over a fullscreen window, which covers the bar: a
// recording is never running unseen. Mapped straight onto Overlay (see
// modules/bar/AlertOverlay.qml). It shows in the recording.
PanelWindow {
    id: root

    required property var target

    screen: target
    // The focused window too: a fullscreen one in a special workspace does
    // not mark the monitor's active workspace.
    readonly property bool focusedFullscreen: !!ToplevelManager.activeToplevel?.fullscreen && ToplevelManager.activeToplevel.screens.includes(target)
    visible: Capture.recording && ((Hyprland.monitorFor(target)?.activeWorkspace?.hasFullscreen ?? false) || focusedFullscreen)

    anchors.top: true
    margins.top: Appearance.island.gap
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: indicator.implicitWidth + Appearance.spacing.md * 2
    implicitHeight: Appearance.island.pillHeight
    color: "transparent"

    WlrLayershell.namespace: "rice-record"
    WlrLayershell.layer: WlrLayer.Overlay

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Colors.alpha(Colors.surface, 0.85)

        RecordIndicator {
            id: indicator
            anchors.centerIn: parent
        }
    }
}
