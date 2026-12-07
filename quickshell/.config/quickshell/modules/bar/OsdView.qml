import QtQuick
import qs.components
import qs.config
import qs.services

// Temporary event: volume, brightness or keyboard layout changed, or a
// short message (OsdMessage).
Item {
    id: root

    // "volume" | "brightness" | "ddc" (external screen, DdcBrightness) |
    // "layout" (keyboard, Input.nextLayout) | "message" (OsdMessage.show)
    property string kind: "volume"

    readonly property real value: kind === "volume" ? (Audio.muted ? 0 : Audio.volume) : (kind === "ddc" ? DdcBrightness.osdLevel : Brightness.level)
    readonly property bool isMessage: kind === "message"
    readonly property bool isText: kind === "layout" || isMessage
    readonly property string glyph: {
        if (isMessage)
            return OsdMessage.glyph;
        if (kind === "layout")
            return "\u{f030c}"; // keyboard
        if (kind !== "volume")
            return value < 0.34 ? "\u{f00de}" : (value < 0.67 ? "\u{f00df}" : "\u{f00e0}");
        if (Audio.muted || value <= 0)
            return "\u{f0581}"; // volume-off
        return value < 0.34 ? "\u{f057f}" : (value < 0.67 ? "\u{f0580}" : "\u{f057e}");
    }

    implicitWidth: Appearance.island.osdWidth
    implicitHeight: Appearance.island.eventHeight

    Icon {
        id: icon
        anchors.left: parent.left
        anchors.leftMargin: Appearance.spacing.lg
        anchors.verticalCenter: parent.verticalCenter
        width: Appearance.font.size.icon + 4
        icon: root.glyph
        color: root.kind === "volume" && Audio.muted ? Colors.foregroundMuted : Colors.primary
    }

    StyledText {
        visible: root.isText
        anchors.left: icon.right
        anchors.leftMargin: Appearance.spacing.md
        anchors.right: parent.right
        anchors.rightMargin: Appearance.spacing.lg
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: root.isMessage ? OsdMessage.text : (Input.layoutAlone ? I18n.tr("Only one layout") : Input.layoutName)
        font.pixelSize: Appearance.font.size.small
    }

    ProgressLine {
        visible: !root.isText
        anchors.left: icon.right
        anchors.leftMargin: Appearance.spacing.md
        anchors.right: label.left
        anchors.rightMargin: Appearance.spacing.md
        anchors.verticalCenter: parent.verticalCenter
        thickness: 4
        value: root.value
        fill: root.kind === "volume" && Audio.muted ? Colors.foregroundMuted : Colors.primary
    }

    StyledText {
        id: label
        visible: !root.isText
        anchors.right: parent.right
        anchors.rightMargin: Appearance.spacing.lg
        anchors.verticalCenter: parent.verticalCenter
        width: 34
        horizontalAlignment: Text.AlignRight
        text: Math.round(root.value * 100) + "%"
        font.pixelSize: Appearance.font.size.small
        font.features: { "tnum": 1 }
    }
}
