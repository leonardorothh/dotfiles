import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.services
import "../../services/ScreensaverLogic.js" as Logic

// Black screen where the Atol mark and name, the time and the date are
// assembled out of characters, one random effect after another, as Omarchy's
// screensaver does. Each time they land somewhere else, so nothing stays long
// enough to burn in, and nothing is redrawn while they rest.
PanelWindow {
    id: root

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "atol-screensaver"
    color: "black"

    // The accents of a light theme are too dark for a black screen.
    function onBlack(color) {
        return Colors.isLight ? Qt.lighter(color, 1.7) : color;
    }
    function blend(a, b, k) {
        return Qt.rgba(a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k, 1);
    }
    // In the order ScreensaverEffects.js numbers them: the final gradient,
    // then what the effects use on the way.
    readonly property var colors: {
        const from = onBlack(Colors.primary), over = onBlack(Colors.secondary), to = onBlack(Colors.tertiary);
        return [from, blend(from, over, 0.4), blend(from, over, 0.8), blend(over, to, 0.2), blend(over, to, 0.6), to,
            "white", Qt.darker(from, 2.2), onBlack(Colors.yellow), blend(onBlack(Colors.yellow), onBlack(Colors.red), 0.5),
            onBlack(Colors.red), onBlack(Colors.cyan), onBlack(Colors.green), Qt.darker(onBlack(Colors.green), 1.8)];
    }

    Item {
        id: area
        anchors.fill: parent
        focus: true
        opacity: 0

        Keys.onPressed: event => {
            event.accepted = true;
            Screensaver.stop();
        }
        Component.onCompleted: fade.start()

        NumberAnimation {
            id: fade
            target: area
            property: "opacity"
            to: 1
            duration: 600
        }

        // The grid: about 40 rows, and smaller where the picture would not fit
        // across (a character is 0.6 of the font size wide).
        FontMetrics {
            id: metrics
            font.family: Appearance.font.mono
            font.pixelSize: Math.max(6, Math.floor(Math.min(area.height / 54, area.width / (((area.picture?.width ?? 100) + 8) * 0.6))))
        }
        // A property, not metrics.advanceWidth(): a call would keep the width
        // of the font as it was before the window had a size.
        TextMetrics {
            id: cell
            font: metrics.font
            text: "█"
        }
        readonly property real cellWidth: cell.advanceWidth
        // Rounded down so the block glyphs of two rows touch.
        readonly property real cellHeight: Math.floor(metrics.height)
        readonly property int cols: cellWidth > 0 ? Math.floor(width / cellWidth) : 0
        readonly property int rows: cellHeight > 0 ? Math.floor(height / cellHeight) : 0

        readonly property var picture: art.text() ? Logic.compose(art.text(), "atol shell", Time.time, Time.dateLong) : null

        // The cycle: an effect assembles the picture, it rests, the next one
        // starts from a black screen.
        property bool resting: false
        property string effect: ""
        property var played: ({})
        property int seed: 0
        property int elapsed: 0
        property real spotX: 0.5
        property real spotY: 0.5

        function begin() {
            effect = Logic.nextEffect(played, effect, Math.random());
            seed = Math.floor(Math.random() * 100000);
            elapsed = 0;
            resting = false;
            draw(0);
        }

        function draw(progress) {
            if (!picture || !effect || cols < 1 || rows < 1)
                return;
            const left = Math.round(Math.max(0, cols - picture.width) * spotX);
            const top = Math.round(Math.max(0, rows - picture.height) * spotY);
            shown = Logic.frame(picture, effect, progress, seed, cols, rows, left, top);
        }

        // The minute changed while the picture is resting.
        onPictureChanged: if (resting)
            draw(1)

        FileView {
            id: art
            path: Quickshell.shellDir + "/assets/atol-ascii.txt"
            blockLoading: true
        }

        Timer {
            interval: 33
            running: !area.resting && area.effect !== ""
            repeat: true
            onTriggered: {
                area.elapsed += interval;
                const progress = Math.min(1, area.elapsed / (Logic.seconds(area.effect) * 1000));
                area.draw(progress);
                if (progress >= 1)
                    area.resting = true;
            }
        }

        Timer {
            interval: 3000
            running: area.resting
            onTriggered: {
                area.spotX = 0.1 + Math.random() * 0.8;
                area.spotY = 0.2 + Math.random() * 0.6;
                area.begin();
            }
        }

        property var shown: []
        Repeater {
            model: Logic.colorCount
            Text {
                required property int index
                text: area.shown[index] ?? ""
                color: root.colors[index]
                font: metrics.font
                textFormat: Text.PlainText
                lineHeightMode: Text.FixedHeight
                lineHeight: area.cellHeight
                x: Math.round((area.width - area.cols * area.cellWidth) / 2)
                y: Math.round((area.height - area.rows * area.cellHeight) / 2)
            }
        }

        // The grid has no size until the window is mapped.
        onRowsChanged: if (rows > 0 && !effect)
            begin()
        onColsChanged: if (cols > 0 && !effect && rows > 0)
            begin()

        // The pointer is hidden, and moving or clicking it ends this. The
        // first position seen is where it already was.
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.BlankCursor
            acceptedButtons: Qt.AllButtons
            property point start: Qt.point(-1, -1)
            onPositionChanged: mouse => {
                if (start.x < 0)
                    start = Qt.point(mouse.x, mouse.y);
                else if (Math.abs(mouse.x - start.x) + Math.abs(mouse.y - start.y) > 12)
                    Screensaver.stop();
            }
            onPressed: Screensaver.stop()
            onWheel: Screensaver.stop()
        }
    }
}
