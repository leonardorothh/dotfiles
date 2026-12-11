import QtQuick
import QtQuick.Shapes
import qs.config
import qs.services

// A padlock drawn in parts, so it can be seen opening: the shackle lifts out
// of the body and swings aside around its left leg.
Item {
    id: root

    property bool open: false
    property color color: Colors.alpha(Colors.foreground, open ? 1 : 0.7)
    property int size: Appearance.font.size.icon

    // 0..1, driven by the opening animation.
    property real lift: 0
    property real swing: 0

    implicitWidth: size
    implicitHeight: size

    Behavior on color {
        ColorAnimation {
            duration: Appearance.anim.unlock
        }
    }

    onOpenChanged: {
        if (open) {
            opening.restart();
        } else {
            opening.stop();
            lift = 0;
            swing = 0;
        }
    }

    SequentialAnimation {
        id: opening
        NumberAnimation {
            target: root
            property: "lift"
            to: 1
            duration: Appearance.anim.unlock * 0.3
            easing.type: Appearance.anim.curve
        }
        NumberAnimation {
            target: root
            property: "swing"
            to: 1
            duration: Appearance.anim.unlock * 0.5
            easing.type: Easing.InOutCubic
        }
    }

    Shape {
        y: -root.lift * root.size * 0.14
        width: root.size
        height: root.size
        preferredRendererType: Shape.CurveRenderer
        transform: Scale {
            origin.x: root.size * 0.31
            xScale: 1 - 2 * root.swing
        }

        ShapePath {
            strokeColor: root.color
            strokeWidth: root.size * 0.11
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            // The left leg is long enough to stay inside the body when lifted.
            startX: root.size * 0.31
            startY: root.size * 0.62
            PathLine {
                x: root.size * 0.31
                y: root.size * 0.28
            }
            PathArc {
                x: root.size * 0.69
                y: root.size * 0.28
                radiusX: root.size * 0.19
                radiusY: root.size * 0.19
            }
            PathLine {
                x: root.size * 0.69
                y: root.size * 0.45
            }
        }
    }

    Rectangle {
        x: root.size * 0.16
        y: root.size * 0.43
        width: root.size * 0.68
        height: root.size * 0.52
        radius: root.size * 0.11
        color: root.color

        Rectangle {
            anchors.centerIn: parent
            width: root.size * 0.14
            height: width
            radius: width / 2
            color: Colors.background
        }
    }
}
