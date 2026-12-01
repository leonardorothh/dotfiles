import QtQuick
import QtQuick.Effects
import qs.config
import qs.services

// Round user picture from `Settings.avatarPath`, or a person icon when the
// image is missing.
Item {
    id: root

    property string source: Settings.avatarPath ? "file://" + Settings.avatarPath : ""
    property int size: Appearance.lock.avatarSize

    implicitWidth: size
    implicitHeight: size

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: Colors.alpha(Colors.foreground, 0.18)
        border.width: 1
        border.color: Colors.alpha(Colors.foreground, 0.25)
        visible: picture.status !== Image.Ready

        Icon {
            anchors.centerIn: parent
            icon: "\u{f0004}" // account
            font.pixelSize: root.size * 0.5
        }
    }

    Image {
        id: picture
        anchors.fill: parent
        source: root.source
        sourceSize.width: root.size * 2
        sourceSize.height: root.size * 2
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }

    Rectangle {
        id: mask
        anchors.fill: parent
        radius: width / 2
        visible: false
        layer.enabled: true
    }

    MultiEffect {
        anchors.fill: parent
        source: picture
        visible: picture.status === Image.Ready
        maskEnabled: true
        maskSource: mask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }
}
