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

    title: I18n.tr("Speed test")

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
            return I18n.tr("just now");
        if (s < 3600)
            return I18n.tr("%1 min ago").arg(Math.floor(s / 60));
        if (s < 86400)
            return I18n.tr("%1 h ago").arg(Math.floor(s / 3600));
        return new Date(t * 1000).toLocaleString(I18n.locale, "d MMM, hh:mm");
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
                        idle: root.last ? I18n.tr("Last download") : I18n.tr("Press Start"),
                        ping: I18n.tr("Ping"),
                        down: I18n.tr("Download"),
                        up: I18n.tr("Upload"),
                        done: I18n.tr("Download"),
                        error: I18n.tr("Failed")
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
                    text: I18n.tr("Ping")
                }
                Value {
                    text: SpeedTest.pingMs > 0 ? SpeedTest.pingMs.toFixed(0) + " ms · jitter " + SpeedTest.jitterMs.toFixed(0) + " ms" : (root.last ? root.last.pingMs.toFixed(0) + " ms · jitter " + root.last.jitterMs.toFixed(0) + " ms" : "—")
                }
                Label {
                    text: I18n.tr("Download")
                }
                Value {
                    color: Colors.primary
                    text: root.phase === "idle" || root.phase === "error" ? root.mbps(root.last?.downMbps ?? 0) : root.mbps(SpeedTest.downMbps)
                }
                Label {
                    text: I18n.tr("Upload")
                }
                Value {
                    color: Colors.tertiary
                    text: root.phase === "idle" || root.phase === "error" ? root.mbps(root.last?.upMbps ?? 0) : root.mbps(SpeedTest.upMbps)
                }
                Label {
                    text: I18n.tr("Server")
                }
                Value {
                    text: (SpeedTest.colo || root.last?.colo || "—") + (SpeedTest.colo || root.last?.colo ? " · Cloudflare" : "")
                }
            }
        }
    }

    SettingRow {
        label: root.phase === "error" ? SpeedTest.error : SpeedTest.running ? I18n.tr("Testing…") : I18n.tr("Measure your connection")
        description: SpeedTest.lastRun > 0 ? I18n.tr("Last run %1").arg(root.ago(SpeedTest.lastRun)) : I18n.tr("Contacts speed.cloudflare.com only when you press Start")
        control: PillButton {
            text: SpeedTest.running ? I18n.tr("Cancel") : root.phase === "idle" && !root.last ? I18n.tr("Start") : I18n.tr("Run again")
            highlighted: !SpeedTest.running
            onClicked: SpeedTest.running ? SpeedTest.cancel() : SpeedTest.start()
        }
    }

    SettingRow {
        visible: SpeedTest.history.length > 1
        label: I18n.tr("Recent")
        description: I18n.tr("Last %1 runs · download and upload").arg(SpeedTest.history.length)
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
