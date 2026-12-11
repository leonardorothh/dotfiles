import QtQuick
import qs.components
import qs.config
import qs.services

// Thin horizontal progress bar (media position, volume, brightness).
// With `interactive: true` it becomes a slider: click or drag to pick a
// value, reported through `moved` (while dragging) and `released` (final).
Item {
    id: root

    property real value: 0 // 0..1
    property color fill: Colors.primary
    property bool interactive: false
    property int thickness: 3
    property bool tabStop: interactive && TabNav.inside(root)

    readonly property bool dragging: area.pressed
    readonly property bool hovered: area.containsMouse
    // After release, keep showing the picked value briefly so the bar does
    // not jump back before the player reports its new position.
    readonly property real shown: dragging || hold.running ? _dragValue : Math.max(0, Math.min(1, value))
    property real _dragValue: 0

    Timer {
        id: hold
        interval: 1200
    }

    signal moved(real value)
    signal released(real value)

    implicitHeight: thickness
    activeFocusOnTab: tabStop && enabled

    // Left/Right in steps of 5 %.
    Keys.onPressed: event => {
        if (!tabStop || (event.key !== Qt.Key_Left && event.key !== Qt.Key_Right))
            return;
        event.accepted = true;
        const v = Math.max(0, Math.min(1, shown + (event.key === Qt.Key_Left ? -0.05 : 0.05)));
        _dragValue = v;
        hold.restart();
        moved(v);
        released(v);
    }

    FocusRing {
        id: ring
        radius: height / 2
    }

    function _at(x) {
        return Math.max(0, Math.min(1, x / width));
    }

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        // Grows a little on hover so it reads as grabbable.
        height: root.interactive && (root.hovered || root.dragging) ? root.thickness * 2 : root.thickness
        radius: height / 2
        color: Colors.alpha(Colors.foreground, 0.15)

        Behavior on height {
            NumberAnimation {
                duration: Appearance.anim.fast
                easing.type: Appearance.anim.curve
            }
        }

        Rectangle {
            width: track.width * root.shown
            height: parent.height
            radius: parent.radius
            color: root.fill

            Behavior on width {
                enabled: !root.dragging && !hold.running
                NumberAnimation {
                    duration: Appearance.anim.normal
                    easing.type: Appearance.anim.curve
                }
            }
        }
    }

    // Knob, only on hover/drag. Always larger than the (hovered) track and
    // in the text color, so it stands out from the accent fill without a ring.
    Rectangle {
        visible: root.interactive
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(0, Math.min(track.width - width, track.width * root.shown - width / 2))
        width: Math.max(12, root.thickness * 2 + 4)
        height: width
        radius: width / 2
        color: Colors.foreground
        scale: root.hovered || root.dragging ? 1 : 0

        Behavior on scale {
            NumberAnimation {
                duration: Appearance.anim.fast
                easing.type: Appearance.anim.curve
            }
        }
    }

    MouseArea {
        id: area
        enabled: root.interactive
        anchors.fill: parent
        // Bigger hit area than the 3 px line.
        anchors.topMargin: -8
        anchors.bottomMargin: -8
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        preventStealing: true

        onPressed: mouse => {
            if (root.tabStop)
                ring.byMouse();
            root._dragValue = root._at(mouse.x);
            root.moved(root._dragValue);
        }
        onPositionChanged: mouse => {
            if (pressed) {
                root._dragValue = root._at(mouse.x);
                root.moved(root._dragValue);
            }
        }
        onReleased: mouse => {
            root._dragValue = root._at(mouse.x);
            hold.restart();
            root.released(root._dragValue);
        }
    }
}
