import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.config
import qs.services

// Settings > Displays > Identify: the output name and resolution, big, in
// the middle of each screen for 3 s (Displays.identifying). Takes no input.
PanelWindow {
    id: root

    // Not read back from `screen` (see AlertOverlay).
    required property var target

    readonly property var info: Displays.outputs.find(o => o.name === target?.name) ?? null

    screen: target
    visible: Displays.identifying && info !== null && !info.disabled
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: card.width
    implicitHeight: card.height
    color: "transparent"
    mask: Region {}

    WlrLayershell.namespace: "rice-identify"
    WlrLayershell.layer: WlrLayer.Overlay

    Rectangle {
        id: card
        width: column.implicitWidth + Appearance.spacing.xl * 3
        height: column.implicitHeight + Appearance.spacing.xl * 2
        radius: Appearance.rounding.large
        color: Colors.alpha(Colors.surface, 0.92)
        border.width: 1
        border.color: Colors.border

        Column {
            id: column
            anchors.centerIn: parent
            spacing: Appearance.spacing.sm

            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.target?.name ?? ""
                font.family: Appearance.font.display
                font.pixelSize: Appearance.displays.identifySize
                font.weight: Appearance.font.weight.semibold
                color: root.target?.name === Displays.primaryPort ? Colors.primary : Colors.foreground
            }
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.info ? root.info.width + " x " + root.info.height + " @ " + Math.round(root.info.refreshRate) + " Hz" + (root.target?.name === Displays.primaryPort ? "  ·  Primary" : "") : ""
                color: Colors.foregroundMuted
                font.pixelSize: Appearance.font.size.large
            }
        }
    }
}
