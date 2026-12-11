import QtQuick
import qs.components
import qs.config
import qs.services

// Slider over discrete steps: a dot per step, accent fill up to the value,
// knob on the value. Click or drag picks the nearest step. `moved` fires
// while dragging, `committed` on release (write settings there).
Item {
    id: root

    property real from: 0
    property real to: 10
    property real stepSize: 1
    property real value: 0
    // Hide the dots when there are more steps than this (dense ranges).
    property int maxDots: 24
    property bool tabStop: TabNav.inside(root)

    signal moved(real value)
    signal committed(real value)

    readonly property int steps: Math.max(1, Math.round((to - from) / stepSize))
    readonly property real shown: area.pressed ? _drag : hold.running ? _held : Math.max(from, Math.min(to, value))
    readonly property real fraction: (shown - from) / (to - from)
    property real _drag: value

    // What was just picked stays on screen until `value` reports it: some
    // targets (the backlight) are applied by a program and read back later,
    // and the knob would jump back to the old place meanwhile.
    property real _held: 0
    function _commit(v) {
        _held = v;
        hold.restart();
        committed(v);
    }
    onValueChanged: if (hold.running && Math.abs(value - _held) < stepSize / 2)
        hold.stop()
    Timer {
        id: hold
        interval: 1500
    }

    implicitHeight: 22
    activeFocusOnTab: tabStop && enabled

    // Left/Right one step, Home/End the ends.
    Keys.onPressed: event => {
        if (!tabStop)
            return;
        let v;
        if (event.key === Qt.Key_Left)
            v = shown - stepSize;
        else if (event.key === Qt.Key_Right)
            v = shown + stepSize;
        else if (event.key === Qt.Key_Home)
            v = from;
        else if (event.key === Qt.Key_End)
            v = to;
        else
            return;
        event.accepted = true;
        v = Math.max(from, Math.min(to, v));
        if (v !== shown) {
            moved(v);
            _commit(v);
        }
    }

    FocusRing {
        id: ring
        radius: height / 2
    }

    function _valueAt(x) {
        const f = Math.max(0, Math.min(1, (x - knob.width / 2) / (width - knob.width)));
        return from + Math.round(f * steps) * stepSize;
    }

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        x: knob.width / 2 - height / 2
        width: parent.width - knob.width + height
        height: 6
        radius: height / 2
        color: Colors.alpha(Colors.foreground, 0.12)

        Rectangle {
            width: root.fraction * (track.width - track.height) + track.height
            height: parent.height
            radius: parent.radius
            color: Colors.primary

            Behavior on width {
                enabled: !area.pressed
                NumberAnimation {
                    duration: Appearance.anim.fast
                    easing.type: Appearance.anim.curve
                }
            }
        }
    }

    Repeater {
        model: root.steps <= root.maxDots ? root.steps + 1 : 0

        Rectangle {
            required property int index
            readonly property real f: index / root.steps
            width: 4
            height: 4
            radius: 2
            anchors.verticalCenter: parent.verticalCenter
            x: knob.width / 2 + f * (root.width - knob.width) - width / 2
            color: f <= root.fraction ? Colors.onAccent : Colors.foregroundMuted
            opacity: 0.7
        }
    }

    Rectangle {
        id: knob
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        height: 16
        radius: 8
        x: root.fraction * (root.width - width)
        color: Colors.foreground
        border.width: 2
        border.color: Colors.primary
        scale: area.pressed ? 1.15 : 1

        Behavior on x {
            enabled: !area.pressed
            NumberAnimation {
                duration: Appearance.anim.fast
                easing.type: Appearance.anim.curve
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Appearance.anim.fast
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        anchors.topMargin: -6
        anchors.bottomMargin: -6
        cursorShape: Qt.PointingHandCursor
        preventStealing: true

        function pick(x) {
            const v = root._valueAt(x);
            if (v !== root._drag) {
                root._drag = v;
                root.moved(v);
            }
        }
        onPressed: mouse => {
            if (root.tabStop)
                ring.byMouse();
            root._drag = root.shown;
            pick(mouse.x);
        }
        onPositionChanged: mouse => pick(mouse.x)
        onReleased: root._commit(root._drag)
    }

    // Scroll up (wheel or touchpad) raises the value by one step per wheel
    // notch (120 units). Touchpads send many small deltas, so they are
    // summed; `inverted` (natural scrolling) is undone so up is always up;
    // events with no vertical delta are ignored.
    property real _wheelAcc: 0

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const dy = event.angleDelta.y * (event.inverted ? -1 : 1);
            if (dy === 0)
                return;
            root._wheelAcc += dy;
            const steps = Math.trunc(root._wheelAcc / 120);
            if (steps === 0)
                return;
            root._wheelAcc -= steps * 120;
            const v = Math.max(root.from, Math.min(root.to, root.shown + steps * root.stepSize));
            if (v !== root.shown)
                root._commit(v);
        }
    }
}
