import QtQuick
import QtQuick.Shapes
import qs.config
import qs.services

// Circular progress: a faint track and an accent arc that starts at 12
// o'clock and fills clockwise.
Item {
    id: root

    property real value: 0 // 0..1
    property real thickness: 3
    property color fill: Colors.primary
    property color track: Colors.alpha(Colors.foreground, 0.12)
    property bool animated: true

    implicitWidth: 16
    implicitHeight: 16

    readonly property real _r: (Math.min(width, height) - thickness) / 2
    property real _shown: Math.max(0, Math.min(1, value))

    Behavior on _shown {
        enabled: root.animated
        NumberAnimation {
            duration: Appearance.anim.normal
            easing.type: Appearance.anim.curve
        }
    }

    // Track as a plain circle: a full 360 degree arc renders with seams.
    Rectangle {
        anchors.centerIn: parent
        width: root._r * 2 + root.thickness
        height: width
        radius: width / 2
        color: "transparent"
        border.width: root.thickness
        border.color: root.track
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            // Hidden at 0, so the round cap does not leave a dot.
            strokeColor: root._shown > 0 ? root.fill : "transparent"
            strokeWidth: root.thickness
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: root.width / 2
                centerY: root.height / 2
                radiusX: root._r
                radiusY: root._r
                startAngle: -90
                sweepAngle: 360 * root._shown
            }
        }
    }
}
