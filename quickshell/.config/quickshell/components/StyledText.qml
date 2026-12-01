import QtQuick
import qs.config
import qs.services

// Text with the shell's UI font and colors. Use this instead of plain Text.
Text {
    color: Colors.foreground
    font.family: Appearance.font.text
    font.pixelSize: Appearance.font.size.normal
    font.weight: Appearance.font.weight.medium
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering
    elide: Text.ElideRight
}
