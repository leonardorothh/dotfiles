import QtQuick
import qs.config
import "../services/BarLogic.js" as Logic

// A time string drawn one character at a time: a digit that changes grows for
// a moment (no motion with animations off).
Row {
    id: root

    property string text: ""

    Repeater {
        // A count, so the characters survive a new time and can compare.
        model: root.text.length

        StyledText {
            id: glyph
            required property int index
            property string previous: ""

            text: root.text.charAt(index)
            font.features: { "tnum": 1 }
            // Qt rendering stays sharp while scaled.
            renderType: Text.QtRendering
            elide: Text.ElideNone

            Component.onCompleted: previous = text
            onTextChanged: {
                if (Appearance.anim.normal > 0 && Logic.digitChanged(previous, glyph.text))
                    pop.restart();
                previous = glyph.text;
            }

            SequentialAnimation {
                id: pop
                NumberAnimation {
                    target: glyph
                    property: "scale"
                    to: Appearance.island.digitPop
                    duration: Appearance.anim.normal
                    easing.type: Appearance.anim.curve
                }
                NumberAnimation {
                    target: glyph
                    property: "scale"
                    to: 1
                    duration: Appearance.anim.normal
                    easing.type: Appearance.anim.curve
                }
            }
        }
    }
}
