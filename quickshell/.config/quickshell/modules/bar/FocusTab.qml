import QtQuick
import qs.components
import qs.config
import qs.services

// Control center, Focus tab: a ring with the remaining time on the left,
// the controls on the right (minutes stepper + Start when idle; pause,
// stop and skip while running), preset chips below.
Item {
    id: root

    readonly property int pad: Appearance.spacing.lg + 4
    readonly property int ringSize: 132

    // Break phases use a calmer color than focus.
    readonly property color phaseColor: Focus.phase === "break" || Focus.phase === "longBreak" ? Colors.green : Colors.primary

    implicitWidth: Appearance.island.expandedWidth
    implicitHeight: content.implicitHeight + Appearance.spacing.sm * 2

    Column {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.pad
        anchors.rightMargin: root.pad
        anchors.verticalCenter: parent.verticalCenter
        spacing: Appearance.spacing.md

        Item {
            width: parent.width
            height: root.ringSize

            // Ring + time.
            Item {
                id: dial
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: root.ringSize
                height: root.ringSize

                ProgressRing {
                    anchors.fill: parent
                    thickness: 6
                    value: Focus.progress
                    fill: root.phaseColor
                    // The ring advances every second; a tween would lag behind.
                    animated: false
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 0

                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Focus.remainingText
                        font.family: Appearance.font.display
                        font.pixelSize: 30
                        font.weight: Appearance.font.weight.semibold
                        font.features: { "tnum": 1 }
                        color: Focus.paused ? Colors.foregroundMuted : Colors.foreground
                    }
                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Focus.paused ? I18n.tr("Paused") : Focus.phaseLabel
                        color: Focus.active && !Focus.paused ? root.phaseColor : Colors.foregroundMuted
                        font.pixelSize: Appearance.font.size.small
                        font.weight: Appearance.font.weight.semibold
                    }
                }
            }

            // Controls.
            Item {
                anchors.left: dial.right
                anchors.leftMargin: Appearance.spacing.lg
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom

                // Idle: minutes stepper and Start.
                Column {
                    anchors.centerIn: parent
                    spacing: Appearance.spacing.md
                    visible: opacity > 0
                    opacity: Focus.active ? 0 : 1

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Appearance.anim.normal
                            easing.type: Appearance.anim.curve
                        }
                    }

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: Appearance.spacing.sm

                        IconButton {
                            anchors.verticalCenter: parent.verticalCenter
                            size: 32
                            icon: "\u{f0374}" // minus
                            enabled: Focus.minutes > 1
                            onClicked: Focus.adjust(Focus.minutes > Config.focus.stepMinutes ? -Config.focus.stepMinutes : -1)
                        }
                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 64
                            horizontalAlignment: Text.AlignHCenter
                            text: Focus.minutes + " min"
                            font.pixelSize: Appearance.font.size.large
                            font.weight: Appearance.font.weight.semibold
                            font.features: { "tnum": 1 }
                        }
                        IconButton {
                            anchors.verticalCenter: parent.verticalCenter
                            size: 32
                            icon: "\u{f0415}" // plus
                            enabled: Focus.minutes < Config.focus.maxMinutes
                            onClicked: Focus.adjust(Focus.minutes < Config.focus.stepMinutes ? 1 : Config.focus.stepMinutes)
                        }
                    }

                    PillButton {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 140
                        highlighted: true
                        icon: "\u{f040a}" // play
                        text: I18n.tr("Start")
                        onClicked: Focus.start(Focus.minutes)
                    }
                }

                // Running: pause/resume, skip (Pomodoro), stop.
                Row {
                    anchors.centerIn: parent
                    spacing: Appearance.spacing.sm
                    visible: opacity > 0
                    opacity: Focus.active ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Appearance.anim.normal
                            easing.type: Appearance.anim.curve
                        }
                    }

                    PillButton {
                        highlighted: true
                        accent: root.phaseColor
                        icon: Focus.paused ? "\u{f040a}" : "\u{f03e4}" // play / pause
                        text: Focus.paused ? I18n.tr("Resume") : I18n.tr("Pause")
                        onClicked: Focus.togglePause()
                    }
                    PillButton {
                        visible: Focus.pomodoro
                        icon: "\u{f04ad}" // skip-next
                        text: I18n.tr("Skip")
                        onClicked: Focus.skip()
                    }
                    PillButton {
                        icon: "\u{f04db}" // stop
                        text: I18n.tr("Stop")
                        onClicked: Focus.stop()
                    }
                }
            }
        }

        // Presets.
        Row {
            id: presets
            width: parent.width
            spacing: Appearance.spacing.sm

            readonly property int count: Config.focus.presets.length + 1
            readonly property real chipWidth: (width - spacing * (count - 1)) / count

            Repeater {
                model: Config.focus.presets

                PillButton {
                    required property int modelData
                    width: presets.chipWidth
                    icon: "\u{f051b}" // timer-outline
                    text: modelData + " min"
                    highlighted: Focus.phase === "timer" && Focus.durationMs === modelData * 60000
                    onClicked: Focus.start(modelData)
                }
            }
            PillButton {
                width: presets.chipWidth
                icon: "\u{f0176}" // coffee
                text: I18n.tr("Pomodoro")
                highlighted: Focus.pomodoro
                accent: root.phaseColor
                onClicked: Focus.startPomodoro()
            }
        }
    }
}
