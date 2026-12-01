import QtQuick
import qs.components
import qs.config
import qs.services

// Temporary event: a new track started. Cover, title and artist.
Item {
    id: root

    implicitWidth: Appearance.island.mediaWidth
    implicitHeight: Appearance.island.eventHeight

    Cover {
        id: cover
        anchors.left: parent.left
        anchors.leftMargin: Appearance.spacing.sm
        anchors.verticalCenter: parent.verticalCenter
        width: parent.height - Appearance.spacing.sm * 2
        height: width
        source: Media.artUrl
    }

    Column {
        anchors.left: cover.right
        anchors.leftMargin: Appearance.spacing.sm
        anchors.right: state.left
        anchors.rightMargin: Appearance.spacing.sm
        anchors.verticalCenter: parent.verticalCenter

        StyledText {
            width: parent.width
            text: Media.title
            font.pixelSize: Appearance.font.size.normal
            font.weight: Appearance.font.weight.semibold
        }
        StyledText {
            width: parent.width
            text: Media.artist
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small
        }
    }

    Icon {
        id: state
        anchors.right: parent.right
        anchors.rightMargin: Appearance.spacing.md
        anchors.verticalCenter: parent.verticalCenter
        icon: Media.isPlaying ? "\u{f075a}" : "\u{f03e4}" // music / pause
        color: Colors.primary
    }
}
