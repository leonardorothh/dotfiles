import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.modules.capture
import qs.services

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
            // Room for the notch corners, plus slack for the spring overshoot
            // of the morph animation.
            implicitWidth: Appearance.island.maxWidth + Appearance.island.earSize * 2 + Appearance.s(40)
            implicitHeight: Appearance.island.gap + Appearance.island.maxHeight + 20
            exclusiveZone: Appearance.island.gap + Appearance.island.pillHeight
            color: "transparent"

            WlrLayershell.namespace: "atol-bar"
            WlrLayershell.layer: WlrLayer.Top
            // Take the keyboard only while open (Esc closes; the launcher types
            // into its search). OnDemand, not Exclusive: switching to Exclusive
            // remaps the surface and clears the focus grab at once. The grab
            // itself hands the keyboard to the panel.
            // The control center is the exception: it holds the keyboard itself
            // (no grab), so Esc works at once and screenshot tools keep it open.
            WlrLayershell.keyboardFocus: island.dashboardOpen ? WlrKeyboardFocus.Exclusive : (island.interactive ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None)

            mask: Region {
                item: island
            }

            // Esc closes an open tray menu first, then the expanded island.
            Item {
                anchors.fill: parent
                focus: island.dashboardOpen
                Keys.onEscapePressed: {
                    if (ShellState.trayMenuItem)
                        ShellState.trayMenuItem = null;
                    else
                        island.collapse();
                }
            }

            Island {
                id: island
                screenName: panel.modelData.name
                anchors.top: parent.top
                anchors.topMargin: Appearance.island.gap
                anchors.horizontalCenter: parent.horizontalCenter
            }

            // Settings > Displays > Identify: the screen's name, big.
            IdentifyOverlay {
                target: panel.modelData
            }

            // Alerts also show over fullscreen windows.
            AlertOverlay {
                target: panel.modelData
                active: island.alertOpen
            }

            // The recording indicator over fullscreen windows.
            RecordOverlay {
                target: panel.modelData
            }

            // Notification popups over fullscreen windows, when allowed.
            NotificationOverlay {
                target: panel.modelData
                active: island.notificationOverFullscreen
                notification: island.notification
                onDismissed: island.popupOverFullscreen = false
            }

            // Click outside closes the launcher and the other open states
            // through a focus grab. A password prompt stays (collapse ignores
            // it); clicking its field takes the keyboard back.
            HyprlandFocusGrab {
                id: focusGrab
                windows: [panel]
                onCleared: island.collapse()
                Component.onCompleted: panel.armGrab()
            }

            // A new grab on every mode change, one turn later: the keyboard
            // focus of the surface settles first.
            function armGrab() {
                focusGrab.active = false;
                Qt.callLater(() => focusGrab.active = island.interactive && !island.dashboardOpen);
            }
            Connections {
                target: island
                function onModeChanged() {
                    panel.armGrab();
                }
            }

            // The control center closes on a real click outside it instead.
            Variants {
                model: island.dashboardOpen ? Quickshell.screens : []

                ClickCatcher {
                    hole: modelData === panel.modelData ? Qt.rect((modelData.width - island.width) / 2, Appearance.island.gap, island.width, island.height) : Qt.rect(0, 0, 0, 0)
                    onClicked: island.collapse()
                }
            }

            // The dock's "all applications" button.
            Connections {
                target: ShellState
                function onLauncherRequested(screen) {
                    if (screen === panel.modelData)
                        island.openLauncher(0);
                }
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

            // `qs ipc call switcher toggle wallpaper` (SUPER+W, SUPER+SHIFT+W).
            IpcHandler {
                target: "switcher"
                function toggle(tab: string): void {
                    island.toggleSwitcher(tab.toLowerCase() === "theme" ? 1 : 0);
                }
                function open(tab: string): void {
                    island.openSwitcher(tab.toLowerCase() === "theme" ? 1 : 0);
                }
                function close(): void {
                    if (island.switcherOpen)
                        island.collapse();
                }
            }

            // `qs ipc call launcher toggle` (SUPER+R), `qs ipc call launcher open emoji`.
            IpcHandler {
                target: "launcher"
                function toggle(): void {
                    island.toggleLauncher();
                }
                function open(tab: string): void {
                    island.openLauncher(Math.max(0, ["apps", "calculator", "emoji", "clipboard", "actions", "reminder"].indexOf(tab.toLowerCase())));
                }
                function close(): void {
                    island.collapse();
                }
            }
        }
    }
}
