import QtQuick
import qs.components
import qs.config
import qs.services

// Bottom right of the lockscreen: Suspend, Restart, Shutdown without
// unlocking, as round frosted buttons with SVG icons. Restart and Shutdown
// need a second click within `Config.power.confirmSeconds`; the armed button
// turns red and a label says what the next click does.
Row {
    id: root

    spacing: Appearance.spacing.sm

    readonly property var actions: [
        { id: "suspend", icon: "sleep", confirm: false },
        { id: "reboot", icon: "restart", confirm: true },
        { id: "poweroff", icon: "power", confirm: true }
    ]

    property string armed: ""

    function activate(a) {
        if (a.confirm && armed !== a.id) {
            armed = a.id;
            disarmTimer.restart();
            return;
        }
        armed = "";
        Session.run(a.id);
    }

    Timer {
        id: disarmTimer
        interval: Config.power.confirmSeconds * 1000
        onTriggered: root.armed = ""
    }

    StyledText {
        anchors.verticalCenter: parent.verticalCenter
        rightPadding: Appearance.spacing.xs
        visible: root.armed !== ""
        text: root.armed === "reboot" ? I18n.tr("Click again to restart") : I18n.tr("Click again to shut down")
        font.pixelSize: Appearance.font.size.small
        color: Colors.red
    }

    Repeater {
        model: root.actions

        Rectangle {
            id: button
            required property var modelData
            readonly property bool isArmed: root.armed === modelData.id

            width: Appearance.lock.powerButton
            height: width
            radius: width / 2
            // Light themes: a solid button under the dark icon.
            readonly property color base: Colors.isLight ? Colors.alpha(Colors.background, area.containsMouse ? 0.95 : Appearance.lock.lightCard)
                : Colors.alpha(Colors.foreground, area.pressed ? 0.26 : (area.containsMouse ? 0.2 : 0.12))
            color: isArmed ? (Colors.isLight ? Colors.background : Colors.alpha(Colors.red, 0.25)) : base
            border.width: 1
            border.color: isArmed ? Colors.red : Colors.alpha(Colors.foreground, 0.18)
            scale: area.pressed ? 0.92 : 1

            Behavior on color {
                ColorAnimation {
                    duration: Appearance.anim.fast
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: Appearance.anim.fast
                    easing.type: Appearance.anim.curve
                }
            }

            SvgIcon {
                anchors.centerIn: parent
                name: button.modelData.icon
                size: Appearance.lock.powerIcon
                color: button.isArmed ? Colors.red : Colors.foreground
            }

            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.activate(button.modelData)
            }
        }
    }
}
