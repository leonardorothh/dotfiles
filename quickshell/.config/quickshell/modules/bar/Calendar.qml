import QtQuick
import qs.components
import qs.config
import qs.services

// Compact month calendar. Arrows browse months; clicking the title goes
// back to the current month. Today uses the accent.
Item {
    id: root

    readonly property int cell: 26
    readonly property int headerHeight: 26

    // Month being shown, as an offset from the current month.
    property int offset: 0

    readonly property date today: Time.now
    readonly property date shown: new Date(today.getFullYear(), today.getMonth() + offset, 1)

    // 42 days (6 weeks) starting on the Sunday on or before the 1st.
    readonly property var days: {
        const first = new Date(shown.getFullYear(), shown.getMonth(), 1);
        const start = new Date(first);
        start.setDate(1 - first.getDay());
        const out = [];
        for (let i = 0; i < 42; i++) {
            const d = new Date(start);
            d.setDate(start.getDate() + i);
            out.push(d);
        }
        return out;
    }

    function sameDay(a, b) {
        return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
    }

    implicitWidth: cell * 7
    implicitHeight: headerHeight + cell * 7

    // Header: month and year, arrows.
    Item {
        id: header
        width: parent.width
        height: root.headerHeight

        IconButton {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            size: 24
            icon: "\u{f0141}" // chevron-left
            onClicked: root.offset--
        }

        StyledText {
            anchors.centerIn: parent
            text: root.shown.toLocaleString(I18n.locale, I18n.tr("MMMM yyyy"))
            color: root.offset === 0 ? Colors.foreground : Colors.primary
            font.weight: Appearance.font.weight.semibold

            MouseArea {
                anchors.fill: parent
                enabled: root.offset !== 0
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.offset = 0
            }
        }

        IconButton {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            size: 24
            icon: "\u{f0142}" // chevron-right
            onClicked: root.offset++
        }
    }

    Grid {
        anchors.top: header.bottom
        columns: 7

        // Weekday initials (Sunday first, en_US).
        Repeater {
            model: ["S", "M", "T", "W", "T", "F", "S"]

            StyledText {
                required property string modelData
                width: root.cell
                height: root.cell
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                color: Colors.foregroundMuted
                font.pixelSize: Appearance.font.size.small
                font.weight: Appearance.font.weight.semibold
            }
        }

        Repeater {
            model: root.days

            Item {
                id: day
                required property date modelData
                readonly property bool isToday: root.sameDay(modelData, root.today)
                readonly property bool inMonth: modelData.getMonth() === root.shown.getMonth()

                width: root.cell
                height: root.cell

                Rectangle {
                    anchors.centerIn: parent
                    width: root.cell - 4
                    height: width
                    radius: width / 2
                    color: Colors.primary
                    visible: day.isToday
                }

                StyledText {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    text: day.modelData.getDate()
                    color: day.isToday ? Colors.onAccent : (day.inMonth ? Colors.foreground : Colors.alpha(Colors.foregroundMuted, 0.5))
                    font.pixelSize: Appearance.font.size.small
                    font.weight: day.isToday ? Appearance.font.weight.bold : Appearance.font.weight.medium
                    font.features: { "tnum": 1 }
                }
            }
        }
    }
}
