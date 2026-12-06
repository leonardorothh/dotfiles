pragma Singleton

import QtQuick
import Quickshell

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
}
