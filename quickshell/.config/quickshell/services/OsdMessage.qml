pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// A short text event in the island (icon + one line), for actions that have
// no level to show: "Press again to exit", the new audio output, the
// touchpad turned off. modules/bar/Island.qml shows it as an "osd" event.
Singleton {
    id: root

    property string glyph: ""
    property string text: ""

    signal shown

    function show(glyph, text) {
        root.glyph = glyph;
        root.text = text;
        shown();
    }

    // scripts/kbd-backlight.sh after each key press:
    // qs ipc call osd keyboardLight <level> <max>
    IpcHandler {
        target: "osd"
        function keyboardLight(level: int, max: int): void {
            if (max <= 0)
                return;
            // Few levels (usually 0-3) read better as steps than as percent.
            const amount = max <= 10 ? level + "/" + max : Math.round(level / max * 100) + "%";
            root.show(level > 0 ? "\u{f030c}" : "\u{f0310}", level > 0 ? I18n.tr("Keyboard light %1").arg(amount) : I18n.tr("Keyboard light off")); // keyboard / keyboard-off
        }
    }
}
