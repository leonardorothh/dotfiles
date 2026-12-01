import QtQuick
import qs.components
import qs.config
import qs.services

// One result row: leading visual, title, optional dimmer subtitle and an
// optional trailing item (e.g. a delete button).
Item {
    id: root

    property string title: ""
    property string subtitle: ""
    property bool selected: ListView.isCurrentItem
    default property alias leading: leadingHolder.data
    property alias trailing: trailingHolder.data
    property int leadingWidth: Appearance.launcher.iconSize
    readonly property bool hovered: area.containsMouse

    signal clicked

    width: ListView.view ? ListView.view.width : implicitWidth
    implicitHeight: Appearance.launcher.rowHeight

    // Hover feedback (the selection itself is the list highlight).
    Rectangle {
        anchors.fill: parent
        radius: Appearance.rounding.normal
        color: Colors.foreground
        opacity: area.containsMouse && !root.selected ? 0.04 : 0
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }

    Item {
        id: leadingHolder
        anchors.left: parent.left
        anchors.leftMargin: Appearance.spacing.md + 2
        anchors.verticalCenter: parent.verticalCenter
        width: root.leadingWidth
        height: childrenRect.height
    }

    Column {
        anchors.left: leadingHolder.right
        anchors.leftMargin: Appearance.spacing.md
        anchors.right: trailingHolder.left
        anchors.rightMargin: Appearance.spacing.sm
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        StyledText {
            width: parent.width
            text: root.title
            font.weight: Appearance.font.weight.semibold
            maximumLineCount: 1
        }
        StyledText {
            width: parent.width
            visible: root.subtitle !== ""
            text: root.subtitle
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small
            font.weight: Appearance.font.weight.regular
            maximumLineCount: 1
        }
    }

    Item {
        id: trailingHolder
        anchors.right: parent.right
        anchors.rightMargin: Appearance.spacing.sm
        anchors.verticalCenter: parent.verticalCenter
        width: childrenRect.width
        height: childrenRect.height
    }
}
