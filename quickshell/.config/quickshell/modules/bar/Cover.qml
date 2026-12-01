import QtQuick
import QtQuick.Effects
import qs.components
import qs.config
import qs.services

// Image with rounded corners and an icon fallback (album art by default).
Item {
    id: root

    property string source: ""
    property int radius: Appearance.rounding.small
    readonly property alias status: art.status
    property string fallbackIcon: "\u{f0387}" // music-note

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: Colors.surfaceContainer
        visible: art.status !== Image.Ready

        Icon {
            anchors.centerIn: parent
            icon: root.fallbackIcon
            color: Colors.foregroundMuted
        }
    }

    Image {
        id: art
        anchors.fill: parent
        source: root.source
        sourceSize.width: width * 2
        sourceSize.height: height * 2
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }

    Rectangle {
        id: mask
        anchors.fill: parent
        radius: root.radius
        visible: false
        layer.enabled: true
    }

    MultiEffect {
        anchors.fill: parent
        source: art
        visible: art.status === Image.Ready
        maskEnabled: true
        maskSource: mask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }
}
