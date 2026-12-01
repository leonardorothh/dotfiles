import QtQuick
import qs.config
import qs.services

// Vertical result list. The selection follows the reference: a lighter
// rounded row with a short accent bar at its left edge, sliding between rows.
// Selection is driven by the launcher's search field, not by list focus.
ListView {
    id: root

    // -1 lets a page keep "nothing selected" (Calculator: the live result).
    property int minIndex: 0

    function move(delta) {
        if (count === 0)
            return;
        currentIndex = Math.max(minIndex, Math.min(count - 1, currentIndex + delta));
    }
    function reset() {
        currentIndex = count > 0 ? Math.max(minIndex, 0) : -1;
        positionViewAtBeginning();
    }

    clip: true
    spacing: 2
    boundsBehavior: Flickable.StopAtBounds
    keyNavigationEnabled: false
    highlightFollowsCurrentItem: true
    highlightMoveDuration: Appearance.anim.fast
    highlightMoveVelocity: -1
    highlightResizeDuration: 0
    // A new model (new query) starts at the top again.
    onModelChanged: reset()

    highlight: Item {
        width: root.width

        Rectangle {
            anchors.fill: parent
            radius: Appearance.rounding.normal
            color: Colors.alpha(Colors.foreground, 0.08)
        }
        Rectangle {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: 3
            height: parent.height * 0.5
            radius: width / 2
            color: Colors.primary
        }
    }
}
