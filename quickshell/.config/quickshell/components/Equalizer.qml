import QtQuick
import qs.config
import qs.services

// Small bar equalizer driven by the Visualizer service (cava).
Row {
    id: root

    property color color: Colors.primary
    property int barWidth: 3
    property int maxHeight: 14

    spacing: 2
    height: maxHeight

    Repeater {
        model: Visualizer.bars

        Rectangle {
            required property int index

            anchors.bottom: parent.bottom
            width: root.barWidth
            height: Math.max(root.barWidth, (Visualizer.values[index] ?? 0) * root.maxHeight)
            radius: width / 2
            color: root.color

            // cava sends 30 frames/s; ease between them.
            Behavior on height {
                NumberAnimation {
                    duration: 60
                }
            }
        }
    }
}
