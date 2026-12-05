import QtQuick
import qs.components
import qs.config
import qs.services

// A running screen recording: dot and elapsed time. Left click stops, right
// click pauses and resumes.
Item {
    id: root

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    Row {
        id: row
        spacing: Appearance.spacing.xs + 2

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Appearance.s(9)
            height: width
            radius: width / 2
            color: Capture.paused ? Colors.foregroundMuted : Colors.red
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: Capture.elapsedText
            color: Capture.paused ? Colors.foregroundMuted : Colors.foreground
            font.weight: Appearance.font.weight.semibold
            font.features: { "tnum": 1 }
        }
    }

    MouseArea {
        anchors.fill: parent
        // A wider target than the small text.
        anchors.margins: -Appearance.spacing.sm
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => mouse.button === Qt.RightButton ? Capture.togglePause() : Capture.stop()
    }
}
