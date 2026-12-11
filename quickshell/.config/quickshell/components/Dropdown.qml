import QtQuick
import QtQuick.Controls
import qs.components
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
    property bool tabStop: TabNav.inside(root)

    signal selected(string value)

    property bool _byMouse: false

    implicitWidth: 200
    implicitHeight: 28
    activeFocusOnTab: tabStop

    Keys.onPressed: event => {
        if (tabStop && [Qt.Key_Space, Qt.Key_Return, Qt.Key_Enter, Qt.Key_Down].includes(event.key)) {
            _byMouse = false;
            popup.open();
            event.accepted = true;
        }
    }

    function pick(value) {
        selected(value);
        popup.close();
        // Back to the button, without a ring after a mouse pick.
        if (tabStop)
            _byMouse ? ring.byMouse() : forceActiveFocus();
    }

    FocusRing {
        id: ring
        radius: Appearance.rounding.normal * 0.8 + 3
    }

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
            onClicked: {
                root._byMouse = true;
                if (root.tabStop)
                    ring.byMouse();
                popup.opened ? popup.close() : popup.open();
            }
        }
    }

    Popup {
        id: popup

        // Measured on opening: with too little room under the button the list
        // opens above it, and it never reaches past the window.
        property bool upward: false
        property real room: root.popupHeight
        readonly property real wanted: Math.min(root.popupHeight, (root.searchable ? 40 : 0) + Math.max(28, list.contentHeight) + 12)
        // The page the button is on: scrolling it closes the list, which
        // would otherwise float away from its button.
        property Item scroller: null
        Connections {
            target: popup.scroller
            enabled: popup.opened
            function onContentYChanged() {
                popup.close();
            }
        }

        onAboutToShow: {
            let p = root.parent;
            while (p && p.flickableDirection === undefined)
                p = p.parent;
            scroller = p;
            const top = root.mapToItem(null, 0, 0).y;
            const windowHeight = root.Window.height;
            if (windowHeight <= 0) {
                upward = false;
                room = root.popupHeight;
                return;
            }
            const below = windowHeight - top - root.height - 12;
            upward = below < wanted && top - 12 > below;
            room = Math.max(120, upward ? top - 12 : below);
        }

        y: upward ? -height - 4 : root.height + 4
        width: root.width
        height: Math.min(wanted, room)
        padding: 6
        focus: true
        // A press on the button itself is left to the button, which closes
        // the list; "outside" would close it and the click open it again.
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent

        onOpened: {
            filter.text = "";
            if (root.searchable)
                filter.forceActiveFocus();
            else if (root.tabStop)
                list.forceActiveFocus();
            list.currentIndex = Math.max(0, list.model.indexOf(root.current));
            list.positionViewAtIndex(list.currentIndex, ListView.Center);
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
                    // The list is driven from the filter.
                    onTextChanged: list.currentIndex = 0
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
                            list.currentIndex = Math.max(0, Math.min(list.count - 1, list.currentIndex + (event.key === Qt.Key_Down ? 1 : -1)));
                            list.positionViewAtIndex(list.currentIndex, ListView.Contain);
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            if (list.count > 0)
                                root.pick(list.model[Math.max(0, list.currentIndex)]);
                        } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                            popup.close();
                        } else {
                            return;
                        }
                        event.accepted = true;
                    }

                    StyledText {
                        anchors.fill: parent
                        visible: filter.text === ""
                        text: I18n.tr("Filter")
                        color: Colors.foregroundMuted
                    }
                }
            }

            StyledText {
                visible: list.count === 0
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: I18n.tr("No results")
                color: Colors.foregroundMuted
            }

            ListView {
                id: list
                width: parent.width
                height: popup.height - popup.padding * 2 - (root.searchable ? 34 : 0)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                // Keyboard: arrows move, Enter or Space picks, Esc or Tab leaves.
                Keys.onPressed: event => {
                    if ([Qt.Key_Space, Qt.Key_Return, Qt.Key_Enter].includes(event.key)) {
                        root.pick(model[currentIndex]);
                    } else if ([Qt.Key_Escape, Qt.Key_Tab, Qt.Key_Backtab].includes(event.key)) {
                        popup.close();
                        root.forceActiveFocus();
                    } else {
                        return;
                    }
                    event.accepted = true;
                }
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
                    color: modelData === root.current ? Colors.alpha(Colors.primary, 0.22) : (rowArea.containsMouse || ((list.activeFocus || filter.activeFocus) && ListView.isCurrentItem) ? Colors.alpha(Colors.foreground, 0.08) : "transparent")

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
                        onClicked: root.pick(row.modelData)
                    }
                }
            }
        }
    }
}
