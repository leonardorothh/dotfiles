import QtQuick
import qs.components
import qs.config
import qs.services

// One dock slot: the app (or "all applications") icon, its window dots and
// the name label. The panel places it; `size` follows the magnification.
Item {
    id: root

    property var item: null            // a DockApps item; null for the apps button
    property string position: "bottom" // screen edge of the dock
    property real size: 40             // current icon size
    property int maxSize: 60           // icons are drawn at this size and scaled down
    property bool showLabel: true

    readonly property bool vertical: position !== "bottom"
    readonly property int dots: Math.min(3, item?.windows.length ?? 0)
    readonly property bool hovered: mouse.containsMouse

    signal activated
    signal launched
    signal menuRequested
    // Left drag of an app with a desktop entry; positions in window
    // coordinates.
    signal dragStarted
    signal dragMoved(point at)
    signal dragEnded(point at)

    readonly property bool draggable: (item?.id ?? "") !== ""

    width: size
    height: size

    Item {
        width: root.maxSize
        height: root.maxSize
        scale: root.size / root.maxSize
        transformOrigin: Item.TopLeft

        AppIcon {
            visible: root.item !== null
            size: root.maxSize
            source: root.item ? DockApps.icon(root.item) : ""
            fallback: "\u{f08c6}" // application
        }

        Rectangle {
            visible: root.item === null
            anchors.fill: parent
            radius: Appearance.rounding.normal * 1.4
            color: Colors.alpha(Colors.foreground, 0.1)

            Icon {
                anchors.centerIn: parent
                icon: "\u{f003b}" // apps
                color: Colors.primary
                font.pixelSize: Math.round(root.maxSize * 0.6)
            }
        }
    }

    // Window dots, in the padding between the icon and the screen edge.
    Grid {
        readonly property real off: (Appearance.dock.padding - Appearance.dock.dot) / 2

        x: root.position === "left" ? -off - width : (root.position === "right" ? root.width + off : (root.width - width) / 2)
        y: root.vertical ? (root.height - height) / 2 : root.height + off
        flow: root.vertical ? Grid.TopToBottom : Grid.LeftToRight
        rows: root.vertical ? 3 : 1
        columns: root.vertical ? 1 : 3
        spacing: 2

        Repeater {
            model: root.dots

            Rectangle {
                width: Appearance.dock.dot
                height: width
                radius: width / 2
                color: DockApps.focused(root.item) ? Colors.primary : Colors.foregroundMuted
            }
        }
    }

    Rectangle {
        readonly property int away: Appearance.spacing.sm

        visible: root.showLabel && root.hovered
        x: root.position === "left" ? root.width + away : (root.position === "right" ? -width - away : (root.width - width) / 2)
        y: root.vertical ? (root.height - height) / 2 : -height - away
        width: Math.min(Appearance.dock.labelWidth, label.implicitWidth + Appearance.spacing.md * 2)
        height: Appearance.dock.labelHeight
        radius: Appearance.rounding.small
        color: Colors.alpha(Colors.background, Appearance.island.backgroundOpacity)
        border.width: 1
        border.color: Colors.alpha(Colors.border, 0.6)

        StyledText {
            id: label
            anchors.fill: parent
            anchors.leftMargin: Appearance.spacing.md
            anchors.rightMargin: Appearance.spacing.md
            horizontalAlignment: Text.AlignHCenter
            text: root.item ? DockApps.name(root.item) : "All applications"
            font.pixelSize: Appearance.font.size.small
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        preventStealing: true

        property point from
        property bool moved: false // a drag is not also a click

        onPressed: event => {
            from = mapToItem(null, event.x, event.y);
            moved = false;
        }
        onPositionChanged: event => {
            if (!(pressedButtons & Qt.LeftButton) || !root.draggable)
                return;
            const at = mapToItem(null, event.x, event.y);
            if (!moved && Math.hypot(at.x - from.x, at.y - from.y) < Qt.styleHints.startDragDistance)
                return;
            if (!moved) {
                moved = true;
                root.dragStarted();
            }
            root.dragMoved(at);
        }
        onReleased: event => {
            if (moved)
                root.dragEnded(mapToItem(null, event.x, event.y));
        }
        onCanceled: if (moved)
            root.dragEnded(Qt.point(-1, -1))
        onClicked: event => {
            if (moved)
                return;
            if (event.button === Qt.RightButton)
                root.menuRequested();
            else if (event.button === Qt.MiddleButton)
                root.launched();
            else
                root.activated();
        }
    }
}
