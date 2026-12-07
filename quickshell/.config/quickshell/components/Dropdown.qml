import QtQuick
import QtQuick.Controls
import qs.config
import qs.services

// Pick one string out of a list: a button showing the value, opening a
// popup list with a filter field (long lists like font families). Each
// entry can be drawn in its own font (`previewFont`).
Item {
    id: root

    property var model: []        // strings
    property string current: ""
    property bool previewFont: false
    property bool searchable: model.length > 8
    property int popupHeight: 280

    signal selected(string value)

    implicitWidth: 200
    implicitHeight: 28

    Rectangle {
        anchors.fill: parent
        radius: Appearance.rounding.normal * 0.8
        color: area.containsMouse || popup.opened ? Colors.alpha(Colors.foreground, 0.12) : Colors.alpha(Colors.foreground, 0.07)

        StyledText {
            anchors.left: parent.left
            anchors.leftMargin: Appearance.spacing.sm + 2
            anchors.right: chevron.left
            anchors.verticalCenter: parent.verticalCenter
            text: root.current
            font.family: root.previewFont ? root.current : Appearance.font.text
        }
        Icon {
            id: chevron
            anchors.right: parent.right
            anchors.rightMargin: Appearance.spacing.sm
            anchors.verticalCenter: parent.verticalCenter
            icon: "\u{f0140}" // chevron-down
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.normal
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: popup.opened ? popup.close() : popup.open()
        }
    }

    Popup {
        id: popup
        y: root.height + 4
        width: root.width
        height: Math.min(root.popupHeight, (root.searchable ? 40 : 0) + list.contentHeight + 12)
        padding: 6
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        onOpened: {
            filter.text = "";
            if (root.searchable)
                filter.forceActiveFocus();
            list.positionViewAtIndex(Math.max(0, list.model.indexOf(root.current)), ListView.Center);
        }

        background: Rectangle {
            radius: Appearance.rounding.normal
            color: Colors.surface
            border.width: 1
            border.color: Colors.alpha(Colors.border, 0.6)
        }

        contentItem: Column {
            spacing: 4

            Rectangle {
                visible: root.searchable
                width: parent.width
                height: 30
                radius: Appearance.rounding.small
                color: Colors.alpha(Colors.foreground, 0.07)

                TextInput {
                    id: filter
                    anchors.fill: parent
                    anchors.leftMargin: Appearance.spacing.sm
                    anchors.rightMargin: Appearance.spacing.sm
                    verticalAlignment: TextInput.AlignVCenter
                    color: Colors.foreground
                    font.family: Appearance.font.text
                    font.pixelSize: Appearance.font.size.normal
                    clip: true
                    Keys.onReturnPressed: if (list.count > 0) {
                        root.selected(list.model[0]);
                        popup.close();
                    }

                    StyledText {
                        anchors.fill: parent
                        visible: filter.text === ""
                        text: I18n.tr("Filter")
                        color: Colors.foregroundMuted
                    }
                }
            }

            ListView {
                id: list
                width: parent.width
                height: popup.height - popup.padding * 2 - (root.searchable ? 34 : 0)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: {
                    const q = filter.text.trim().toLowerCase();
                    return q ? root.model.filter(m => m.toLowerCase().includes(q)) : root.model;
                }

                delegate: Rectangle {
                    id: row
                    required property string modelData
                    width: list.width
                    height: 28
                    radius: Appearance.rounding.small
                    color: modelData === root.current ? Colors.alpha(Colors.primary, 0.22) : (rowArea.containsMouse ? Colors.alpha(Colors.foreground, 0.08) : "transparent")

                    StyledText {
                        anchors.left: parent.left
                        anchors.leftMargin: Appearance.spacing.sm
                        anchors.right: parent.right
                        anchors.rightMargin: Appearance.spacing.sm
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData
                        font.family: root.previewFont ? row.modelData : Appearance.font.text
                    }
                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.selected(row.modelData);
                            popup.close();
                        }
                    }
                }
            }
        }
    }
}
