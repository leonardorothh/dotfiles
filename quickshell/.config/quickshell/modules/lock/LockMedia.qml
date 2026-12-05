import QtQuick
import qs.components
import qs.config
import qs.services

// Now playing card under the lock clock. Hidden when no MPRIS player exists.
//   compact   cover, title / artist, previous / play-pause / next
//   expanded  (click the card) big cover, title, artist, album, player,
//             seek bar with elapsed / total time, bigger controls
// Click the card again to fold it. Clicks never take the keyboard from the
// password field.
Rectangle {
    id: root

    property bool expanded: false

    readonly property int pad: Appearance.spacing.md
    readonly property int bigPad: Appearance.spacing.lg

    width: expanded ? Appearance.lock.mediaExpandedWidth : Appearance.lock.mediaWidth
    height: expanded ? Appearance.lock.mediaExpandedCover + bigPad * 2 : Appearance.lock.mediaHeight
    radius: expanded ? Appearance.rounding.large + 6 : Appearance.rounding.large
    // Light themes need a solid card for their dark text.
    color: Colors.alpha(Colors.background, Colors.isLight ? Appearance.lock.lightCard : 0.35)
    border.width: 1
    border.color: Colors.alpha(Colors.foreground, 0.12)
    clip: true

    opacity: Media.hasPlayer ? 1 : 0
    visible: opacity > 0
    onVisibleChanged: if (!visible)
        expanded = false

    Behavior on opacity {
        NumberAnimation {
            duration: Appearance.anim.normal
        }
    }
    Behavior on width {
        NumberAnimation {
            duration: Appearance.anim.slow
            easing.type: Appearance.anim.morphCurve
            easing.overshoot: Appearance.anim.morphOvershoot
        }
    }
    Behavior on height {
        NumberAnimation {
            duration: Appearance.anim.slow
            easing.type: Appearance.anim.morphCurve
            easing.overshoot: Appearance.anim.morphOvershoot
        }
    }
    Behavior on radius {
        NumberAnimation {
            duration: Appearance.anim.slow
            easing.type: Appearance.anim.curve
        }
    }

    // Hover tint + click to toggle. Declared first so the buttons and the
    // seek bar on top get their clicks.
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: Colors.foreground
        opacity: cardArea.containsMouse ? 0.05 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Appearance.anim.fast
            }
        }
    }
    MouseArea {
        id: cardArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.expanded = !root.expanded
    }

    // One cover that grows and moves between the two layouts.
    Cover {
        id: cover
        x: root.expanded ? root.bigPad : root.pad
        y: root.expanded ? root.bigPad : (Appearance.lock.mediaHeight - height) / 2
        width: root.expanded ? Appearance.lock.mediaExpandedCover : Appearance.lock.mediaHeight - root.pad * 2
        height: width
        source: Media.artUrl

        Behavior on x {
            NumberAnimation {
                duration: Appearance.anim.slow
                easing.type: Appearance.anim.curve
            }
        }
        Behavior on y {
            NumberAnimation {
                duration: Appearance.anim.slow
                easing.type: Appearance.anim.curve
            }
        }
        Behavior on width {
            NumberAnimation {
                duration: Appearance.anim.slow
                easing.type: Appearance.anim.curve
            }
        }
    }

    // ---- Compact ----------------------------------------------------------

    Item {
        id: compact
        x: Appearance.lock.mediaHeight
        width: Appearance.lock.mediaWidth - x
        height: Appearance.lock.mediaHeight
        opacity: root.expanded ? 0 : 1
        visible: opacity > 0
        enabled: !root.expanded

        Behavior on opacity {
            NumberAnimation {
                duration: root.expanded ? Appearance.anim.fast : Appearance.anim.normal
            }
        }

        Column {
            anchors.left: parent.left
            anchors.right: compactControls.left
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
            id: compactControls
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

    // ---- Expanded ---------------------------------------------------------

    Item {
        id: full
        x: root.bigPad + Appearance.lock.mediaExpandedCover + root.bigPad
        y: root.bigPad
        width: Appearance.lock.mediaExpandedWidth - x - root.bigPad
        height: Appearance.lock.mediaExpandedCover
        opacity: root.expanded ? 1 : 0
        visible: opacity > 0
        enabled: root.expanded

        Behavior on opacity {
            NumberAnimation {
                duration: root.expanded ? Appearance.anim.slow : Appearance.anim.fast
            }
        }

        Column {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 1

            StyledText {
                width: parent.width
                text: Media.title
                font.family: Appearance.font.display
                font.pixelSize: Appearance.font.size.large + 1
                font.weight: Appearance.font.weight.semibold
            }
            StyledText {
                width: parent.width
                text: Media.artist
                font.pixelSize: Appearance.font.size.normal
                color: Colors.alpha(Colors.foreground, 0.75)
            }
            StyledText {
                width: parent.width
                visible: Media.album !== ""
                text: Media.album
                font.pixelSize: Appearance.font.size.small
                color: Colors.alpha(Colors.foreground, 0.55)
            }
        }

        // Seek bar with times, above the controls.
        Item {
            id: seek
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: fullControls.top
            anchors.bottomMargin: Appearance.spacing.xs
            height: bar.height + times.height + Appearance.spacing.xs
            visible: Media.length > 0

            ProgressLine {
                id: bar
                anchors.top: parent.top
                width: parent.width
                thickness: 4
                value: Media.progress
                interactive: Media.canSeek
                onReleased: value => Media.seekTo(value)
            }

            Item {
                id: times
                anchors.top: bar.bottom
                anchors.topMargin: Appearance.spacing.xs + 2
                width: parent.width
                height: elapsed.implicitHeight

                StyledText {
                    id: elapsed
                    // While dragging, show where the drop would land.
                    text: Media.formatTime(bar.dragging ? bar.shown * Media.length : Media.position)
                    font.pixelSize: Appearance.font.size.small - 1
                    font.features: { "tnum": 1 }
                    color: Colors.alpha(Colors.foreground, 0.6)
                }
                StyledText {
                    anchors.right: parent.right
                    text: "-" + Media.formatTime(Media.length - (bar.dragging ? bar.shown * Media.length : Media.position))
                    font.pixelSize: Appearance.font.size.small - 1
                    font.features: { "tnum": 1 }
                    color: Colors.alpha(Colors.foreground, 0.6)
                }
            }
        }

        Item {
            id: fullControls
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 36

            StyledText {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - controlsRow.width - Appearance.spacing.sm
                text: Media.playerName
                font.pixelSize: Appearance.font.size.small - 1
                color: Colors.alpha(Colors.foreground, 0.45)
            }

            Row {
                id: controlsRow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Appearance.spacing.xs

                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "\u{f04ae}" // skip-previous
                    iconSize: Appearance.font.size.icon + 2
                    enabled: Media.active?.canGoPrevious ?? false
                    onClicked: Media.previous()
                }
                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: Media.isPlaying ? "\u{f03e4}" : "\u{f040a}" // pause / play
                    iconSize: Appearance.font.size.icon + 8
                    size: 36
                    color: Colors.primary
                    enabled: Media.active?.canTogglePlaying ?? false
                    onClicked: Media.togglePlaying()
                }
                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "\u{f04ad}" // skip-next
                    iconSize: Appearance.font.size.icon + 2
                    enabled: Media.active?.canGoNext ?? false
                    onClicked: Media.next()
                }
            }
        }
    }
}
