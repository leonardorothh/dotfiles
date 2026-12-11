import QtQuick
import qs.config
import qs.services

// A key combination ("SUPER + SHIFT + C") drawn as key caps. Hyprland key
// names get readable labels (mouse:272 -> Left click, code:10 -> Key 10).
Row {
    id: root

    property string keys: ""
    property bool dim: false

    spacing: Appearance.spacing.xs

    readonly property var _labels: ({
            SUPER: "Super",
            CTRL: "Ctrl",
            ALT: "Alt",
            SHIFT: "Shift",
            Print: "Print",
            Return: "Enter",
            space: "Space",
            Tab: "Tab",
            Escape: "Esc",
            BackSpace: "Backspace",
            Delete: "Delete",
            period: ".",
            comma: ",",
            equal: "=",
            slash: "/",
            left: "←",
            right: "→",
            up: "↑",
            down: "↓",
            mouse_down: I18n.tr("Scroll down"),
            mouse_up: I18n.tr("Scroll up"),
            "mouse:272": I18n.tr("Left click"),
            "mouse:273": I18n.tr("Right click"),
            "mouse:274": I18n.tr("Middle click")
        })

    function label(part) {
        if (_labels[part])
            return _labels[part];
        if (part.startsWith("code:"))
            return I18n.tr("Key %1").arg(part.slice(5));
        if (part.startsWith("XF86"))
            return part.slice(4).replace(/([a-z])([A-Z])/g, "$1 $2");
        if (part.startsWith("switch:"))
            return part.split(":").slice(1).join(" ");
        return part.length === 1 ? part.toUpperCase() : part;
    }

    Repeater {
        model: root.keys ? root.keys.split("+").map(p => p.trim()).filter(p => p) : []

        Rectangle {
            required property string modelData
            anchors.verticalCenter: parent?.verticalCenter
            implicitWidth: Math.max(height, cap.implicitWidth + Appearance.spacing.sm * 2)
            implicitHeight: cap.implicitHeight + Appearance.spacing.xs * 2
            radius: Appearance.rounding.small
            color: Colors.surfaceContainer
            border.width: 1
            border.color: Colors.alpha(Colors.border, 0.7)
            opacity: root.dim ? 0.5 : 1

            StyledText {
                id: cap
                anchors.centerIn: parent
                text: root.label(parent.modelData)
                font.pixelSize: Appearance.font.size.small
                font.weight: Appearance.font.weight.semibold
            }
        }
    }
}
