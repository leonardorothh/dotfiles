import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.components
import qs.config
import qs.services

// Menu of a system tray item, drawn in QML so it follows the shell theme.
// Opens for `ShellState.trayMenuItem`. Submenus drill down in place, with a
// back row on top. Triggering an entry closes the menu.
Rectangle {
    id: root

    readonly property var item: ShellState.trayMenuItem
    // Submenu handles opened on top of the root menu (QsMenuEntry is a handle).
    property var stack: []
    readonly property var currentMenu: stack.length > 0 ? stack[stack.length - 1] : (item?.menu ?? null)
    readonly property string title: {
        const top = root.stack.length > 0 ? root.stack[root.stack.length - 1] : null;
        if (top)
            return root.clean(top.text ?? "");
        const tray = root.item;
        return tray ? (tray.tooltipTitle || tray.title || tray.id || "") : "";
    }
    // Height available to the card; the list scrolls past it.
    property int maxHeight: 240

    readonly property int row: Appearance.island.trayMenuRow
    readonly property int headerHeight: row + Appearance.spacing.xs

    visible: opacity > 0
    opacity: item ? 1 : 0
    scale: item ? 1 : 0.95
    transformOrigin: Item.BottomRight

    width: Appearance.island.trayMenuWidth
    height: Math.min(maxHeight, headerHeight + list.contentHeight + Appearance.spacing.xs * 2)
    radius: Appearance.rounding.large
    color: Colors.surfaceContainer
    border.width: 1
    border.color: Colors.alpha(Colors.border, 0.8)

    // Reset the submenu stack when another item opens. Not `onItemChanged`:
    // the first read of `item` inside a binding would write `stack` mid-way.
    Connections {
        target: ShellState
        function onTrayMenuItemChanged(): void {
            root.stack = [];
        }
    }

    Behavior on opacity {
        NumberAnimation {
            duration: Appearance.anim.fast
        }
    }
    Behavior on scale {
        NumberAnimation {
            duration: Appearance.anim.fast
            easing.type: Appearance.anim.curve
        }
    }

    // DBus menus mark mnemonics with "_" ("__" is a literal underscore).
    function clean(text: string): string {
        return text.replace(/__|_/g, m => m === "__" ? "_" : "");
    }

    function close(): void {
        ShellState.trayMenuItem = null;
    }

    QsMenuOpener {
        id: opener
        menu: root.currentMenu
    }

    // Swallow clicks on the card so the outside-click catcher does not see them.
    MouseArea {
        anchors.fill: parent
    }

    // Header: back arrow inside a submenu, the app title at the root.
    Item {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Appearance.spacing.xs
        height: root.row

        Rectangle {
            anchors.fill: parent
            radius: Appearance.rounding.normal
            color: Colors.foreground
            opacity: backArea.containsMouse ? 0.08 : 0
            visible: root.stack.length > 0
        }

        Row {
            anchors.left: parent.left
            anchors.leftMargin: Appearance.spacing.sm
            anchors.verticalCenter: parent.verticalCenter
            spacing: Appearance.spacing.xs

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.stack.length > 0
                icon: "\u{f0141}" // chevron-left
                color: Colors.foregroundMuted
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                width: header.width - Appearance.spacing.sm * 2 - 20
                text: root.title
                color: Colors.foregroundMuted
                font.pixelSize: Appearance.font.size.small
                font.weight: Appearance.font.weight.semibold
                elide: Text.ElideRight
            }
        }

        MouseArea {
            id: backArea
            anchors.fill: parent
            enabled: root.stack.length > 0
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.stack = root.stack.slice(0, -1)
        }
    }

    ListView {
        id: list
        anchors.top: header.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Appearance.spacing.xs
        anchors.topMargin: 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: opener.children

        delegate: Item {
            id: menuEntry
            required property QsMenuEntry modelData

            width: list.width
            height: modelData.isSeparator ? Appearance.spacing.sm + 1 : root.row

            // Separator
            Rectangle {
                visible: menuEntry.modelData.isSeparator
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Appearance.spacing.sm
                anchors.rightMargin: Appearance.spacing.sm
                height: 1
                color: Colors.alpha(Colors.border, 0.6)
            }

            // Entry
            Item {
                anchors.fill: parent
                visible: !menuEntry.modelData.isSeparator
                opacity: menuEntry.modelData.enabled ? 1 : 0.4

                Rectangle {
                    anchors.fill: parent
                    radius: Appearance.rounding.normal
                    color: Colors.foreground
                    opacity: entryArea.pressed ? 0.16 : (entryArea.containsMouse ? 0.08 : 0)
                }

                // Check box / radio state, or the entry's own icon.
                Item {
                    id: lead
                    anchors.left: parent.left
                    anchors.leftMargin: Appearance.spacing.sm
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16

                    Icon {
                        anchors.centerIn: parent
                        visible: menuEntry.modelData.buttonType !== QsMenuButtonType.None
                        color: menuEntry.modelData.checkState === Qt.Checked ? Colors.primary : Colors.foregroundMuted
                        font.pixelSize: Appearance.font.size.large
                        icon: {
                            const on = menuEntry.modelData.checkState === Qt.Checked;
                            if (menuEntry.modelData.buttonType === QsMenuButtonType.RadioButton)
                                return on ? "\u{f043e}" : "\u{f043d}"; // radiobox-marked / blank
                            return on ? "\u{f0c52}" : "\u{f0131}"; // checkbox-marked / blank
                        }
                    }
                    IconImage {
                        anchors.fill: parent
                        visible: menuEntry.modelData.buttonType === QsMenuButtonType.None && menuEntry.modelData.icon !== ""
                        source: menuEntry.modelData.icon
                        asynchronous: true
                    }
                }

                StyledText {
                    anchors.left: lead.right
                    anchors.leftMargin: Appearance.spacing.sm
                    anchors.right: chevron.left
                    anchors.rightMargin: Appearance.spacing.xs
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.clean(menuEntry.modelData.text)
                    font.pixelSize: Appearance.font.size.normal
                    elide: Text.ElideRight
                }

                Icon {
                    id: chevron
                    anchors.right: parent.right
                    anchors.rightMargin: Appearance.spacing.sm
                    anchors.verticalCenter: parent.verticalCenter
                    visible: menuEntry.modelData.hasChildren
                    width: visible ? implicitWidth : 0
                    icon: "\u{f0142}" // chevron-right
                    color: Colors.foregroundMuted
                }

                MouseArea {
                    id: entryArea
                    anchors.fill: parent
                    enabled: menuEntry.modelData.enabled
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (menuEntry.modelData.hasChildren) {
                            root.stack = root.stack.concat([menuEntry.modelData]);
                        } else {
                            menuEntry.modelData.triggered();
                            root.close();
                        }
                    }
                }
            }
        }
    }
}
