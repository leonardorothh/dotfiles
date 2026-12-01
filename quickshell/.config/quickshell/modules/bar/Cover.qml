import QtQuick
import QtQuick.Effects
import qs.components
import qs.config
import qs.services

// Album art with rounded corners and a music-note fallback.
Item {
    id: root

    property string source: ""
    property int radius: Appearance.rounding.small

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: Colors.surfaceContainer
        visible: art.status !== Image.Ready

        Icon {
            anchors.centerIn: parent
            icon: "\u{f0387}" // music-note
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
