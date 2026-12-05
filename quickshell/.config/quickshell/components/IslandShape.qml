import QtQuick
import QtQuick.Shapes
import qs.config
import qs.services

// The outline of the island and of the pills that stand in for it. Floating:
// a rounded rectangle with a thin border. Notch: flat against the top screen
// edge, concave corners ("ears") flaring outward at the top, rounded at the
// bottom, without a border and opaque unless the bar has its own opacity. The ears are drawn outside the item's
// bounds, so callers leave `ear` px free on each side. Content is clipped to
// the body.
Item {
    id: root

    property real radius: height / 2
    property bool notch: BarSettings.notch
    property bool hovered: false
    // Red outline (a rejected password).
    property bool danger: false
    default property alias content: holder.data

    readonly property real ear: notch ? Math.min(Appearance.island.earSize, height / 2) : 0

    // Bottom (notch) or all (floating) corners.
    readonly property real _r: Math.max(0, Math.min(radius, width / 2, notch ? height - ear : height / 2))

    component Outline: ShapePath {
        id: path
        property real top: root.notch ? 0 : root._r

        startX: root.notch ? -root.ear : path.top
        startY: 0

        // Top edge, right to the top right corner.
        PathLine {
            x: root.notch ? root.width + root.ear : root.width - path.top
            y: 0
        }
        // Top right: concave ear, or a convex corner.
        PathArc {
            x: root.width
            y: root.notch ? root.ear : path.top
            radiusX: root.notch ? root.ear : path.top
            radiusY: radiusX
            direction: root.notch ? PathArc.Counterclockwise : PathArc.Clockwise
        }
        PathLine {
            x: root.width
            y: root.height - root._r
        }
        PathArc {
            x: root.width - root._r
            y: root.height
            radiusX: root._r
            radiusY: root._r
        }
        PathLine {
            x: root._r
            y: root.height
        }
        PathArc {
            x: 0
            y: root.height - root._r
            radiusX: root._r
            radiusY: root._r
        }
        PathLine {
            x: 0
            y: root.notch ? root.ear : path.top
        }
        // Top left.
        PathArc {
            x: root.notch ? -root.ear : path.top
            y: 0
            radiusX: root.notch ? root.ear : path.top
            radiusY: radiusX
            direction: root.notch ? PathArc.Counterclockwise : PathArc.Clockwise
        }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        Outline {
            fillColor: Colors.alpha(Colors.background, Appearance.island.barOpacity)
            strokeColor: root.danger ? Colors.red : (root.notch ? "transparent" : Colors.alpha(Colors.border, 0.6))
            strokeWidth: root.notch && !root.danger ? -1 : 1
        }
        // Hover feedback on the whole shape.
        Outline {
            strokeWidth: -1
            fillColor: Colors.alpha(Colors.foreground, root.hovered ? 0.05 : 0)

            Behavior on fillColor {
                ColorAnimation {
                    duration: Appearance.anim.fast
                }
            }
        }
    }

    Item {
        id: holder
        anchors.fill: parent
        clip: true
    }
}
