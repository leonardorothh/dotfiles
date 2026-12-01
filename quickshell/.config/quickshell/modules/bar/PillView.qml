import QtQuick
import qs.components
import qs.config
import qs.services

// Resting state: the time only (plus the focus timer while one runs, and
// an audio equalizer left of the time while music plays).
Row {
    id: root

    spacing: Appearance.spacing.sm

    readonly property color focusColor: Focus.phase === "break" || Focus.phase === "longBreak" ? Colors.green : Colors.primary

    // Focus timer, only while one runs: ring + remaining time.
    ProgressRing {
        anchors.verticalCenter: parent.verticalCenter
        visible: Focus.active
        width: 14
        height: 14
        thickness: 2.5
        value: Focus.progress
        fill: Focus.paused ? Colors.foregroundMuted : root.focusColor
        animated: false
    }
    StyledText {
        anchors.verticalCenter: parent.verticalCenter
        visible: Focus.active
        text: Focus.remainingText
        color: Focus.paused ? Colors.foregroundMuted : Colors.foreground
        font.weight: Appearance.font.weight.semibold
        font.features: { "tnum": 1 }
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        visible: Focus.active
        width: 1
        height: Appearance.font.size.normal
        color: Colors.border
    }

    Equalizer {
        anchors.verticalCenter: parent.verticalCenter
        visible: Media.isPlaying && Visualizer.available
    }

    StyledText {
        anchors.verticalCenter: parent.verticalCenter
        text: Time.time
        font.features: { "tnum": 1 }
    }
}
