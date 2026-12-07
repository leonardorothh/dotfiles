import QtQuick
import qs.components
import qs.config
import qs.services

// Keep or revert a risky display change (island mode `displayConfirm`,
// services/Displays.qml `pending`). No answer reverts when the countdown
// ends. Enter keeps, Esc reverts.
Item {
    id: root

    // Set by the island: true while this view is the one on screen.
    property bool shown: false

    onShownChanged: if (shown)
        keys.forceActiveFocus()
    Component.onCompleted: if (shown)
        keys.forceActiveFocus()

    implicitWidth: Appearance.auth.width
    implicitHeight: column.implicitHeight + Appearance.spacing.lg * 2

    Item {
        id: keys
        focus: true
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                Displays.keep();
            } else if (event.key === Qt.Key_Escape) {
                Displays.revert();
            } else {
                return;
            }
            event.accepted = true;
        }
    }

    Column {
        id: column
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Appearance.spacing.lg
        anchors.leftMargin: Appearance.spacing.xl
        anchors.rightMargin: Appearance.spacing.xl
        spacing: Appearance.spacing.md

        Row {
            width: parent.width
            spacing: Appearance.spacing.md

            Rectangle {
                id: badge
                anchors.verticalCenter: parent.verticalCenter
                width: Appearance.auth.iconSize
                height: width
                radius: width / 2
                color: Colors.alpha(Colors.primary, 0.18)

                Icon {
                    anchors.centerIn: parent
                    icon: "\u{f0379}"
                    color: Colors.primary
                    font.pixelSize: Appearance.font.size.large + 2
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - badge.width - parent.spacing
                spacing: 2

                StyledText {
                    width: parent.width
                    text: I18n.tr("Keep these display settings?")
                    font.pixelSize: Appearance.font.size.large
                    font.weight: Appearance.font.weight.semibold
                }
                StyledText {
                    width: parent.width
                    text: I18n.tr("Reverting in %1 s").arg(Displays.secondsLeft)
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small + 1
                }
            }
        }

        ProgressLine {
            width: parent.width
            value: Displays.secondsLeft / Displays.confirmSeconds
        }

        Row {
            anchors.right: parent.right
            spacing: Appearance.spacing.sm

            PillButton {
                text: I18n.tr("Revert")
                onClicked: Displays.revert()
            }
            PillButton {
                text: I18n.tr("Keep")
                highlighted: true
                onClicked: Displays.keep()
            }
        }
    }
}
