import QtQuick
import qs.config
import qs.services

// Icon button + slider + percentage. The icon usually toggles mute.
Item {
    id: root

    property string icon: ""
    property real value: 0 // 0..1
    property bool muted: false
    property bool available: true

    signal moved(real value)
    signal iconClicked

    implicitHeight: Appearance.s(30)
    opacity: available ? 1 : 0.5
    enabled: available

    IconButton {
        id: button
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        icon: root.icon
        color: root.muted ? Colors.foregroundMuted : Colors.primary
        onClicked: root.iconClicked()
    }

    ProgressLine {
        id: line
        anchors.left: button.right
        anchors.leftMargin: Appearance.spacing.sm
        anchors.right: label.left
        anchors.rightMargin: Appearance.spacing.sm
        anchors.verticalCenter: parent.verticalCenter
        thickness: 6
        interactive: true
        value: root.muted ? 0 : root.value
        fill: root.muted ? Colors.foregroundMuted : Colors.primary
        onMoved: v => root.moved(v)
        onReleased: v => root.moved(v)
    }

    StyledText {
        id: label
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        // Fits "100%" at any font size / interface scale.
        width: Math.max(Appearance.s(36), implicitWidth)
        horizontalAlignment: Text.AlignRight
        text: Math.round(line.shown * 100) + "%"
        color: Colors.foregroundMuted
        font.pixelSize: Appearance.font.size.small
        font.features: { "tnum": 1 }
    }
}
