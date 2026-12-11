import QtQuick
import qs.components
import qs.config
import qs.services

// Temporary event: a notification arrived. Compact, a little larger than
// the pill: app icon and a generic "Notification received". The content is
// read in the control center (click opens Overview). Critical ones (alarms
// like the focus timer) show their summary instead, in red. A sender can
// ask for its summary without the alarm look with the `x-atol-show-summary`
// hint (the Claude Code waiting notification).
Item {
    id: root

    property var notification: null

    readonly property bool critical: notification ? Notifs.isCritical(notification) : false

    readonly property bool showSummary: critical || !!notification?.hints["x-atol-show-summary"]

    implicitWidth: Math.max(Appearance.island.notificationWidth, row.implicitWidth + Appearance.spacing.lg * 2)
    implicitHeight: Appearance.island.notificationHeight

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Appearance.spacing.sm

        AppIcon {
            anchors.verticalCenter: parent.verticalCenter
            size: 20
            source: root.notification?.appIcon || root.notification?.image || ""
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.showSummary ? (root.notification?.summary || I18n.tr("Notification received")) : I18n.tr("Notification received")
            color: root.critical ? Colors.red : Colors.foreground
            font.weight: Appearance.font.weight.semibold
        }
    }
}
