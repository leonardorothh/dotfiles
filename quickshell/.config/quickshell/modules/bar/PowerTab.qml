import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.components
import qs.config
import qs.services

// Control center, Power tab: Lock, Suspend, Logout, Restart, Shutdown.
// Destructive actions confirm inline: the first click arms the tile
// ("Confirm" + countdown), a second click runs it, waiting cancels.
Item {
    id: root

    readonly property int pad: Appearance.spacing.lg + 4

    // `available: false` tiles are dimmed (Lock waits for the custom
    // Quickshell lockscreen module).
    readonly property var actions: [
        {
            id: "lock",
            label: "Lock",
            icon: "\u{f033e}", // lock
            confirm: false,
            available: false
        },
        {
            id: "suspend",
            label: "Suspend",
            icon: "\u{f0904}", // power-sleep
            confirm: false,
            available: true
        },
        {
            id: "logout",
            label: "Logout",
            icon: "\u{f0343}", // logout
            confirm: true,
            available: true
        },
        {
            id: "reboot",
            label: "Restart",
            icon: "\u{f0709}", // restart
            confirm: true,
            available: true
        },
        {
            id: "poweroff",
            label: "Shutdown",
            icon: "\u{f0425}", // power
            confirm: true,
            available: true
        }
    ]

    // Index of the armed action, -1 when none.
    property int armed: -1
    property int countdown: 0

    function activate(i) {
        const a = actions[i];
        if (!a.available)
            return;
        if (a.confirm && armed !== i) {
            armed = i;
            countdown = Config.power.confirmSeconds;
            confirmTimer.restart();
            return;
        }
        disarm();
        run(a.id);
    }
    function disarm() {
        armed = -1;
        confirmTimer.stop();
    }
    function run(id) {
        switch (id) {
        case "suspend":
            runner.command = ["systemctl", "suspend"];
            break;
        case "reboot":
            runner.command = ["systemctl", "reboot"];
            break;
        case "poweroff":
            runner.command = ["systemctl", "poweroff"];
            break;
        case "logout":
            Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.exit()" : "exit");
            return;
        default:
            return;
        }
        runner.running = true;
    }

    // Leaving the tab cancels a pending confirmation.
    onVisibleChanged: if (!visible) disarm()

    Timer {
        id: confirmTimer
        interval: 1000
        repeat: true
        onTriggered: {
            root.countdown--;
            if (root.countdown <= 0)
                root.disarm();
        }
    }

    Process {
        id: runner
    }

    implicitWidth: Appearance.island.expandedWidth
    implicitHeight: content.implicitHeight + Appearance.spacing.md * 2

    Column {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.pad
        anchors.rightMargin: root.pad
        anchors.verticalCenter: parent.verticalCenter
        spacing: Appearance.spacing.md

        Row {
            id: tiles
            width: parent.width

            readonly property real tileWidth: width / root.actions.length

            Repeater {
                model: root.actions

                Item {
                    id: tile
                    required property var modelData
                    required property int index
                    readonly property bool isArmed: root.armed === index

                    width: tiles.tileWidth
                    height: badge.height + Appearance.spacing.sm + label.height
                    opacity: modelData.available ? 1 : 0.4

                    Rectangle {
                        id: badge
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 56
                        height: 56
                        radius: height / 2
                        color: tile.isArmed ? Colors.red : Colors.surfaceContainer
                        scale: area.pressed ? 0.92 : 1

                        Behavior on color {
                            ColorAnimation {
                                duration: Appearance.anim.normal
                            }
                        }
                        Behavior on scale {
                            NumberAnimation {
                                duration: Appearance.anim.fast
                                easing.type: Appearance.anim.curve
                            }
                        }

                        // Hover overlay.
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: Colors.foreground
                            opacity: area.containsMouse ? 0.08 : 0

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Appearance.anim.fast
                                }
                            }
                        }

                        // Countdown ring while armed.
                        ProgressRing {
                            anchors.fill: parent
                            anchors.margins: 3
                            visible: tile.isArmed
                            thickness: 2
                            value: root.countdown / Config.power.confirmSeconds
                            fill: Colors.onAccent
                            track: "transparent"
                        }

                        Icon {
                            anchors.centerIn: parent
                            icon: tile.modelData.icon
                            font.pixelSize: 22
                            color: tile.isArmed ? Colors.onAccent : (tile.modelData.id === "poweroff" ? Colors.red : Colors.foreground)
                        }
                    }

                    StyledText {
                        id: label
                        anchors.top: badge.bottom
                        anchors.topMargin: Appearance.spacing.sm
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: tile.isArmed ? "Confirm " + root.countdown : tile.modelData.label
                        color: tile.isArmed ? Colors.red : Colors.foreground
                        font.pixelSize: Appearance.font.size.small + 1
                        font.weight: Appearance.font.weight.semibold
                        font.features: { "tnum": 1 }
                    }

                    MouseArea {
                        id: area
                        anchors.fill: parent
                        enabled: tile.modelData.available
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activate(tile.index)
                    }
                }
            }
        }

        StyledText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.armed >= 0 ? "Click again to " + root.actions[root.armed].label.toLowerCase() + ". Wait to cancel." : "Uptime " + root.uptime
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small
        }
    }

    // Uptime from /proc/uptime, refreshed while the tab is open.
    property string uptime: ""

    FileView {
        id: uptimeFile
        path: "/proc/uptime"
        onLoaded: {
            const s = Math.floor(parseFloat(text().split(" ")[0]));
            const d = Math.floor(s / 86400);
            const h = Math.floor(s % 86400 / 3600);
            const m = Math.floor(s % 3600 / 60);
            root.uptime = (d > 0 ? d + "d " : "") + (d > 0 || h > 0 ? h + "h " : "") + m + "m";
        }
    }
    Timer {
        interval: 30000
        repeat: true
        triggeredOnStart: true
        running: root.visible
        onTriggered: uptimeFile.reload()
    }
}
