import QtQuick
import QtTest
import "../../quickshell/.config/quickshell/components"

// Run: QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -import tests/qml/stubs -input tests/qml/scrollbar_test.qml
Item {
    id: root
    width: 300
    height: 400

    Flickable {
        id: flick
        width: 280
        height: 400
        contentHeight: 1600
        clip: true

        Rectangle {
            width: parent.width
            height: 1600
        }
    }

    ScrollBar {
        id: bar
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        flickable: flick
    }

    TestCase {
        name: "ScrollBar"
        when: windowShown

        readonly property real maxY: flick.contentHeight - flick.height

        // Where the handle is for the current content position (100 px tall).
        function handleCenter() {
            return flick.contentY / maxY * (bar.height - 100) + 50;
        }

        // Presses the handle, moves to `to` in steps and checks that the
        // content moves the same way at every step.
        function drag(to) {
            const from = handleCenter();
            const down = to > from;
            mousePress(bar, 7, from);
            for (let i = 1; i <= 20; i++) {
                const before = flick.contentY;
                mouseMove(bar, 7, from + (to - from) * i / 20, -1, Qt.LeftButton);
                verify(down ? flick.contentY >= before : flick.contentY <= before, "step " + i + ": " + before + " -> " + flick.contentY);
            }
            mouseRelease(bar, 7, to);
        }

        function init() {
            flick.contentY = 0;
            wait(20);
        }

        function test_drag_down_and_back() {
            drag(399);
            compare(Math.round(flick.contentY), maxY);
            wait(20);
            drag(1);
            compare(Math.round(flick.contentY), 0);
        }

        function test_drag_after_scroll_by_code() {
            drag(200);
            flick.contentY = 600;
            wait(20);
            drag(399);
            compare(Math.round(flick.contentY), maxY);
        }

        function test_drag_in_two_moves() {
            drag(150);
            wait(20);
            drag(399);
            compare(Math.round(flick.contentY), maxY);
        }

        function test_click_on_track_jumps() {
            mouseClick(bar, 7, 350);
            compare(Math.round(flick.contentY), maxY);
        }
    }
}
