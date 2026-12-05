import QtQuick
import qs.config

// One carousel entry. The content is laid out at full size and scaled, so
// images do not reload while it grows. Clicking a side entry asks for the
// focus; clicking the selected one activates it.
Item {
    id: root

    required property int index
    default property alias content: holder.data
    readonly property Carousel view: ListView.view
    readonly property bool selected: ListView.isCurrentItem

    width: holder.width * holder.scale
    height: Appearance.switcher.itemHeight

    Item {
        id: holder
        anchors.centerIn: parent
        width: Appearance.switcher.itemWidth
        height: Appearance.switcher.itemHeight
        scale: root.selected ? 1 : Appearance.switcher.sideScale
        opacity: root.selected ? 1 : 0.6

        Behavior on scale {
            enabled: root.view && !root.view.instant
            NumberAnimation {
                duration: Appearance.anim.normal
                easing.type: Appearance.anim.curve
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Appearance.anim.fast
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.selected ? root.view.activated() : root.view.focusRequested(root.index)
    }
}
