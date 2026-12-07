import QtQuick
import qs.components
import qs.config
import qs.services

// Control center, General tab: quick toggles, power profile, battery and
// volume / microphone / brightness sliders.
Item {
    id: root

    readonly property int pad: Appearance.spacing.lg + 4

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

        // Quick toggles, two per row.
        Grid {
            id: toggles
            width: parent.width
            columns: 2
            spacing: Appearance.spacing.sm

            readonly property real tileWidth: (width - spacing) / 2

            ToggleTile {
                width: toggles.tileWidth
                icon: Network.icon
                title: Network.tileTitle
                status: Network.status
                checked: Network.wifiEnabled
                available: Network.wifiAvailable
                onToggled: Network.toggleWifi()
            }
            ToggleTile {
                width: toggles.tileWidth
                icon: BluetoothStatus.icon
                title: I18n.tr("Bluetooth")
                status: BluetoothStatus.status
                checked: BluetoothStatus.enabled
                available: BluetoothStatus.available
                onToggled: BluetoothStatus.toggle()
            }
            ToggleTile {
                width: toggles.tileWidth
                icon: Notifs.dnd ? "\u{f00a0}" : "\u{f009a}" // bell-sleep / bell
                title: I18n.tr("Do Not Disturb")
                status: Notifs.dnd ? I18n.tr("On") : I18n.tr("Off")
                checked: Notifs.dnd
                onToggled: Notifs.toggleDnd()
            }
            ToggleTile {
                width: toggles.tileWidth
                icon: NightLight.enabled ? "\u{f1a4c}" : "\u{f1a4d}" // lightbulb-night
                title: I18n.tr("Night Light")
                status: !NightLight.available ? I18n.tr("Install hyprsunset") : (NightLight.enabled ? Settings.displays.nightLightKelvin + " K" : I18n.tr("Off"))
                checked: NightLight.enabled
                available: NightLight.available
                onToggled: NightLight.toggle()
            }
            ToggleTile {
                width: toggles.tileWidth
                icon: "\u{f0297}" // gamepad-variant
                title: I18n.tr("Game Mode")
                status: GameMode.enabled ? I18n.tr("Effects off") : I18n.tr("Off")
                checked: GameMode.enabled
                onToggled: GameMode.toggle()
            }
            ToggleTile {
                width: toggles.tileWidth
                icon: "\u{f0176}" // coffee
                title: I18n.tr("Caffeine")
                status: Caffeine.enabled ? I18n.tr("Staying awake") : I18n.tr("Off")
                checked: Caffeine.enabled
                onToggled: Caffeine.toggle()
            }
        }

        // Power profile (segmented) and battery.
        Item {
            width: parent.width
            height: Appearance.s(36)

            Rectangle {
                id: profiles
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                height: parent.height
                width: segments.implicitWidth + 8
                radius: height / 2
                color: Colors.surfaceContainer

                // Sliding highlight behind the active profile.
                Rectangle {
                    readonly property Item target: segmentRepeater.count < 0 ? null : segmentRepeater.itemAt(Math.max(0, Power.profiles.findIndex(p => p.value === Power.profile)))
                    x: 4 + (target?.x ?? 0)
                    y: 4
                    width: target?.width ?? 0
                    height: parent.height - 8
                    radius: height / 2
                    color: Colors.primary

                    Behavior on x {
                        NumberAnimation {
                            duration: Appearance.anim.normal
                            easing.type: Appearance.anim.curve
                        }
                    }
                    Behavior on width {
                        NumberAnimation {
                            duration: Appearance.anim.normal
                            easing.type: Appearance.anim.curve
                        }
                    }
                }

                Row {
                    id: segments
                    x: 4
                    anchors.verticalCenter: parent.verticalCenter

                    Repeater {
                        id: segmentRepeater
                        model: Power.profiles

                        Item {
                            id: segment
                            required property var modelData
                            readonly property bool active: modelData.value === Power.profile

                            width: segRow.implicitWidth + Appearance.spacing.md * 2
                            height: profiles.height - 8

                            Row {
                                id: segRow
                                anchors.centerIn: parent
                                spacing: Appearance.spacing.xs

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    icon: segment.modelData.icon
                                    color: segment.active ? Colors.onAccent : Colors.foregroundMuted
                                    font.pixelSize: Appearance.font.size.normal
                                }
                                StyledText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: segment.modelData.label
                                    color: segment.active ? Colors.onAccent : Colors.foregroundMuted
                                    font.pixelSize: Appearance.font.size.small
                                    font.weight: Appearance.font.weight.semibold

                                    Behavior on color {
                                        ColorAnimation {
                                            duration: Appearance.anim.normal
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Power.setProfile(segment.modelData.value)
                            }
                        }
                    }
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Appearance.spacing.xs
                visible: Power.hasBattery

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: Power.batteryIcon
                    color: Power.charging ? Colors.green : (Power.percentage < 0.15 ? Colors.red : Colors.foreground)
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter

                    StyledText {
                        text: Math.round(Power.percentage * 100) + "%"
                        font.weight: Appearance.font.weight.semibold
                        font.features: { "tnum": 1 }
                    }
                    StyledText {
                        text: Power.batteryStatus
                        color: Colors.foregroundMuted
                        font.pixelSize: Appearance.font.size.small
                    }
                }
            }
        }

        // Sliders.
        Column {
            width: parent.width
            spacing: Appearance.spacing.xs

            SliderRow {
                width: parent.width
                icon: Audio.muted || Audio.volume <= 0 ? "\u{f0581}" : "\u{f057e}"
                value: Audio.volume
                muted: Audio.muted
                available: Audio.ready
                onMoved: v => Audio.setVolume(v)
                onIconClicked: Audio.toggleMute()
            }
            SliderRow {
                width: parent.width
                icon: Audio.micMuted ? "\u{f036d}" : "\u{f036c}"
                value: Audio.micVolume
                muted: Audio.micMuted
                available: Audio.hasMic
                onMoved: v => Audio.setMicVolume(v)
                onIconClicked: Audio.toggleMicMute()
            }
            SliderRow {
                width: parent.width
                icon: "\u{f00df}"
                value: Brightness.level
                available: Brightness.available
                onMoved: v => Brightness.set(v)
            }
        }
    }
}
