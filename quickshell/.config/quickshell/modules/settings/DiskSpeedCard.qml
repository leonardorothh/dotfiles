import QtQuick
import qs.components
import qs.config
import qs.services

// Settings > System > Disk speed: the pulse of the network test, reading then
// writing, and the two results. `active` false (page hidden, window closed)
// cancels a running test.
SettingsCard {
    id: root

    property bool active: true
    onActiveChanged: if (!active)
        DiskSpeed.cancel()
    Component.onDestruction: DiskSpeed.cancel()

    title: I18n.tr("Disk speed")

    readonly property string phase: DiskSpeed.phase

    function mbs(v) {
        return v > 0 ? Math.round(v) + " MB/s" : "—";
    }

    Item {
        width: parent.width
        height: pulse.height + Appearance.spacing.lg * 2

        Row {
            anchors.centerIn: parent
            spacing: Appearance.spacing.xl * 2

            SpeedPulse {
                id: pulse
                phase: root.phase === "read" ? "down" : root.phase === "write" ? "up" : root.phase === "prepare" ? "idle" : root.phase
                // Its scale is made for Mbps: 8 per MB/s keeps a disk in it.
                rate: DiskSpeed.rate / 8
                animated: Look.animations
                accent: root.phase === "write" ? Colors.tertiary : Colors.primary
                value: root.phase === "write" ? DiskSpeed.writeMBs : DiskSpeed.readMBs
                unit: root.phase === "error" || (value <= 0) ? "" : "MB/s"
                caption: ({
                        idle: I18n.tr("Press Start"),
                        prepare: I18n.tr("Preparing"),
                        read: I18n.tr("Read"),
                        write: I18n.tr("Write"),
                        done: I18n.tr("Read"),
                        error: I18n.tr("Failed")
                    })[root.phase] ?? ""
            }

            Grid {
                anchors.verticalCenter: parent.verticalCenter
                columns: 2
                columnSpacing: Appearance.spacing.lg
                rowSpacing: Appearance.spacing.sm

                StyledText {
                    text: I18n.tr("Read")
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small
                }
                StyledText {
                    text: root.mbs(DiskSpeed.readMBs)
                    color: Colors.primary
                    font.weight: Appearance.font.weight.semibold
                }
                StyledText {
                    text: I18n.tr("Write")
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small
                }
                StyledText {
                    text: root.mbs(DiskSpeed.writeMBs)
                    color: Colors.tertiary
                    font.weight: Appearance.font.weight.semibold
                }
                StyledText {
                    text: I18n.tr("Disk")
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small
                }
                StyledText {
                    width: Math.min(implicitWidth, 220)
                    elide: Text.ElideRight
                    text: DiskSpeed.model || "—"
                    font.weight: Appearance.font.weight.semibold
                }
            }
        }
    }

    SettingRow {
        label: root.phase === "error" ? DiskSpeed.error : DiskSpeed.running ? I18n.tr("Testing…") : I18n.tr("Measure your disk")
        description: I18n.tr("Takes about 20 seconds and writes a few gigabytes")
        control: PillButton {
            text: DiskSpeed.running ? I18n.tr("Cancel") : root.phase === "idle" ? I18n.tr("Start") : I18n.tr("Run again")
            highlighted: !DiskSpeed.running
            onClicked: DiskSpeed.running ? DiskSpeed.cancel() : DiskSpeed.start()
        }
    }
}
