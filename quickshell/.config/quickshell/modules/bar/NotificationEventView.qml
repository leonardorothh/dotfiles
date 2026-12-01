import QtQuick
import qs.components
import qs.config
import qs.services

// Temporary event: a new notification arrived. Image (or app icon), app
// name, summary and the first line of the body.
Item {
    id: root

    property var notification: null

    readonly property bool critical: notification ? Notifs.isCritical(notification) : false

    implicitWidth: Appearance.island.notificationWidth
    implicitHeight: Appearance.island.notificationHeight

    AppIcon {
        id: icon
        anchors.left: parent.left
        anchors.leftMargin: Appearance.spacing.md
        anchors.verticalCenter: parent.verticalCenter
        size: parent.height - Appearance.spacing.md * 2
        source: root.notification?.image || root.notification?.appIcon || ""
    }

    Column {
        anchors.left: icon.right
        anchors.leftMargin: Appearance.spacing.sm
        anchors.right: parent.right
        anchors.rightMargin: Appearance.spacing.lg
        anchors.verticalCenter: parent.verticalCenter

        StyledText {
            width: parent.width
            text: root.notification?.appName || "Notification"
            color: root.critical ? Colors.red : Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small
        }
        StyledText {
            width: parent.width
            text: root.notification?.summary ?? ""
            font.weight: Appearance.font.weight.semibold
        }
        StyledText {
            width: parent.width
            visible: text !== ""
            text: (root.notification?.body ?? "").split("\n")[0]
            textFormat: Text.PlainText
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small
        }
    }
}
