import QtQuick
import Quickshell.Io
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.config
import qs.services

// System tray icons in a horizontal row (Overview tab, right side).
// Clicks follow the StatusNotifierItem convention:
//   left   activate (or the menu, for menu-only items)
//   right  the item's menu, rendered by TrayMenu
//   middle secondary activate
//   wheel  scroll
// Passive items are not dimmed: apps like Spotify always report Passive.
Row {
    id: root

    readonly property int count: repeater.count

    spacing: Appearance.spacing.xs
    layoutDirection: Qt.RightToLeft

    // `qs ipc call tray menu <index>` opens an item's menu (index in
    // registration order), `qs ipc call tray close` closes it.
    IpcHandler {
        target: "tray"
        function menu(index: int): void {
            const items = SystemTray.items.values;
            if (index >= 0 && index < items.length && items[index].hasMenu)
                ShellState.trayMenuItem = items[index];
        }
        function close(): void {
            ShellState.trayMenuItem = null;
        }
    }

    Repeater {
        id: repeater
        model: SystemTray.items

        Item {
            id: entry
            required property SystemTrayItem modelData

            readonly property bool menuOpen: ShellState.trayMenuItem === modelData

            width: Appearance.island.trayHeight - 2
            height: width

            function openMenu(): void {
                if (modelData.hasMenu)
                    ShellState.trayMenuItem = menuOpen ? null : modelData;
            }

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: entry.menuOpen ? Colors.alpha(Colors.primary, 0.18) : Colors.foreground
                opacity: entry.menuOpen ? 1 : (area.pressed ? 0.16 : (area.containsMouse ? 0.08 : 0))

                Behavior on opacity {
                    NumberAnimation {
                        duration: Appearance.anim.fast
                    }
                }
            }

            IconImage {
                anchors.centerIn: parent
                implicitSize: Appearance.island.trayIcon
                source: TrayIcons.source(entry.modelData.icon)
                asynchronous: true
                scale: area.pressed ? 0.88 : 1

                Behavior on scale {
                    NumberAnimation {
                        duration: Appearance.anim.fast
                        easing.type: Appearance.anim.curve
                    }
                }
            }

            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        entry.openMenu();
                    } else if (mouse.button === Qt.MiddleButton) {
                        entry.modelData.secondaryActivate();
                    } else if (entry.modelData.onlyMenu) {
                        entry.openMenu();
                    } else {
                        ShellState.trayMenuItem = null;
                        entry.modelData.activate();
                        ShellState.dashboardDismissed();
                    }
                }
                onWheel: wheel => {
                    const horizontal = wheel.angleDelta.x !== 0;
                    entry.modelData.scroll(horizontal ? wheel.angleDelta.x : wheel.angleDelta.y, horizontal);
                }
            }
        }
    }
}
