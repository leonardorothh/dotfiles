import QtQuick
import qs.components
import qs.config
import qs.services

// Resting state: weather | date, clock, time.
Row {
    id: root

    spacing: Appearance.spacing.sm

    readonly property color weatherColor: Weather.band === "cold" ? Colors.blue : (Weather.band === "hot" ? Colors.red : Colors.yellow)

    Icon {
        anchors.verticalCenter: parent.verticalCenter
        icon: Weather.icon
        color: root.weatherColor
        font.pixelSize: Appearance.font.size.large
    }
    StyledText {
        anchors.verticalCenter: parent.verticalCenter
        text: Weather.temperatureText
        font.weight: Appearance.font.weight.semibold
    }
    StyledText {
        anchors.verticalCenter: parent.verticalCenter
        text: Weather.description
        color: Colors.foregroundMuted
        font.pixelSize: Appearance.font.size.small
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: Appearance.font.size.normal
        color: Colors.border
    }

    StyledText {
        anchors.verticalCenter: parent.verticalCenter
        text: Time.dateShort
    }
    Icon {
        anchors.verticalCenter: parent.verticalCenter
        icon: "\u{f0150}" // clock-outline
        color: Colors.primary
        font.pixelSize: Appearance.font.size.normal
    }
    StyledText {
        anchors.verticalCenter: parent.verticalCenter
        text: Time.time
        font.features: { "tnum": 1 }
    }
}
