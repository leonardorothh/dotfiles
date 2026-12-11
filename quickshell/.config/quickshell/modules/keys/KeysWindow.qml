import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.components
import qs.config
import qs.services
import "../../services/KeysLogic.js" as Logic

// Keyboard shortcuts on screen (SUPER+K): every bind in force, the user's
// changes included, grouped by area, with a search field. Esc or a click
// outside closes it.
//
// qs ipc call keys toggle | open | close
Scope {
    id: root

    property bool open: false

    function show() {
        if (!Session.locked)
            open = true;
    }

    IpcHandler {
        target: "keys"
        function toggle(): void {
            root.open ? root.open = false : root.show();
        }
        function open(): void {
            root.show();
        }
        function close(): void {
            root.open = false;
        }
    }

    Connections {
        target: Session
        function onLockedChanged() {
            if (Session.locked)
                root.open = false;
        }
    }

    LazyLoader {
        active: root.open

        PanelWindow {
            id: window

            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            WlrLayershell.namespace: "rice-keys"

            readonly property int columnCount: card.width > 1000 ? 3 : card.width > 660 ? 2 : 1
            readonly property var shown: {
                const words = search.text.toLowerCase().split(/\s+/).filter(w => w);
                const all = Logic.rows(Input.shortcuts);
                if (words.length === 0)
                    return all;
                return all.filter(r => {
                    const hay = (I18n.tr(r.name) + " " + r.name + " " + I18n.tr(r.category) + " " + r.combos.join(" ")).toLowerCase(); // i18n-dynamic: bind names
                    return words.every(w => hay.includes(w));
                });
            }
            readonly property var layoutColumns: Logic.columns(Logic.groups(shown), columnCount)

            Rectangle {
                anchors.fill: parent
                color: Colors.alpha(Colors.shadow, 0.55)

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.open = false
                }
            }

            Rectangle {
                id: card
                anchors.centerIn: parent
                width: Math.min(parent.width - 80, 1220)
                height: Math.min(parent.height - 60, 860)
                radius: Appearance.island.expandedRadius
                color: Colors.alpha(Colors.background, 0.98)
                border.width: 1
                border.color: Colors.alpha(Colors.border, 0.6)

                // Clicks on the card stay here.
                MouseArea {
                    anchors.fill: parent
                }

                StyledText {
                    id: title
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.margins: Appearance.spacing.xl
                    text: I18n.tr("Keyboard shortcuts")
                    font.family: Appearance.font.display
                    font.pixelSize: Appearance.font.size.large + 2
                    font.weight: Appearance.font.weight.semibold
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: Appearance.spacing.xl
                    anchors.verticalCenter: title.verticalCenter
                    width: 280
                    height: 32
                    radius: height / 2
                    color: Colors.alpha(Colors.foreground, 0.07)

                    Icon {
                        id: glass
                        anchors.left: parent.left
                        anchors.leftMargin: Appearance.spacing.md
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "\u{f0349}" // magnify
                        color: Colors.foregroundMuted
                    }
                    TextInput {
                        id: search
                        anchors.left: glass.right
                        anchors.leftMargin: Appearance.spacing.sm
                        anchors.right: parent.right
                        anchors.rightMargin: Appearance.spacing.md
                        anchors.verticalCenter: parent.verticalCenter
                        color: Colors.foreground
                        selectionColor: Colors.alpha(Colors.primary, 0.4)
                        font.family: Appearance.font.text
                        font.pixelSize: Appearance.font.size.normal
                        clip: true
                        focus: true
                        Component.onCompleted: forceActiveFocus()
                        Keys.onEscapePressed: text !== "" ? text = "" : root.open = false
                        Keys.onPressed: event => {
                            const page = flick.height - 40;
                            if (event.key === Qt.Key_Down || event.key === Qt.Key_PageDown)
                                flick.scrollBy(event.key === Qt.Key_Down ? 60 : page);
                            else if (event.key === Qt.Key_Up || event.key === Qt.Key_PageUp)
                                flick.scrollBy(event.key === Qt.Key_Up ? -60 : -page);
                            else
                                return;
                            event.accepted = true;
                        }

                        StyledText {
                            visible: search.text === ""
                            text: I18n.tr("Search shortcuts")
                            color: Colors.foregroundMuted
                        }
                    }
                }

                Flickable {
                    id: flick
                    anchors.top: title.bottom
                    anchors.topMargin: Appearance.spacing.lg
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: footer.top
                    anchors.leftMargin: Appearance.spacing.xl
                    anchors.rightMargin: Appearance.spacing.xl
                    clip: true
                    contentWidth: width
                    contentHeight: columnsRow.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    function scrollBy(dy) {
                        contentY = Math.max(0, Math.min(Math.max(0, contentHeight - height), contentY + dy));
                    }
                    onContentHeightChanged: contentY = 0

                    Row {
                        id: columnsRow
                        width: flick.width
                        spacing: Appearance.spacing.xl

                        Repeater {
                            model: window.layoutColumns

                            Column {
                                id: column
                                required property var modelData
                                width: (columnsRow.width - columnsRow.spacing * (window.columnCount - 1)) / window.columnCount
                                spacing: Appearance.spacing.lg

                                Repeater {
                                    model: column.modelData

                                    Column {
                                        id: group
                                        required property var modelData
                                        width: parent.width
                                        spacing: Appearance.spacing.xs + 2

                                        StyledText {
                                            text: I18n.tr(group.modelData.category) // i18n-dynamic: bind categories
                                            color: Colors.primary
                                            font.weight: Appearance.font.weight.semibold
                                        }

                                        Repeater {
                                            model: group.modelData.rows

                                            Item {
                                                id: line
                                                required property var modelData
                                                width: parent.width
                                                height: Math.max(name.implicitHeight, chips.implicitHeight)

                                                StyledText {
                                                    id: name
                                                    anchors.left: parent.left
                                                    anchors.right: chips.left
                                                    anchors.rightMargin: Appearance.spacing.sm
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: I18n.tr(line.modelData.name) // i18n-dynamic: bind names
                                                    elide: Text.ElideRight
                                                    maximumLineCount: 1
                                                    font.pixelSize: Appearance.font.size.small + 1
                                                }
                                                // One chip row per way of doing it,
                                                // stacked: they rarely fit side by side.
                                                Column {
                                                    id: chips
                                                    anchors.right: parent.right
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    spacing: 2

                                                    Repeater {
                                                        model: line.modelData.combos.slice(0, 2)

                                                        KeyChips {
                                                            required property string modelData
                                                            anchors.right: parent?.right
                                                            keys: modelData
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                ScrollBar {
                    anchors.top: flick.top
                    anchors.bottom: flick.bottom
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    flickable: flick
                }

                StyledText {
                    anchors.centerIn: flick
                    visible: window.shown.length === 0
                    text: I18n.tr("No shortcuts match “%1”").arg(search.text)
                    color: Colors.foregroundMuted
                }

                Item {
                    id: footer
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: Appearance.spacing.xl
                    anchors.rightMargin: Appearance.spacing.xl
                    height: 52

                    StyledText {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.tr("Esc closes · arrows scroll")
                        color: Colors.foregroundMuted
                        font.pixelSize: Appearance.font.size.small
                    }
                    PillButton {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.tr("Change shortcuts")
                        icon: "\u{f03eb}" // pencil
                        onClicked: {
                            root.open = false;
                            Quickshell.execDetached(["qs", "ipc", "call", "settings", "open", "shortcuts"]);
                        }
                    }
                }
            }
        }
    }
}
