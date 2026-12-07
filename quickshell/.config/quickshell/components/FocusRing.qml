import QtQuick
import qs.services

// Outline around a control that has keyboard focus. Declare it inside the
// control; `radius` should match the control's own. Call byMouse() instead of
// forceActiveFocus() on click, so a click moves focus without drawing it.
Rectangle {
    id: root

    property Item control: parent
    property bool _mouse: false

    function byMouse() {
        _mouse = true;
        control.forceActiveFocus(Qt.MouseFocusReason);
    }

    anchors.fill: parent
    anchors.margins: -3
    color: "transparent"
    border.width: 2
    border.color: Colors.alpha(Colors.primary, 0.8)
    visible: control.activeFocus && !_mouse

    Connections {
        target: root.control
        function onActiveFocusChanged() {
            if (!root.control.activeFocus)
                root._mouse = false;
        }
    }
}
