import QtQuick
import qs.components
import qs.config
import qs.services

// A frosted pill that opens a short list above itself. No popup and no focus
// change: the password field keeps the keyboard.
Item {
    id: root

    property string icon: ""
    property string text: ""
    // Labels; empty = the pill only emits `clicked`.
    property var entries: []
    property int currentIndex: -1
    property bool open: false

    signal picked(int index)
    signal clicked

    implicitWidth: pill.width
    implicitHeight: pill.height

    // Light themes: a solid surface under the dark text.
    readonly property color base: Colors.isLight ? Colors.alpha(Colors.background, Appearance.lock.lightCard) : Colors.alpha(Colors.foreground, 0.12)

    Rectangle {
        id: pill
        width: row.implicitWidth + Appearance.spacing.lg * 2
        height: Appearance.lock.powerButton
        radius: height / 2
        color: root.base
        border.width: 1
        border.color: Colors.alpha(Colors.foreground, area.containsMouse || root.open ? 0.35 : 0.18)

        Row {
            id: row
            anchors.centerIn: parent
            spacing: Appearance.spacing.sm

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                icon: root.icon
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.text
                textFormat: Text.PlainText
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (root.entries.length > 0)
                    root.open = !root.open;
                else
                    root.clicked();
            }
        }
    }

    Rectangle {
        anchors.bottom: pill.top
        anchors.bottomMargin: Appearance.spacing.sm
        visible: root.open
        width: Math.max(pill.width, list.implicitWidth + Appearance.spacing.xs * 2)
        height: list.implicitHeight + Appearance.spacing.xs * 2
        radius: Appearance.rounding.normal
        color: Colors.surface
        border.width: 1
        border.color: Colors.alpha(Colors.border, 0.6)

        Column {
            id: list
            anchors.centerIn: parent

            Repeater {
                model: root.entries

                Rectangle {
                    id: entry
                    required property string modelData
                    required property int index

                    implicitWidth: label.implicitWidth + Appearance.spacing.md * 2
                    width: Math.max(implicitWidth, pill.width - Appearance.spacing.xs * 2)
                    height: Appearance.lock.fieldHeight
                    radius: Appearance.rounding.small
                    color: index === root.currentIndex ? Colors.alpha(Colors.primary, 0.22) : (entryArea.containsMouse ? Colors.alpha(Colors.foreground, 0.08) : "transparent")

                    StyledText {
                        id: label
                        anchors.left: parent.left
                        anchors.leftMargin: Appearance.spacing.md
                        anchors.verticalCenter: parent.verticalCenter
                        text: entry.modelData
                        textFormat: Text.PlainText
                    }
                    MouseArea {
                        id: entryArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.open = false;
                            root.picked(entry.index);
                        }
                    }
                }
            }
        }
    }
}
