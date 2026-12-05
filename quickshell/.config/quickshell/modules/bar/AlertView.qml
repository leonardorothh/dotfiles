import QtQuick
import qs.components
import qs.config
import qs.services

// System alert (services/Alerts.qml): charger, battery or an idle countdown.
// Drawn by the island and by the lockscreen.
Item {
    id: root

    // The last alert stays drawn while the view fades out.
    property string icon: ""
    property string text: ""
    property string tone: "normal"
    property bool countingDown: false
    property real progress: 0

    readonly property color accent: tone === "danger" ? Colors.red : (tone === "warning" ? Colors.yellow : Colors.primary)

    implicitWidth: Math.min(Appearance.island.maxWidth, Math.max(Appearance.island.osdWidth, row.implicitWidth + Appearance.spacing.lg * 2))
    implicitHeight: Appearance.island.eventHeight

    component Latch: Binding {
        target: root
        when: Alerts.kind !== ""
        restoreMode: Binding.RestoreNone
    }
    Latch {
        property: "icon"
        value: Alerts.icon
    }
    Latch {
        property: "text"
        value: Alerts.text
    }
    Latch {
        property: "tone"
        value: Alerts.tone
    }
    Latch {
        property: "countingDown"
        value: Alerts.countingDown
    }
    Latch {
        property: "progress"
        value: Alerts.progress
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Appearance.spacing.md

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            width: Appearance.font.size.icon + 4
            icon: root.icon
            color: root.accent
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: root.tone === "normal" ? Colors.foreground : root.accent
            font.weight: Appearance.font.weight.semibold
            font.features: { "tnum": 1 }
        }
        ProgressLine {
            visible: root.countingDown
            anchors.verticalCenter: parent.verticalCenter
            width: Appearance.island.countdownWidth
            thickness: 4
            value: root.progress
            fill: root.accent
        }
    }
}
