import QtQuick
import qs.components
import qs.config
import qs.services

// Emoji tab: grid searched by English name. Arrows move in two dimensions,
// Enter copies the emoji.
Item {
    id: root

    property string query: ""
    readonly property string placeholder: I18n.tr("Search emoji...")
    readonly property int columns: Config.launcher.emojiColumns
    readonly property var current: grid.currentIndex >= 0 ? grid.model[grid.currentIndex] : null

    signal done

    function reset() {
        grid.currentIndex = grid.count > 0 ? 0 : -1;
        grid.positionViewAtBeginning();
    }
    function move(dx, dy) {
        if (grid.count === 0)
            return;
        grid.currentIndex = Math.max(0, Math.min(grid.count - 1, grid.currentIndex + dx + dy * columns));
    }
    function activate() {
        if (!current)
            return;
        Clipboard.copyText(current.char);
        done();
    }
    function removeCurrent() {
        return false;
    }

    implicitWidth: Appearance.launcher.width
    implicitHeight: Appearance.launcher.listHeight

    GridView {
        id: grid
        anchors.top: parent.top
        anchors.bottom: footer.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.columns * Appearance.launcher.emojiCell
        cellWidth: Appearance.launcher.emojiCell
        cellHeight: Appearance.launcher.emojiCell
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: false
        highlightMoveDuration: Appearance.anim.fast
        model: Emoji.query(root.query)
        onModelChanged: root.reset()

        highlight: Rectangle {
            width: grid.cellWidth
            height: grid.cellHeight
            radius: Appearance.rounding.normal
            color: Colors.alpha(Colors.primary, 0.2)
            border.width: 1
            border.color: Colors.alpha(Colors.primary, 0.6)
        }

        delegate: Item {
            id: cell
            required property var modelData
            required property int index

            width: grid.cellWidth
            height: grid.cellHeight

            Rectangle {
                anchors.fill: parent
                radius: Appearance.rounding.normal
                color: Colors.foreground
                opacity: cellArea.containsMouse ? 0.06 : 0
            }
            Text {
                anchors.centerIn: parent
                text: cell.modelData.char
                font.family: Appearance.launcher.emojiFont
                font.pixelSize: Appearance.launcher.emojiSize
                scale: cellArea.pressed ? 0.85 : 1
            }
            MouseArea {
                id: cellArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    grid.currentIndex = cell.index;
                    root.activate();
                }
            }
        }
    }

    // Name of the selected emoji.
    Item {
        id: footer
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: 26

        StyledText {
            anchors.centerIn: parent
            width: parent.width - Appearance.spacing.xl * 2
            horizontalAlignment: Text.AlignHCenter
            text: root.current ? root.current.name + "  ·  " + root.current.group : (Emoji.all.length === 0 ? I18n.tr("Loading emoji...") : I18n.tr("No emoji match “%1”").arg(root.query))
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small
            font.weight: Appearance.font.weight.regular
        }
    }
}
