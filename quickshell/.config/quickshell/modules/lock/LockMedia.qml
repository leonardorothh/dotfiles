import QtQuick
import qs.components
import qs.config
import qs.services

// Now playing card under the lock clock: cover, title / artist and
// previous / play-pause / next. Hidden when no MPRIS player exists.
Rectangle {
    id: root

    width: Appearance.lock.mediaWidth
    height: Appearance.lock.mediaHeight
    radius: Appearance.rounding.large
    color: Colors.alpha(Colors.background, 0.35)
    border.width: 1
    border.color: Colors.alpha(Colors.foreground, 0.12)

    opacity: Media.hasPlayer ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
        NumberAnimation {
            duration: Appearance.anim.normal
        }
    }

    readonly property int pad: Appearance.spacing.md

    Cover {
        id: cover
        anchors.left: parent.left
        anchors.leftMargin: root.pad
        anchors.verticalCenter: parent.verticalCenter
        width: root.height - root.pad * 2
        height: width
        source: Media.artUrl
    }

    Column {
        anchors.left: cover.right
        anchors.leftMargin: root.pad
        anchors.right: controls.left
        anchors.rightMargin: Appearance.spacing.sm
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        StyledText {
            width: parent.width
            text: Media.title
            font.weight: Appearance.font.weight.semibold
        }
        StyledText {
            width: parent.width
            text: Media.artist
            font.pixelSize: Appearance.font.size.small
            color: Colors.alpha(Colors.foreground, 0.65)
        }
    }

    Row {
        id: controls
        anchors.right: parent.right
        anchors.rightMargin: root.pad
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        IconButton {
            icon: "\u{f04ae}" // skip-previous
            onClicked: Media.previous()
        }
        IconButton {
            icon: Media.isPlaying ? "\u{f03e4}" : "\u{f040a}" // pause / play
            iconSize: Appearance.font.size.icon + 4
            size: 32
            onClicked: Media.togglePlaying()
        }
        IconButton {
            icon: "\u{f04ad}" // skip-next
            onClicked: Media.next()
        }
    }
}
