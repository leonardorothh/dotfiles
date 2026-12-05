import QtQuick
import qs.components
import qs.config
import qs.services

// One notification in the control center list: summary, age, body, the
// app's action buttons and a dismiss button. Clicking the card runs the
// app's "default" action when it has one.
Rectangle {
    id: root

    required property var notification

    readonly property bool critical: Notifs.isCritical(notification)
    readonly property var actions: (notification.actions ?? []).filter(a => a.identifier !== "default")
    readonly property var defaultAction: (notification.actions ?? []).find(a => a.identifier === "default") ?? null

    implicitHeight: content.implicitHeight + Appearance.spacing.sm * 2
    radius: Appearance.rounding.normal
    color: Colors.alpha(Colors.foreground, cardHover.hovered && root.defaultAction ? 0.08 : 0.05)
    border.width: critical ? 1 : 0
    border.color: Colors.alpha(Colors.red, 0.6)

    Behavior on color {
        ColorAnimation {
            duration: Appearance.anim.fast
        }
    }

    HoverHandler {
        id: cardHover
    }

    MouseArea {
        id: cardArea
        anchors.fill: parent
        cursorShape: root.defaultAction ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (!root.defaultAction)
                return;
            ShellState.dashboardDismissed();
            root.defaultAction.invoke();
        }
    }

    Column {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Appearance.spacing.sm
        spacing: 2

        Item {
            width: parent.width
            height: summary.implicitHeight

            StyledText {
                id: summary
                anchors.left: parent.left
                anchors.right: age.left
                anchors.rightMargin: Appearance.spacing.xs
                text: root.notification.summary
                font.weight: Appearance.font.weight.semibold
            }
            StyledText {
                id: age
                anchors.right: parent.right
                anchors.rightMargin: close.width
                visible: !cardHover.hovered
                text: Notifs.age(root.notification, Time.now)
                color: Colors.foregroundMuted
                font.pixelSize: Appearance.font.size.small
            }
            IconButton {
                id: close
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                size: 20
                iconSize: 12
                icon: "\u{f0156}" // close
                color: Colors.foregroundMuted
                opacity: cardHover.hovered ? 1 : 0
                onClicked: root.notification.dismiss()
            }
        }

        StyledText {
            width: parent.width
            visible: text !== ""
            text: root.notification.body
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 2
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small
        }

        Flow {
            width: parent.width
            visible: root.actions.length > 0
            topPadding: Appearance.spacing.xs
            spacing: Appearance.spacing.xs

            Repeater {
                model: root.actions

                Rectangle {
                    id: action
                    required property var modelData
                    width: label.implicitWidth + Appearance.spacing.md * 2
                    height: 22
                    radius: height / 2
                    color: Colors.alpha(Colors.primary, actionArea.pressed ? 0.32 : (actionArea.containsMouse ? 0.24 : 0.16))

                    StyledText {
                        id: label
                        anchors.centerIn: parent
                        text: action.modelData.text
                        color: Colors.primary
                        font.pixelSize: Appearance.font.size.small
                        font.weight: Appearance.font.weight.semibold
                    }
                    MouseArea {
                        id: actionArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            ShellState.dashboardDismissed();
                            action.modelData.invoke();
                        }
                    }
                }
            }
        }
    }
}
