import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.config

// The bar: a dynamic island floating at the top center of each screen.
// The layer surface is sized for the largest state; only the island shape
// takes input (mask), the rest is click-through. The exclusive zone covers
// only the resting pill, so windows are not pushed down when it expands.
Scope {
    id: root

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: panel

            required property var modelData
            screen: modelData

            anchors.top: true
            // Slack for the spring overshoot of the morph animation.
            implicitWidth: Appearance.island.maxWidth + 40
            implicitHeight: Appearance.island.gap + Appearance.island.maxHeight + 20
            exclusiveZone: Appearance.island.gap + Appearance.island.pillHeight
            color: "transparent"

            WlrLayershell.namespace: "rice-bar"
            WlrLayershell.layer: WlrLayer.Top
            // Take the keyboard only while expanded, so Esc can close it.
            WlrLayershell.keyboardFocus: island.expanded ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

            mask: Region {
                item: island
            }

            // Esc closes the expanded island.
            Item {
                anchors.fill: parent
                focus: island.expanded
                Keys.onEscapePressed: island.collapse()
            }

            Island {
                id: island
                anchors.top: parent.top
                anchors.topMargin: Appearance.island.gap
                anchors.horizontalCenter: parent.horizontalCenter
            }

            // Click outside closes the expanded island.
            HyprlandFocusGrab {
                windows: [panel]
                active: island.expanded
                onCleared: island.collapse()
            }

            // `qs ipc call island toggle`, `qs ipc call island open general`
            // (for Hyprland keybinds).
            IpcHandler {
                target: "island"
                function toggle(): void {
                    island.toggle();
                }
                function expand(): void {
                    island.expand();
                }
                function collapse(): void {
                    island.collapse();
                }
                function open(tab: string): void {
                    island.openTab(tab);
                }
            }
        }
    }
}
