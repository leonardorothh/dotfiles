import QtQuick
import qs.components
import qs.config
import qs.services

// The speed test's "pulse": a ring that shows what the test is doing.
// Ping: a radar sweep, one dot on the rim per reply. Download: particles
// flow from the rim into the center. Upload: from the center out. Their
// number and speed follow `rate` (log scale). The center counts up to the
// live value. With `animated` off the ring is drawn once, without motion.
Item {
    id: root

    property string phase: "idle"   // SpeedTest.phase
    property real rate: 0           // Mbps of the running phase
    property var pings: []
    property real value: 0          // number in the center
    property string unit: ""
    property string caption: ""     // small line under the unit
    property color accent: Colors.primary
    property bool animated: true

    implicitWidth: 180
    implicitHeight: 180

    readonly property bool moving: phase === "ping" || phase === "down" || phase === "up"
    readonly property color ringColor: phase === "error" ? Colors.red : accent

    // 0..1 from 0.1 Mbps to 1 Gbps.
    readonly property real level: Math.max(0, Math.min(1, Math.log10(Math.max(0.1, rate) * 10) / 4))

    property real sweep: 0          // radians, ping phase
    property var particles: []      // {a: angle, r: 0..1 from the center, v: speed}

    function _spawn(fromRim) {
        return {
            a: Math.random() * Math.PI * 2,
            r: fromRim ? 1 : 0.42,
            v: 0.6 + Math.random() * 0.8
        };
    }

    function _step(dt) {
        if (phase === "ping") {
            sweep = (sweep + dt * Math.PI * 1.4) % (Math.PI * 2);
        } else if (phase === "down" || phase === "up") {
            const down = phase === "down";
            const want = Math.round(6 + level * 34);
            const speed = 0.25 + level * 1.1; // radius fractions per second
            const next = [];
            for (const p of particles) {
                const r = p.r + (down ? -1 : 1) * p.v * speed * dt;
                if (down ? r > 0.42 : r < 1)
                    next.push({
                        a: p.a,
                        r: r,
                        v: p.v
                    });
            }
            while (next.length < want)
                next.push(_spawn(down));
            particles = next;
        }
        canvas.requestPaint();
    }

    onPhaseChanged: {
        particles = [];
        canvas.requestPaint();
    }
    onPingsChanged: canvas.requestPaint()
    onRingColorChanged: canvas.requestPaint()

    FrameAnimation {
        running: root.animated && root.moving && root.visible
        onTriggered: root._step(Math.min(frameTime, 0.05))
    }

    Canvas {
        id: canvas
        anchors.fill: parent

        onPaint: {
            const ctx = getContext("2d");
            const w = width, h = height;
            const cx = w / 2, cy = h / 2;
            const R = Math.min(w, h) / 2 - 6;
            ctx.reset();

            // Base ring, and a soft inner disc.
            ctx.lineWidth = 2;
            ctx.strokeStyle = Colors.alpha(root.ringColor, root.moving || root.phase === "done" || root.phase === "error" ? 0.55 : 0.25);
            ctx.beginPath();
            ctx.arc(cx, cy, R, 0, Math.PI * 2);
            ctx.stroke();
            ctx.fillStyle = Colors.alpha(root.ringColor, 0.06);
            ctx.beginPath();
            ctx.arc(cx, cy, R * 0.42, 0, Math.PI * 2);
            ctx.fill();

            if (root.phase === "ping" && root.animated) {
                // Sweep: a fading wedge behind the leading edge.
                const steps = 18;
                for (let i = 0; i < steps; i++) {
                    const a0 = root.sweep - (i + 1) * 0.06;
                    ctx.fillStyle = Colors.alpha(root.accent, 0.22 * (1 - i / steps));
                    ctx.beginPath();
                    ctx.moveTo(cx, cy);
                    ctx.arc(cx, cy, R, a0, a0 + 0.06);
                    ctx.closePath();
                    ctx.fill();
                }
                ctx.strokeStyle = Colors.alpha(root.accent, 0.9);
                ctx.beginPath();
                ctx.moveTo(cx, cy);
                ctx.lineTo(cx + R * Math.cos(root.sweep), cy + R * Math.sin(root.sweep));
                ctx.stroke();
            }

            // One dot per ping reply, spread around the rim (top first).
            if (root.phase === "ping" || root.phase === "down" || root.phase === "up" || root.phase === "done") {
                const n = root.pings.length;
                for (let i = 0; i < n; i++) {
                    const a = -Math.PI / 2 + i * Math.PI * 2 / 10;
                    ctx.fillStyle = Colors.alpha(root.accent, root.phase === "ping" ? 1 : 0.5);
                    ctx.beginPath();
                    ctx.arc(cx + R * Math.cos(a), cy + R * Math.sin(a), 3, 0, Math.PI * 2);
                    ctx.fill();
                }
            }

            // Particles fade in at their start and out at their end.
            if (root.animated) {
                for (const p of root.particles) {
                    const t = (p.r - 0.42) / 0.58; // 0 inner disc .. 1 rim
                    const fade = Math.min(1, Math.min(t, 1 - t) * 4 + 0.15);
                    ctx.fillStyle = Colors.alpha(root.accent, 0.85 * fade);
                    ctx.beginPath();
                    ctx.arc(cx + R * p.r * Math.cos(p.a), cy + R * p.r * Math.sin(p.a), 2.2, 0, Math.PI * 2);
                    ctx.fill();
                }
            }
        }
    }

    // Counts up to the value (instant with animations off: duration 0).
    property real shown: value
    Behavior on shown {
        NumberAnimation {
            duration: Appearance.anim.slow
            easing.type: Easing.OutCubic
        }
    }

    Column {
        anchors.centerIn: parent
        spacing: 0
        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.phase === "idle" && root.value <= 0 ? "—" : root.phase === "error" ? "!" : root.shown >= 100 ? Math.round(root.shown) : root.shown.toFixed(1)
            color: root.phase === "error" ? Colors.red : Colors.foreground
            font.family: Appearance.font.display
            font.pixelSize: Math.round(Appearance.font.size.title * 1.5)
            font.weight: Appearance.font.weight.semibold
        }
        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.unit
            visible: text !== ""
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small
        }
        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.caption
            visible: text !== ""
            color: root.accent
            font.pixelSize: Appearance.font.size.small
            font.weight: Appearance.font.weight.semibold
        }
    }
}
