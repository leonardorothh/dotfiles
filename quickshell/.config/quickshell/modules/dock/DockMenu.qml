import QtQuick
import qs.components
import qs.config
import qs.services

// Right click menu of a dock icon: pin or unpin, new window, close.
Rectangle {
    id: root

    property var item: null // a DockApps item

    signal chosen

    readonly property var entries: {
        // The actions keep their own reference: a click closes the menu,
        // which clears `item`, before it runs one.
        const target = item;
        if (!target)
            return [];
        const out = [];
        if (DockApps.entry(target)) {
            out.push(target.pinned ? {
                label: I18n.tr("Unpin"),
                icon: "\u{f0404}", // pin-off
                run: () => DockApps.unpin(target.id)
            } : {
                label: I18n.tr("Pin to dock"),
                icon: "\u{f0403}", // pin
                run: () => DockApps.pin(target.id)
            });
            out.push({
                label: I18n.tr("New window"),
                icon: "\u{f0415}", // plus
                run: () => DockApps.launchNew(target)
            });
        }
        if (target.windows.length > 0)
            out.push({
                label: target.windows.length > 1 ? I18n.tr("Close all windows") : I18n.tr("Close"),
                icon: "\u{f0156}", // close
                run: () => DockApps.closeAll(target)
            });
        return out;
    }

    width: Appearance.dock.menuWidth
    height: column.height + Appearance.spacing.xs * 2
    radius: Appearance.rounding.normal
    color: Colors.alpha(Colors.background, Appearance.island.backgroundOpacity)
    border.width: 1
    border.color: Colors.alpha(Colors.border, 0.6)

    Column {
        id: column
        x: Appearance.spacing.xs
        y: Appearance.spacing.xs
        width: parent.width - x * 2

        Repeater {
            model: root.entries

            Rectangle {
                id: row

                required property var modelData

                width: column.width
                height: Appearance.dock.menuRow
                radius: Appearance.rounding.small
                color: Colors.alpha(Colors.foreground, area.containsMouse ? 0.08 : 0)

                Icon {
                    id: glyph
                    anchors.left: parent.left
                    anchors.leftMargin: Appearance.spacing.sm
                    anchors.verticalCenter: parent.verticalCenter
                    icon: row.modelData.icon
                }
                StyledText {
                    anchors.left: glyph.right
                    anchors.leftMargin: Appearance.spacing.sm
                    anchors.right: parent.right
                    anchors.rightMargin: Appearance.spacing.sm
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.label
                    font.pixelSize: Appearance.font.size.small
                }
                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        // Close first: the action may remove the item.
                        const run = row.modelData.run;
                        root.chosen();
                        run();
                    }
                }
            }
        }
    }
}
