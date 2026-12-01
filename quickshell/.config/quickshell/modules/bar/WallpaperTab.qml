import QtQuick
import qs.components
import qs.config
import qs.services

// Control center, Wallpaper tab: scrollable grid of the images in
// Config.wallpaper.directory. Click applies one through matugen (the shell
// re-themes live); the current one has an accent border; a spinner shows
// on the thumbnail while matugen runs. Header: count and a random button.
Item {
    id: root

    readonly property int pad: Appearance.spacing.lg + 4

    implicitWidth: Appearance.island.overviewWidth
    implicitHeight: content.implicitHeight + Appearance.spacing.sm * 2

    Column {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.pad
        anchors.rightMargin: root.pad
        anchors.verticalCenter: parent.verticalCenter
        spacing: Appearance.spacing.md

        // Header row: title + count on the left, random on the right.
        Item {
            width: parent.width
            height: 32

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: Appearance.spacing.sm

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Wallpapers"
                    font.family: Appearance.font.display
                    font.pixelSize: Appearance.font.size.large
                    font.weight: Appearance.font.weight.semibold
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Wallpaper.busy ? "Applying…" : Wallpaper.count
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small
                    font.features: { "tnum": 1 }
                }
            }

            IconButton {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                size: 32
                icon: "\u{f049d}" // shuffle-variant
                enabled: !Wallpaper.busy && Wallpaper.count > 1
                onClicked: Wallpaper.random()
            }
        }

        GridView {
            id: grid
            width: parent.width
            height: Appearance.island.wallpaperGridHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cacheBuffer: cellHeight * 2
            model: Wallpaper.model

            // Bring the current wallpaper into view whenever the tab opens.
            function showCurrent() {
                const i = Wallpaper.model.indexOf("file://" + Wallpaper.current);
                if (i >= 0)
                    positionViewAtIndex(i, GridView.Contain);
            }
            onVisibleChanged: if (visible) showCurrent()
            onCountChanged: showCurrent()

            cellWidth: width / Appearance.island.wallpaperColumns
            cellHeight: Math.round((cellWidth - Appearance.spacing.sm) * 9 / 16) + Appearance.spacing.sm

            delegate: Item {
                id: cell
                required property string filePath
                required property string fileName

                readonly property bool isCurrent: filePath === Wallpaper.current
                readonly property bool isApplying: filePath === Wallpaper.applying

                width: grid.cellWidth
                height: grid.cellHeight

                Item {
                    id: thumb
                    anchors.fill: parent
                    anchors.margins: Appearance.spacing.sm / 2
                    scale: area.pressed ? 0.95 : (area.containsMouse ? 1.03 : 1)
                    opacity: Wallpaper.busy && !cell.isApplying ? 0.45 : 1

                    Behavior on scale {
                        NumberAnimation {
                            duration: Appearance.anim.fast
                            easing.type: Appearance.anim.curve
                        }
                    }
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Appearance.anim.normal
                        }
                    }

                    Cover {
                        id: cover
                        // Thumbnail first; the original if it is missing. A new
                        // thumbnail run retries the thumbnail.
                        property int failedRun: -1
                        readonly property bool useOriginal: failedRun === Wallpaper.thumbRun
                        anchors.fill: parent
                        source: useOriginal ? "file://" + cell.filePath : Wallpaper.thumbnail(cell.filePath)
                        onStatusChanged: if (status === Image.Error && !useOriginal) failedRun = Wallpaper.thumbRun
                        radius: Appearance.rounding.normal
                        fallbackIcon: "\u{f02e9}" // image
                    }

                    // Darken while applying, under the spinner.
                    Rectangle {
                        anchors.fill: parent
                        radius: Appearance.rounding.normal
                        color: Colors.background
                        opacity: cell.isApplying ? 0.55 : 0

                        Behavior on opacity {
                            NumberAnimation {
                                duration: Appearance.anim.fast
                            }
                        }
                    }

                    Icon {
                        anchors.centerIn: parent
                        icon: "\u{f0772}" // loading
                        color: Colors.primary
                        font.pixelSize: 22
                        visible: cell.isApplying

                        RotationAnimator on rotation {
                            running: cell.isApplying
                            from: 0
                            to: 360
                            duration: 900
                            loops: Animation.Infinite
                        }
                    }

                    // Current wallpaper border.
                    Rectangle {
                        anchors.fill: parent
                        radius: Appearance.rounding.normal
                        color: "transparent"
                        border.width: 2
                        border.color: Colors.primary
                        opacity: cell.isCurrent ? 1 : 0

                        Behavior on opacity {
                            NumberAnimation {
                                duration: Appearance.anim.normal
                            }
                        }
                    }

                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !Wallpaper.busy
                        cursorShape: cell.isCurrent ? Qt.ArrowCursor : Qt.PointingHandCursor
                        onClicked: Wallpaper.apply(cell.filePath)
                    }
                }
            }
        }
    }
}
