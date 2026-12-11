import QtQuick
import qs.components
import qs.config
import qs.services
import Quickshell
import "../../services/BarLogic.js" as Logic

// Control center, Overview tab.
//   top strip: big clock, date and weather on the left; the current track
//              on the right with cover, seekable progress and controls
//              (page dots switch between MPRIS players)
//   below:     notifications grouped by app on the left, month calendar
//              on the right
//   bottom:    screenshot and recording shortcuts on the left, system tray
//              icons under the calendar
Item {
    id: root

    // The bottom row: capture shortcuts and the tray.
    readonly property int trayHeight: Appearance.island.trayHeight

    implicitWidth: Appearance.island.overviewWidth
    implicitHeight: strip.height + Appearance.island.overviewListHeight + trayHeight

    readonly property int pad: Appearance.spacing.lg + 4

    // Ticks only while the tab is on screen.
    SystemClock {
        id: secondClock
        precision: SystemClock.Seconds
        enabled: root.visible
    }

    Item {
        id: strip
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        // Grows with its left column (larger fonts, longer content).
        height: Math.max(Appearance.island.overviewHeight, info.implicitHeight + Appearance.spacing.md * 2)

        // Left: user, clock and date
        Column {
            id: info
            anchors.left: parent.left
            anchors.leftMargin: root.pad
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            // Picture and real name; opens Settings > User.
            Item {
                implicitWidth: who.implicitWidth
                implicitHeight: who.implicitHeight + Appearance.spacing.xs

                Row {
                    id: who
                    spacing: Appearance.spacing.sm
                    opacity: whoArea.containsMouse ? 0.75 : 1

                    Avatar {
                        size: Appearance.island.profileSize
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, root.width / 3)
                        text: Settings.displayName
                        font.pixelSize: Appearance.font.size.small
                        font.weight: Appearance.font.weight.semibold
                    }
                }
                MouseArea {
                    id: whoArea
                    anchors.fill: who
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        ShellState.dashboardDismissed();
                        ShellState.navigateSettings("user");
                        ShellState.settingsOpen = true;
                    }
                }
            }

            Row {
                spacing: Appearance.spacing.xs

                StyledText {
                    id: bigClock
                    text: Time.timeShort
                    font.family: Appearance.font.display
                    font.pixelSize: Appearance.island.clockSize
                    font.weight: Appearance.font.weight.bold
                    font.features: { "tnum": 1 }
                }
                StyledText {
                    anchors.baseline: bigClock.baseline
                    text: Logic.seconds(secondClock.date)
                    color: Colors.alpha(Colors.foreground, 0.45)
                    font.pixelSize: Appearance.font.size.small
                    font.features: { "tnum": 1 }
                }
                StyledText {
                    anchors.baseline: bigClock.baseline
                    text: Time.ampm
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.normal
                    font.weight: Appearance.font.weight.semibold
                }
            }
            StyledText {
                text: Time.dateLong
                color: Colors.foregroundMuted
                font.pixelSize: Appearance.font.size.small
            }
            // Other places, when any is set (Settings > Date & Time).
            Row {
                visible: WorldClock.entries.length > 0
                spacing: Appearance.spacing.md

                Repeater {
                    model: WorldClock.entries.slice(0, 3)

                    StyledText {
                        required property var modelData
                        text: modelData.city + " " + modelData.time
                        color: Colors.foregroundMuted
                        font.pixelSize: Appearance.font.size.small
                    }
                }
            }
            Row {
                visible: Weather.configured
                topPadding: Appearance.spacing.xs
                spacing: Appearance.spacing.xs

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: Weather.icon
                    color: Weather.band === "cold" ? Colors.blue : (Weather.band === "hot" ? Colors.red : Colors.yellow)
                    font.pixelSize: Appearance.font.size.normal
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Weather.temperatureText + "  " + Weather.description
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small
                }
            }
        }

        // Right: media
        Item {
            id: media
            anchors.right: parent.right
            anchors.rightMargin: root.pad
            anchors.top: parent.top
            anchors.topMargin: Appearance.spacing.md
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Appearance.spacing.sm
            width: 210

            Cover {
                id: cover
                anchors.right: parent.right
                anchors.top: parent.top
                width: Appearance.island.coverSize
                height: width
                source: Media.artUrl
            }

            Column {
                anchors.right: cover.left
                anchors.rightMargin: Appearance.spacing.sm
                anchors.left: parent.left
                anchors.verticalCenter: cover.verticalCenter

                StyledText {
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    text: Media.title
                    font.weight: Appearance.font.weight.semibold
                }
                StyledText {
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    text: Media.artist
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small
                }
            }

            ProgressLine {
                id: progress
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: cover.bottom
                anchors.topMargin: Appearance.spacing.sm
                value: Media.progress
                visible: Media.hasPlayer
                interactive: Media.canSeek
                onReleased: value => Media.seekTo(value)
            }

            Row {
                id: controls
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                visible: Media.hasPlayer

                IconButton {
                    icon: "\u{f04ae}" // skip-previous
                    enabled: Media.active?.canGoPrevious ?? false
                    onClicked: Media.previous()
                }
                IconButton {
                    icon: Media.isPlaying ? "\u{f03e4}" : "\u{f040a}" // pause / play
                    color: Colors.primary
                    enabled: Media.active?.canTogglePlaying ?? false
                    onClicked: Media.togglePlaying()
                }
                IconButton {
                    icon: "\u{f04ad}" // skip-next
                    enabled: Media.active?.canGoNext ?? false
                    onClicked: Media.next()
                }
            }

            PageDots {
                anchors.right: parent.right
                anchors.verticalCenter: controls.verticalCenter
                count: Media.players.length
                current: Media.activeIndex
                visible: count > 1
                onPicked: index => Media.select(index)
            }
        }
    }

    // Below: notifications and calendar.
    Rectangle {
        id: divider
        anchors.top: strip.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.pad
        anchors.rightMargin: root.pad
        height: 1
        color: Colors.alpha(Colors.border, 0.6)
    }

    Calendar {
        id: calendar
        anchors.top: divider.bottom
        anchors.topMargin: Appearance.spacing.sm
        anchors.right: parent.right
        anchors.rightMargin: root.pad
    }

    NotificationList {
        anchors.top: divider.bottom
        anchors.topMargin: Appearance.spacing.sm
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.trayHeight
        anchors.left: parent.left
        anchors.leftMargin: root.pad
        anchors.right: calendar.left
        anchors.rightMargin: Appearance.spacing.lg
    }

    // Screenshot and recording, on the tray's row.
    Row {
        anchors.left: parent.left
        anchors.leftMargin: root.pad
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        spacing: Appearance.spacing.xs

        IconButton {
            icon: "\u{f0100}" // camera
            onClicked: {
                ShellState.dashboardDismissed();
                Capture.openSoon("shot");
            }
        }
        IconButton {
            icon: Capture.recording ? "\u{f04db}" : "\u{f044a}" // stop / record
            color: Capture.recording ? Colors.red : Colors.foreground
            onClicked: {
                if (Capture.recording) {
                    Capture.stop();
                    return;
                }
                ShellState.dashboardDismissed();
                Capture.openSoon("record");
            }
        }
    }

    // Click anywhere else in the tab closes an open tray menu.
    // Below the tray: on top it would take the pointer cursor from the icons.
    MouseArea {
        anchors.fill: parent
        visible: ShellState.trayMenuItem !== null
        onClicked: ShellState.trayMenuItem = null
    }

    // One capsule behind all tray icons, so they read on any theme.
    Rectangle {
        anchors.fill: tray
        anchors.leftMargin: -Appearance.spacing.xs
        anchors.rightMargin: -Appearance.spacing.xs
        visible: tray.count > 0
        radius: height / 2
        color: Colors.alpha(Colors.foreground, Appearance.island.trayCapsule)
    }

    TrayRow {
        id: tray
        anchors.right: parent.right
        anchors.rightMargin: root.pad
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
    }

    TrayMenu {
        anchors.right: parent.right
        anchors.rightMargin: root.pad
        anchors.bottom: tray.top
        anchors.bottomMargin: Appearance.spacing.xs
        maxHeight: root.height - Appearance.spacing.sm * 2 - tray.height
    }
}
