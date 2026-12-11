import QtQuick
import qs.components
import qs.config
import qs.services

// Control center notification list, grouped by app. Header with count and
// "Clear all"; each group can be dismissed at once, each card on its own.
Item {
    id: root

    // Header
    Item {
        id: header
        width: parent.width
        height: 26

        StyledText {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: Notifs.count > 0 ? I18n.tr("Notifications  %1").arg(Notifs.count) : I18n.tr("Notifications")
            font.weight: Appearance.font.weight.semibold
        }

        StyledText {
            id: clearAll
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: Notifs.count > 0
            text: I18n.tr("Clear all")
            color: clearArea.containsMouse ? Colors.primary : Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small

            MouseArea {
                id: clearArea
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Notifs.clearAll()
            }
        }
    }

    // Empty state
    Column {
        anchors.centerIn: list
        visible: Notifs.count === 0
        spacing: Appearance.spacing.xs

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            icon: Notifs.dnd ? "\u{f009b}" : "\u{f009c}" // bell-off / bell-outline
            color: Colors.foregroundMuted
            font.pixelSize: 24
        }
        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Notifs.dnd ? I18n.tr("Do Not Disturb is on") : I18n.tr("No notifications")
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small
        }
    }

    Flickable {
        id: list
        anchors.top: header.bottom
        anchors.topMargin: Appearance.spacing.xs
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        contentHeight: groups.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: groups
            width: list.width
            spacing: Appearance.spacing.sm

            Repeater {
                model: Notifs.groups

                Column {
                    id: group
                    required property var modelData
                    width: groups.width
                    spacing: Appearance.spacing.xs

                    // Group header: app icon, name, count, dismiss group.
                    Item {
                        width: parent.width
                        height: 20

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Appearance.spacing.xs

                            AppIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                size: 16
                                source: group.modelData.icon
                            }
                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Notifs.appLabel(group.modelData.app)
                                color: Colors.foregroundMuted
                                font.pixelSize: Appearance.font.size.small
                                font.weight: Appearance.font.weight.semibold
                            }
                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: group.modelData.items.length > 1
                                text: group.modelData.items.length
                                color: Colors.foregroundMuted
                                font.pixelSize: Appearance.font.size.small
                            }
                        }

                        IconButton {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            visible: group.modelData.items.length > 1
                            size: 20
                            iconSize: 12
                            icon: "\u{f0156}" // close
                            color: Colors.foregroundMuted
                            onClicked: Notifs.dismissGroup(group.modelData.app)
                        }
                    }

                    Repeater {
                        model: group.modelData.items

                        NotificationCard {
                            required property var modelData
                            notification: modelData
                            width: group.width
                        }
                    }
                }
            }
        }
    }
}
