import QtQuick
import qs.components
import qs.config
import qs.services

// Makes a hand-drawn clickable item (a swatch, a thumbnail) reachable by Tab,
// with Space and Enter. Declare it inside the item; the item's own MouseArea
// calls byMouse() so that a click moves the keyboard there without a ring.
Item {
    id: root

    property real radius: Appearance.rounding.small

    signal activated

    function byMouse() {
        if (activeFocusOnTab)
            ring.byMouse();
    }

    anchors.fill: parent
    activeFocusOnTab: TabNav.inside(root) && enabled

    Keys.onPressed: event => {
        if (activeFocusOnTab && [Qt.Key_Space, Qt.Key_Return, Qt.Key_Enter].includes(event.key)) {
            event.accepted = true;
            activated();
        }
    }

    FocusRing {
        id: ring
        radius: root.radius + 3
    }
}
