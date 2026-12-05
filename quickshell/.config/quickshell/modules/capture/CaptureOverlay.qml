import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.components
import qs.config
import qs.services
import "../../services/CaptureLogic.js" as Logic

// The frozen picture of one screen with the selection on top: drag a region,
// click a window or the whole screen. Esc cancels, Tab switches between
// screenshot and recording, 1/2/3 pick the mode, Enter takes the screen.
PanelWindow {
    id: root

    required property var target

    // Fixed at creation: switching the keyboard focus later remaps the surface.
    property bool focusedScreen: false
    Component.onCompleted: focusedScreen = Hyprland.focusedMonitor?.name === target.name

    // Region drag, hovered window or hovered screen, relative to this screen.
    property var drag: null
    property var hovered: null
    readonly property var windows: Capture.windows(target.name)
    readonly property var hole: Capture.mode === "region" ? drag : (Capture.mode === "window" ? hovered : (area.containsMouse ? Qt.rect(0, 0, width, height) : null))
    readonly property rect shown: hole ? Qt.rect(hole.x ?? 0, hole.y ?? 0, hole.w ?? hole.width, hole.h ?? hole.height) : Qt.rect(0, 0, 0, 0)

    screen: target
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "rice-capture"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: focusedScreen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Connections {
        target: Capture
        function onModeChanged() {
            root.drag = null;
            root.hovered = null;
        }
    }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape)
                Capture.cancel();
            else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)
                Capture.job = Capture.job === "shot" ? "record" : "shot";
            else if (event.key === Qt.Key_1)
                Capture.mode = "region";
            else if (event.key === Qt.Key_2)
                Capture.mode = "window";
            else if (event.key === Qt.Key_3)
                Capture.mode = "screen";
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                Capture.picked(root.target.name, null);
            else
                return;
            event.accepted = true;
        }

        Image {
            anchors.fill: parent
            source: "file://" + Capture.frozenDir + "/" + root.target.name + ".png"
            cache: false
        }

        // Dim everything around the selection.
        component Shade: Rectangle {
            color: Colors.alpha("black", 0.45)
        }
        Shade {
            width: parent.width
            height: root.shown.width > 0 ? root.shown.y : parent.height
        }
        Shade {
            visible: root.shown.width > 0
            y: root.shown.y + root.shown.height
            width: parent.width
            height: parent.height - y
        }
        Shade {
            visible: root.shown.width > 0
            y: root.shown.y
            width: root.shown.x
            height: root.shown.height
        }
        Shade {
            visible: root.shown.width > 0
            x: root.shown.x + root.shown.width
            y: root.shown.y
            width: parent.width - x
            height: root.shown.height
        }

        Rectangle {
            visible: root.shown.width > 0
            x: root.shown.x
            y: root.shown.y
            width: root.shown.width
            height: root.shown.height
            color: "transparent"
            border.width: 2
            border.color: Capture.job === "record" ? Colors.red : Colors.primary
        }

        // Size of the selection, in screen pixels.
        Rectangle {
            id: sizeLabel
            readonly property var pixels: Logic.toPixels({
                    x: 0,
                    y: 0,
                    w: root.shown.width,
                    h: root.shown.height
                }, Capture.monitor(root.target.name)?.scale ?? 1)
            visible: root.shown.width > 0
            width: sizeText.implicitWidth + Appearance.spacing.md * 2
            height: sizeText.implicitHeight + Appearance.spacing.xs * 2
            radius: height / 2
            color: Colors.alpha(Colors.surface, 0.92)
            x: Math.max(0, Math.min(parent.width - width, root.shown.x + root.shown.width - width))
            // Below the selection, or inside it at the bottom edge of the screen.
            y: root.shown.y + root.shown.height + Appearance.spacing.xs + height <= parent.height ? root.shown.y + root.shown.height + Appearance.spacing.xs : root.shown.y + root.shown.height - height - Appearance.spacing.xs

            StyledText {
                id: sizeText
                anchors.centerIn: parent
                text: sizeLabel.pixels.w + " x " + sizeLabel.pixels.h
                font.pixelSize: Appearance.font.size.small
                font.features: { "tnum": 1 }
            }
        }

        MouseArea {
            id: area
            property point start
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.CrossCursor
            onPressed: mouse => {
                start = Qt.point(mouse.x, mouse.y);
                root.drag = null;
            }
            onPositionChanged: mouse => {
                if (Capture.mode === "window")
                    root.hovered = Logic.windowAt(root.windows, mouse.x, mouse.y);
                else if (Capture.mode === "region" && pressed)
                    root.drag = Logic.dragRect(start.x, start.y, mouse.x, mouse.y, width, height);
            }
            onExited: root.hovered = null
            onReleased: mouse => {
                if (Capture.mode === "region") {
                    // A click or a tiny drag takes nothing: the overlay stays.
                    const r = Logic.dragRect(start.x, start.y, mouse.x, mouse.y, width, height);
                    if (r)
                        Capture.picked(root.target.name, r);
                    else
                        root.drag = null;
                } else if (Capture.mode === "window") {
                    const w = Logic.windowAt(root.windows, mouse.x, mouse.y);
                    if (w)
                        Capture.picked(root.target.name, w);
                } else {
                    Capture.picked(root.target.name, null);
                }
            }
        }

        CaptureToolbar {
            visible: root.focusedScreen && !(area.pressed && root.drag !== null)
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Appearance.spacing.xl * 2
        }
    }
}
