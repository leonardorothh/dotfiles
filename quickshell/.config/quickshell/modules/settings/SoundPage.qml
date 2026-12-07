import QtQuick
import Quickshell.Services.Pipewire
import qs.components
import qs.config
import qs.services

// Settings > Sound. Output and input devices (click "Use" to make one the
// default, volume and mute for each), balance of the default output, a live
// microphone level and per-application volume. Everything is live PipeWire
// state, nothing is saved in Settings.
Column {
    id: root

    spacing: Appearance.spacing.xl

    // One device: name, default marker, mute button and a volume slider.
    component DeviceRow: SettingRow {
        id: row
        required property var node
        required property bool isDefault
        property bool isStream: false
        signal use

        readonly property real vol: node?.audio?.volume ?? 0
        readonly property bool muted: node?.audio?.muted ?? false

        label: Audio.displayName(node)
        description: isDefault ? I18n.tr("Default") : ""
        valueText: Math.round((slider.pressed ? slider.shown : vol) * 100) + " %"
        control: Row {
            spacing: Appearance.spacing.sm

            PillButton {
                visible: !row.isDefault && !row.isStream
                text: I18n.tr("Use")
                onClicked: row.use()
            }
            IconButton {
                icon: row.muted ? "\u{f0581}" : "\u{f057e}" // volume-off / volume-high
                color: row.muted ? Colors.foregroundMuted : Colors.foreground
                onClicked: Audio.toggleNodeMute(row.node)
            }
        }
        below: StepSlider {
            id: slider
            readonly property bool pressed: false
            width: parent.width
            from: 0
            to: 1
            stepSize: 0.01
            maxDots: 0
            value: row.vol
            onMoved: v => Audio.setNodeVolume(row.node, v)
            onCommitted: v => Audio.setNodeVolume(row.node, v)
        }
    }

    // --- Output ---
    SettingsCard {
        width: parent.width
        title: I18n.tr("Output")

        Repeater {
            model: Audio.sinks

            DeviceRow {
                required property var modelData
                node: modelData
                isDefault: modelData === Audio.sink
                onUse: Audio.setDefaultSink(modelData)
            }
        }
        SettingRow {
            visible: Audio.sinks.length === 0
            label: I18n.tr("No output device")
            description: I18n.tr("Connect a speaker or headset")
        }
        SettingRow {
            visible: Audio.sinks.length > 0
            enabled: Audio.canBalance
            label: I18n.tr("Balance")
            description: Audio.canBalance ? I18n.tr("Left and right level of the default output") : I18n.tr("The default output is not stereo")
            valueText: Audio.balance === 0 ? I18n.tr("Center") : (Audio.balance < 0 ? I18n.tr("L %1 %") : I18n.tr("R %1 %")).arg(Math.round(Math.abs(Audio.balance) * 100))
            control: PillButton {
                text: I18n.tr("Center")
                enabled: Audio.canBalance && Audio.balance !== 0
                onClicked: Audio.setBalance(0)
            }
            below: StepSlider {
                width: parent.width
                from: -1
                to: 1
                stepSize: 0.05
                maxDots: 0
                value: Audio.balance
                onMoved: v => Audio.setBalance(v)
                onCommitted: v => Audio.setBalance(v)
            }
        }
    }

    // --- Input ---
    SettingsCard {
        width: parent.width
        title: I18n.tr("Input")

        Repeater {
            model: Audio.sources

            DeviceRow {
                required property var modelData
                node: modelData
                isDefault: modelData === Audio.source
                onUse: Audio.setDefaultSource(modelData)
            }
        }
        SettingRow {
            visible: Audio.sources.length === 0
            label: I18n.tr("No input device")
            description: I18n.tr("Connect a microphone")
        }
        SettingRow {
            visible: Audio.hasMic
            label: I18n.tr("Level")
            description: I18n.tr("Speak to test the default microphone")
            below: Item {
                // Same inset as the slider tracks above.
                x: 6
                width: parent.width - 12
                height: 8

                // Runs only while the page is on screen.
                PwNodePeakMonitor {
                    id: peak
                    node: Audio.source
                    enabled: root.visible && Audio.hasMic && !Audio.micMuted
                }

                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: Colors.alpha(Colors.border, 0.35)
                }
                Rectangle {
                    height: parent.height
                    radius: height / 2
                    width: parent.width * level
                    color: level > 0.95 ? Colors.red : Colors.primary

                    // Peaks are linear 0..1; a square root makes quiet
                    // speech visible.
                    readonly property real level: peak.enabled ? Math.min(1, Math.sqrt(Math.max(0, peak.peak))) : 0

                    Behavior on width {
                        NumberAnimation {
                            duration: 80
                        }
                    }
                }
            }
        }
    }

    // --- Applications ---
    SettingsCard {
        width: parent.width
        title: I18n.tr("Applications")

        Repeater {
            model: Audio.playbackStreams

            DeviceRow {
                required property var modelData
                node: modelData
                isDefault: false
                isStream: true
            }
        }
        SettingRow {
            visible: Audio.playbackStreams.length === 0
            label: I18n.tr("Nothing is playing")
            description: I18n.tr("Applications that play sound show up here")
        }
    }
}
