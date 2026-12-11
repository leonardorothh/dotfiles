import QtQuick
import Quickshell.Io
import qs.components
import qs.config
import qs.services
import "../../services/BatteryLogic.js" as Logic

// Battery level over the last 24 hours, from UPower's own history. Read when
// the page opens and once a minute while it stays.
Column {
    id: root

    readonly property int span: 86400
    property var points: []
    property real now: Date.now() / 1000

    spacing: Appearance.spacing.xs

    Process {
        id: read
        running: true
        command: ["sh", "-c", 'dev=$(upower -e | grep -m1 battery_) || exit 1; busctl --system --json=short call org.freedesktop.UPower "$dev" org.freedesktop.UPower.Device GetHistory suu charge "$1" 200', "sh", String(root.span)]
        stdout: StdioCollector {
            onStreamFinished: {
                root.now = Date.now() / 1000;
                root.points = Logic.parse(text);
            }
        }
    }
    Timer {
        interval: 60000
        running: root.visible
        repeat: true
        onTriggered: read.running = true
    }

    Canvas {
        id: chart
        width: parent.width
        height: 90
        onWidthChanged: requestPaint()

        Connections {
            target: root
            function onPointsChanged() {
                chart.requestPaint();
            }
        }
        Connections {
            target: Colors
            function onPrimaryChanged() {
                chart.requestPaint();
            }
        }

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const w = width, h = height;
            const x = t => (1 - (root.now - t) / root.span) * w;
            const y = level => 4 + (1 - level / 100) * (h - 8);
            ctx.lineWidth = 1;
            ctx.strokeStyle = Colors.alpha(Colors.foreground, 0.08);
            for (const level of [0, 50, 100]) {
                ctx.beginPath();
                ctx.moveTo(0, y(level));
                ctx.lineTo(w, y(level));
                ctx.stroke();
            }
            ctx.lineWidth = 2;
            ctx.lineJoin = "round";
            for (const part of Logic.segments(root.points, 1800)) {
                for (let i = 1; i < part.length; i++) {
                    ctx.strokeStyle = part[i].charging ? Colors.green : Colors.primary;
                    ctx.beginPath();
                    ctx.moveTo(x(part[i - 1].t), y(part[i - 1].level));
                    ctx.lineTo(x(part[i].t), y(part[i].level));
                    ctx.stroke();
                }
            }
        }
    }

    Item {
        width: parent.width
        height: from.implicitHeight

        StyledText {
            id: from
            anchors.left: parent.left
            text: I18n.tr("24 hours ago")
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small
        }
        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.points.length < 2
            text: I18n.tr("No history yet")
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small
        }
        StyledText {
            anchors.right: parent.right
            text: I18n.tr("Now")
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small
        }
    }
}
