import QtQuick
import qs.config
import qs.services

// Vertical scroll bar for a Flickable: the handle follows the content and
// can be dragged with the mouse (down moves the content down); a click on
// the track jumps there. Thin at rest, wider on hover or drag.
Item {
    id: root

    required property Flickable flickable

    readonly property real ratio: flickable.visibleArea.heightRatio
    readonly property bool active: track.containsMouse || dragArea.drag.active

    width: 12
    visible: ratio < 1

    function _scrollTo(handleY) {
        const range = height - handle.height;
        const f = range > 0 ? Math.max(0, Math.min(1, handleY / range)) : 0;
        flickable.contentY = f * (flickable.contentHeight - flickable.height);
    }

    MouseArea {
        id: track
        anchors.fill: parent
        hoverEnabled: true
        onPressed: mouse => {
            if (mouse.y < handle.y || mouse.y > handle.y + handle.height)
                root._scrollTo(mouse.y - handle.height / 2);
        }
    }

    Rectangle {
        id: handle
        anchors.right: parent.right
        anchors.rightMargin: 3
        width: root.active ? 8 : 4
        height: Math.max(24, root.ratio * root.height)
        radius: width / 2
        color: Colors.alpha(Colors.foreground, root.active ? 0.45 : 0.25)
        opacity: root.active || root.flickable.moving ? 1 : 0.6
        // Follows the content unless the user is dragging it.
        y: dragArea.drag.active ? y : (root.height - height) * Math.max(0, Math.min(1, root.flickable.contentY / Math.max(1, root.flickable.contentHeight - root.flickable.height)))

        Behavior on width {
            NumberAnimation {
                duration: Appearance.anim.fast
            }
        }

        MouseArea {
            // Not `drag`: inside the handlers that name is this area, and
            // `drag.active` was undefined, so a drag never scrolled.
            id: dragArea
            anchors.fill: parent
            anchors.leftMargin: -4
            anchors.rightMargin: -3
            cursorShape: Qt.PointingHandCursor
            drag.target: handle
            drag.axis: Drag.YAxis
            drag.minimumY: 0
            drag.maximumY: root.height - handle.height
            onPositionChanged: if (dragArea.drag.active)
                root._scrollTo(handle.y)
        }
    }
}
