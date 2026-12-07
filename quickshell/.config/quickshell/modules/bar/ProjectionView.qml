import QtQuick
import qs.components
import qs.config
import qs.services
import "../../services/DisplayLogic.js" as L

// Projection popup (island mode `projection`): how to use the connected
// screens. Opens for a set of screens never seen and with SUPER+P.
// Left/Right move, Enter picks, Esc closes keeping the screens as they are.
Item {
    id: root

    // Set by the island: true while this view is the one on screen.
    property bool shown: false

    readonly property bool hasPanel: Displays.outputs.some(o => L.isInternal(o.name))
    readonly property var tiles: [
        {
            name: "mirror",
            label: I18n.tr("Mirror"),
            icon: "\u{f179f}",
            needsPanel: true
        },
        {
            name: "extend",
            label: I18n.tr("Extend"),
            icon: "\u{f037a}",
            needsPanel: false
        },
        {
            name: "external",
            label: I18n.tr("External only"),
            icon: "\u{f0379}",
            needsPanel: false
        },
        {
            name: "internal",
            label: I18n.tr("Laptop only"),
            icon: "\u{f0322}",
            needsPanel: true
        }
    ].filter(t => hasPanel || !t.needsPanel)
    readonly property string currentName: Displays.profile ? L.currentChoice(Displays.profile, Displays.outputs) : ""
    property int index: 0

    function reset() {
        index = Math.max(0, tiles.findIndex(t => t.name === currentName));
        if (shown)
            keys.forceActiveFocus();
    }

    onShownChanged: if (shown)
        reset()
    Component.onCompleted: if (shown)
        reset()

    implicitWidth: row.implicitWidth + Appearance.spacing.xl * 2
    implicitHeight: column.implicitHeight + Appearance.spacing.lg * 2

    Item {
        id: keys
        focus: true
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Left) {
                root.index = (root.index + root.tiles.length - 1) % root.tiles.length;
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
                root.index = (root.index + 1) % root.tiles.length;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                Displays.choose(root.tiles[root.index].name);
            } else if (event.key === Qt.Key_Escape) {
                Displays.closePopup();
            } else {
                return;
            }
            event.accepted = true;
        }
    }

    Column {
        id: column
        anchors.centerIn: parent
        spacing: Appearance.spacing.md

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: I18n.tr("Display mode")
            font.pixelSize: Appearance.font.size.large
            font.weight: Appearance.font.weight.semibold
        }

        Row {
            id: row
            spacing: Appearance.spacing.sm

            Repeater {
                model: root.tiles

                Rectangle {
                    id: tile
                    required property var modelData
                    required property int index
                    readonly property bool selected: index === root.index

                    width: Appearance.displays.tile
                    height: Appearance.displays.tile
                    radius: Appearance.rounding.normal
                    color: selected ? Colors.alpha(Colors.primary, 0.18) : (area.containsMouse ? Colors.surfaceBright : Colors.surfaceContainer)
                    border.width: modelData.name === root.currentName ? 1 : 0
                    border.color: Colors.primary

                    Behavior on color {
                        ColorAnimation {
                            duration: Appearance.anim.normal
                        }
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: Appearance.spacing.sm

                        Icon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            icon: tile.modelData.icon
                            color: tile.selected ? Colors.primary : Colors.foreground
                            font.pixelSize: Appearance.displays.tileIcon
                        }
                        StyledText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: tile.modelData.label
                            color: tile.selected ? Colors.primary : Colors.foreground
                            font.pixelSize: Appearance.font.size.small
                        }
                    }

                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.index = tile.index
                        onClicked: Displays.choose(tile.modelData.name)
                    }
                }
            }
        }
    }
}
