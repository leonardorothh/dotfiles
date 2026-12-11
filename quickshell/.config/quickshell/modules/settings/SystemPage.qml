import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import qs.config
import qs.services
import "../../services/SystemParse.js" as P

// Settings > System. A quick look at the machine: what it is (Overview),
// how busy and hot it is (Live, sampled every second by SystemInfo only
// while this page exists), how full the disks are (Storage), whether
// updates are pending, plus restart actions for the shell and the
// compositor.
Column {
    id: root

    spacing: Appearance.spacing.xl

    Component.onCompleted: {
        SystemInfo.monitor(true, root);
        Updates.check();
    }
    Component.onDestruction: SystemInfo.monitor(false, root)

    function temp(v) {
        return Math.round(v) + " °C";
    }

    // Value + sparkline (or bar) on the right of a row.
    component LiveValue: Row {
        property string text: ""
        property alias chart: chartSlot.data
        spacing: Appearance.spacing.md
        Item {
            id: chartSlot
            width: 90
            height: 20
            anchors.verticalCenter: parent.verticalCenter
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            width: 120
            horizontalAlignment: Text.AlignRight
            text: parent.text
            color: Colors.foregroundMuted
            font.features: ({
                    "tnum": 1
                })
        }
    }

    // --- Updates ---
    SettingsCard {
        width: parent.width
        title: I18n.tr("Updates")

        SettingRow {
            // The last answer stays up while the next one is fetched.
            readonly property string known: ({
                    "pending": I18n.tr("Updates available"),
                    "none": I18n.tr("System is up to date"),
                    "failed": I18n.tr("Could not check")
                })[Updates.state] ?? ""
            label: Updates.updating ? I18n.tr("Updating…") : known || (Updates.checking ? I18n.tr("Checking…") : I18n.tr("Updates"))
            description: Updates.checking && known ? I18n.tr("Checking…") : Updates.updating || !Updates.detail ? "" : (Updates.state === "failed" ? I18n.tr("Failed: %1").arg(Updates.detail) : Updates.detail)
            control: Row {
                spacing: Appearance.spacing.sm
                PillButton {
                    icon: "\u{f0450}" // reload
                    text: I18n.tr("Check")
                    enabled: !Updates.checking && !Updates.updating
                    onClicked: Updates.check()
                }
                PillButton {
                    icon: "\u{f01da}" // download
                    text: I18n.tr("Update")
                    highlighted: enabled
                    enabled: Updates.state === "pending" && !Updates.checking && !Updates.updating
                    onClicked: Updates.update()
                }
            }
        }
    }

    // --- Overview ---
    SettingsCard {
        width: parent.width
        title: I18n.tr("Overview")

        SettingRow {
            icon: P.distroIcon(SystemInfo.osId, SystemInfo.osIdLike)
            label: SystemInfo.os || "Linux"
            description: SystemInfo.host
        }
        SettingRow {
            label: I18n.tr("Kernel")
            valueText: SystemInfo.kernel
        }
        SettingRow {
            label: I18n.tr("Uptime")
            valueText: SystemInfo.bootTime ? P.formatUptime(SystemInfo.uptime) : ""
        }
        SettingRow {
            label: I18n.tr("Processor")
            valueText: SystemInfo.cpuName ? SystemInfo.cpuName + " · " + SystemInfo.cpuCores + "C/" + SystemInfo.cpuThreads + "T · " + SystemInfo.cpuMaxGhz.toFixed(1) + " GHz" : ""
        }
        Repeater {
            model: SystemInfo.gpus
            SettingRow {
                required property string modelData
                label: I18n.tr("Graphics")
                valueText: modelData
            }
        }
        SettingRow {
            label: I18n.tr("Memory")
            valueText: SystemInfo.memTotal > 0 ? P.formatBytes(SystemInfo.memTotal, true) : ""
        }
        SettingRow {
            label: I18n.tr("Quickshell")
            valueText: SystemInfo.qsVersion
        }
        SettingRow {
            label: I18n.tr("Hyprland")
            valueText: SystemInfo.hyprVersion
        }
    }

    // --- Live ---
    SettingsCard {
        width: parent.width
        title: I18n.tr("Live")

        SettingRow {
            label: I18n.tr("Processor")
            description: SystemInfo.temps.cpu !== null ? root.temp(SystemInfo.temps.cpu) : ""
            control: LiveValue {
                text: Math.round(SystemInfo.cpuUsage) + " %"
                chart: Sparkline {
                    anchors.fill: parent
                    values: SystemInfo.cpuHistory
                    max: 100
                    capacity: SystemInfo.historyLength
                }
            }
        }
        SettingRow {
            label: I18n.tr("Memory")
            description: SystemInfo.memTotal > 0 ? I18n.tr("%1 % used").arg(Math.round(SystemInfo.memUsed / SystemInfo.memTotal * 100)) : ""
            control: LiveValue {
                text: P.formatBytes(SystemInfo.memUsed, true) + " / " + P.formatBytes(SystemInfo.memTotal, true)
                chart: UsageBar {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    fraction: SystemInfo.memTotal > 0 ? SystemInfo.memUsed / SystemInfo.memTotal : 0
                }
            }
        }
        SettingRow {
            label: I18n.tr("Network")
            description: "↓ " + P.formatRate(SystemInfo.rxRate) + "   ↑ " + P.formatRate(SystemInfo.txRate)
            control: LiveValue {
                text: ""
                chart: Sparkline {
                    anchors.fill: parent
                    values: SystemInfo.rxHistory
                    values2: SystemInfo.txHistory
                    // 10 kB/s floor so background chatter stays near the bottom.
                    minMax: 10000
                    capacity: SystemInfo.historyLength
                }
            }
        }
        SettingRow {
            visible: SystemInfo.temps.gpu !== null
            height: visible ? implicitHeight : 0
            label: I18n.tr("Graphics temperature")
            valueText: SystemInfo.temps.gpu !== null ? root.temp(SystemInfo.temps.gpu) : ""
        }
        SettingRow {
            visible: SystemInfo.temps.nvme !== null
            height: visible ? implicitHeight : 0
            label: I18n.tr("Storage temperature")
            valueText: SystemInfo.temps.nvme !== null ? root.temp(SystemInfo.temps.nvme) : ""
        }
    }

    // --- Storage ---
    SettingsCard {
        width: parent.width
        title: I18n.tr("Storage")

        Repeater {
            model: SystemInfo.disks
            SettingRow {
                required property var modelData
                label: modelData.target
                description: modelData.fstype + " · " + modelData.source
                control: LiveValue {
                    text: P.formatBytes(modelData.used, false) + " / " + P.formatBytes(modelData.size, false)
                    chart: UsageBar {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        fraction: modelData.size > 0 ? modelData.used / modelData.size : 0
                    }
                }
            }
        }
    }

    DiskSpeedCard {
        width: parent.width
        active: root.visible && ShellState.settingsOpen
    }

    // --- Shell ---
    SettingsCard {
        id: shellCard
        width: parent.width
        title: I18n.tr("Shell")

        property bool confirmRestart: false

        SettingRow {
            label: I18n.tr("Restart Quickshell")
            description: shellCard.confirmRestart ? I18n.tr("This window closes and the bar reloads") : I18n.tr("Restarts the whole shell process")
            control: Row {
                spacing: Appearance.spacing.sm
                PillButton {
                    visible: shellCard.confirmRestart
                    text: I18n.tr("Cancel")
                    onClicked: shellCard.confirmRestart = false
                }
                PillButton {
                    icon: "\u{f0453}" // restart
                    text: shellCard.confirmRestart ? I18n.tr("Restart now") : I18n.tr("Restart")
                    highlighted: shellCard.confirmRestart
                    onClicked: {
                        if (!shellCard.confirmRestart) {
                            shellCard.confirmRestart = true;
                            return;
                        }
                        // Detached, so it outlives the process it kills.
                        Quickshell.execDetached([Quickshell.shellDir + "/scripts/restart-shell.sh"]);
                    }
                }
            }
        }
        SettingRow {
            label: I18n.tr("Reload compositor")
            description: reload.result || I18n.tr("Re-reads the Hyprland config")
            control: PillButton {
                icon: "\u{f0450}" // reload
                text: reload.running ? I18n.tr("Reloading") : I18n.tr("Reload")
                enabled: !reload.running
                onClicked: reload.start()
            }
        }
    }

    RestoreCard {
        width: parent.width
    }

    // `hyprctl reload`, then report what `hyprctl configerrors` says.
    QtObject {
        id: reload
        property bool running: reloadProc.running || errorsProc.running
        property string result: ""
        function start() {
            result = "";
            reloadProc.running = true;
        }
    }
    Process {
        id: reloadProc
        command: ["hyprctl", "reload"]
        onExited: errorsProc.running = true
    }
    Process {
        id: errorsProc
        command: ["hyprctl", "configerrors", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let errs = [];
                try {
                    errs = JSON.parse(text).filter(e => e);
                } catch (e) {
                    errs = [];
                }
                reload.result = errs.length ? I18n.tr("Error: %1").arg(errs[0].split("\n")[0]) : I18n.tr("Reloaded");
                clearResult.restart();
            }
        }
    }
    Timer {
        id: clearResult
        interval: 5000
        onTriggered: reload.result = ""
    }
}
