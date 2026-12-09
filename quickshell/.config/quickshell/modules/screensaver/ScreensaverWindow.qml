import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.config
import qs.services

// Black screen with the Atol mark and the time. The block moves to another
// spot every few seconds (nothing stays long enough to burn in) and is still
// in between, so it costs next to nothing.
PanelWindow {
    id: root

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "rice-screensaver"
    color: "black"

    Item {
        id: area
        anchors.fill: parent
        focus: true
        opacity: 0

        Keys.onPressed: event => {
            event.accepted = true;
            Screensaver.stop();
        }
        Component.onCompleted: fade.start()

        NumberAnimation {
            id: fade
            target: area
            property: "opacity"
            to: 1
            duration: 600
        }

        Column {
            id: block
            spacing: Appearance.spacing.md

            property real spotX: 0.5
            property real spotY: 0.4
            x: Math.round((area.width - width) * spotX)
            y: Math.round((area.height - height) * spotY)

            Behavior on x {
                NumberAnimation {
                    duration: 2500
                    easing.type: Easing.InOutSine
                }
            }
            Behavior on y {
                NumberAnimation {
                    duration: 2500
                    easing.type: Easing.InOutSine
                }
            }

            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Appearance.s(140)
                height: width
                sourceSize: Qt.size(width, height)
                source: Quickshell.shellDir + "/assets/atol-symbol.svg"
                opacity: 0.85
            }
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Time.time
                color: "#e8e0dc"
                font.family: Appearance.font.display
                font.pixelSize: Appearance.s(56)
                font.features: { "tnum": 1 }
            }
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Time.dateLong
                color: "#8f8580"
            }
        }

        Timer {
            interval: 9000
            running: true
            repeat: true
            onTriggered: {
                block.spotX = 0.05 + Math.random() * 0.9;
                block.spotY = 0.05 + Math.random() * 0.9;
            }
        }

        // The pointer is hidden, and moving or clicking it ends this. The
        // first position seen is where it already was.
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.BlankCursor
            acceptedButtons: Qt.AllButtons
            property point start: Qt.point(-1, -1)
            onPositionChanged: mouse => {
                if (start.x < 0)
                    start = Qt.point(mouse.x, mouse.y);
                else if (Math.abs(mouse.x - start.x) + Math.abs(mouse.y - start.y) > 12)
                    Screensaver.stop();
            }
            onPressed: Screensaver.stop()
            onWheel: Screensaver.stop()
        }
    }
}
