import QtQuick
import qs.config
import qs.services

// A glyph from the single icon font (Nerd Font, Material Design range).
Text {
    property alias icon: root.text
    id: root

    color: Colors.foreground
    font.family: Appearance.font.icon
    font.pixelSize: Appearance.font.size.icon
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignHCenter
    renderType: Text.NativeRendering

    Behavior on color {
        ColorAnimation {
            duration: Appearance.anim.normal
        }
    }
}
