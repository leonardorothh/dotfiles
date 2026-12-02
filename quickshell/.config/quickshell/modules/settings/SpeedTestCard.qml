import QtQuick
import qs.components
import qs.config
import qs.services

// Settings > Network > Speed test: the pulse (SpeedPulse) next to the
// results, Start / Cancel / Run again, server and time of the last run, and
// a sparkline of the last 5 results. `active` false (page hidden, window
// closed) cancels a running test.
SettingsCard {
    id: root

    property bool active: true
    onActiveChanged: if (!active)
        SpeedTest.cancel()
    Component.onDestruction: SpeedTest.cancel()

    title: "Speed test"

    readonly property string phase: SpeedTest.phase
    readonly property var last: SpeedTest.history.length > 0 ? SpeedTest.history[SpeedTest.history.length - 1] : null

    // Refreshes "Last run … ago" while on screen.
    property real now: Date.now() / 1000
    Timer {
        running: root.active
        interval: 30000
        repeat: true
        onTriggered: root.now = Date.now() / 1000
    }

    function ago(t) {
        const s = now - t;
        if (s < 60)
            return "just now";
        if (s < 3600)
            return Math.floor(s / 60) + " min ago";
        if (s < 86400)
            return Math.floor(s / 3600) + " h ago";
        return Qt.formatDateTime(new Date(t * 1000), "d MMM, hh:mm");
    }

    function mbps(v) {
        return v > 0 ? (v >= 100 ? Math.round(v) : v.toFixed(1)) + " Mbps" : "—";
    }

    Item {
        width: parent.width
        height: pulse.height + Appearance.spacing.lg * 2

        Row {
            anchors.centerIn: parent
            spacing: Appearance.spacing.xl * 2

            SpeedPulse {
                id: pulse
                phase: root.phase
                rate: SpeedTest.rate
                pings: SpeedTest.pings
                animated: Look.animations
                accent: root.phase === "up" ? Colors.tertiary : Colors.primary
                // Idle shows the last saved download, if any.
                value: root.phase === "ping" ? SpeedTest.pingMs : root.phase === "up" ? SpeedTest.upMbps : root.phase === "down" || root.phase === "done" ? SpeedTest.downMbps : root.phase === "idle" ? (root.last?.downMbps ?? 0) : 0
                unit: root.phase === "ping" ? "ms" : root.phase === "error" || (root.phase === "idle" && !root.last) ? "" : "Mbps"
                caption: ({
                        idle: root.last ? "Last download" : "Press Start",
                        ping: "Ping",
                        down: "Download",
                        up: "Upload",
                        done: "Download",
                        error: "Failed"
                    })[root.phase] ?? ""
            }

            Grid {
                anchors.verticalCenter: parent.verticalCenter
                columns: 2
                columnSpacing: Appearance.spacing.lg
                rowSpacing: Appearance.spacing.sm

                component Label: StyledText {
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small
                }
                component Value: StyledText {
                    font.weight: Appearance.font.weight.semibold
                }

                Label {
                    text: "Ping"
                }
                Value {
                    text: SpeedTest.pingMs > 0 ? SpeedTest.pingMs.toFixed(0) + " ms · jitter " + SpeedTest.jitterMs.toFixed(0) + " ms" : (root.last ? root.last.pingMs.toFixed(0) + " ms · jitter " + root.last.jitterMs.toFixed(0) + " ms" : "—")
                }
                Label {
                    text: "Download"
                }
                Value {
                    color: Colors.primary
                    text: root.phase === "idle" || root.phase === "error" ? root.mbps(root.last?.downMbps ?? 0) : root.mbps(SpeedTest.downMbps)
                }
                Label {
                    text: "Upload"
                }
                Value {
                    color: Colors.tertiary
                    text: root.phase === "idle" || root.phase === "error" ? root.mbps(root.last?.upMbps ?? 0) : root.mbps(SpeedTest.upMbps)
                }
                Label {
                    text: "Server"
                }
                Value {
                    text: (SpeedTest.colo || root.last?.colo || "—") + (SpeedTest.colo || root.last?.colo ? " · Cloudflare" : "")
                }
            }
        }
    }

    SettingRow {
        label: root.phase === "error" ? SpeedTest.error : SpeedTest.running ? "Testing…" : "Measure your connection"
        description: SpeedTest.lastRun > 0 ? "Last run " + root.ago(SpeedTest.lastRun) : "Contacts speed.cloudflare.com only when you press Start"
        control: PillButton {
            text: SpeedTest.running ? "Cancel" : root.phase === "idle" && !root.last ? "Start" : "Run again"
            highlighted: !SpeedTest.running
            onClicked: SpeedTest.running ? SpeedTest.cancel() : SpeedTest.start()
        }
    }

    SettingRow {
        visible: SpeedTest.history.length > 1
        label: "Recent"
        description: "Last " + SpeedTest.history.length + " runs · download and upload"
        control: Canvas {
            id: spark
            width: 140
            height: 32
            readonly property var hist: SpeedTest.history
            onHistChanged: requestPaint()
            Connections {
                target: Colors
                function onPrimaryChanged() {
                    spark.requestPaint();
                }
            }
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const h = hist;
                if (h.length < 2)
                    return;
                const max = Math.max(1, ...h.map(x => Math.max(x.downMbps, x.upMbps)));
                const line = (key, color) => {
                    ctx.strokeStyle = color;
                    ctx.lineWidth = 2;
                    ctx.lineJoin = "round";
                    ctx.beginPath();
                    h.forEach((x, i) => {
                        const px = 2 + i * (width - 4) / (h.length - 1);
                        const py = height - 3 - (x[key] / max) * (height - 6);
                        i === 0 ? ctx.moveTo(px, py) : ctx.lineTo(px, py);
                    });
                    ctx.stroke();
                };
                line("upMbps", Colors.tertiary);
                line("downMbps", Colors.primary);
            }
        }
    }
}
