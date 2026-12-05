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

    // --- Overview ---
    SettingsCard {
        width: parent.width
        title: "Overview"

        SettingRow {
            icon: P.distroIcon(SystemInfo.osId, SystemInfo.osIdLike)
            label: SystemInfo.os || "Linux"
            description: SystemInfo.host
        }
        SettingRow {
            label: "Kernel"
            valueText: SystemInfo.kernel
        }
        SettingRow {
            label: "Uptime"
            valueText: SystemInfo.bootTime ? P.formatUptime(SystemInfo.uptime) : ""
        }
        SettingRow {
            label: "Processor"
            valueText: SystemInfo.cpuName ? SystemInfo.cpuName + " · " + SystemInfo.cpuCores + "C/" + SystemInfo.cpuThreads + "T · " + SystemInfo.cpuMaxGhz.toFixed(1) + " GHz" : ""
        }
        Repeater {
            model: SystemInfo.gpus
            SettingRow {
                required property string modelData
                label: "Graphics"
                valueText: modelData
            }
        }
        SettingRow {
            label: "Memory"
            valueText: SystemInfo.memTotal > 0 ? P.formatBytes(SystemInfo.memTotal, true) : ""
        }
        SettingRow {
            label: "Quickshell"
            valueText: SystemInfo.qsVersion
        }
        SettingRow {
            label: "Hyprland"
            valueText: SystemInfo.hyprVersion
        }
    }

    // --- Updates ---
    SettingsCard {
        width: parent.width
        title: "Updates"

        SettingRow {
            label: Updates.updating ? "Updating…" : Updates.checking ? "Checking…" : ({
                    "pending": "Updates available",
                    "none": "System is up to date",
                    "failed": "Could not check"
                })[Updates.state] ?? "Updates"
            description: Updates.updating || Updates.checking || !Updates.detail ? "" : (Updates.state === "failed" ? "Failed: " : "") + Updates.detail
            control: Row {
                spacing: Appearance.spacing.sm
                PillButton {
                    icon: "\u{f0450}" // reload
                    text: "Check"
                    enabled: !Updates.checking && !Updates.updating
                    onClicked: Updates.check()
                }
                PillButton {
                    icon: "\u{f01da}" // download
                    text: "Update"
                    highlighted: enabled
                    enabled: Updates.state === "pending" && !Updates.checking && !Updates.updating
                    onClicked: Updates.update()
                }
            }
        }
    }

    // --- Live ---
    SettingsCard {
        width: parent.width
        title: "Live"

        SettingRow {
            label: "Processor"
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
            label: "Memory"
            description: SystemInfo.memTotal > 0 ? Math.round(SystemInfo.memUsed / SystemInfo.memTotal * 100) + " % used" : ""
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
            label: "Network"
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
            label: "Graphics temperature"
            valueText: SystemInfo.temps.gpu !== null ? root.temp(SystemInfo.temps.gpu) : ""
        }
        SettingRow {
            visible: SystemInfo.temps.nvme !== null
            height: visible ? implicitHeight : 0
            label: "Storage temperature"
            valueText: SystemInfo.temps.nvme !== null ? root.temp(SystemInfo.temps.nvme) : ""
        }
    }

    // --- Storage ---
    SettingsCard {
        width: parent.width
        title: "Storage"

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

    // --- Shell ---
    SettingsCard {
        id: shellCard
        width: parent.width
        title: "Shell"

        property bool confirmRestart: false

        SettingRow {
            label: "Restart Quickshell"
            description: shellCard.confirmRestart ? "This window closes and the bar reloads" : "Restarts the whole shell process"
            control: Row {
                spacing: Appearance.spacing.sm
                PillButton {
                    visible: shellCard.confirmRestart
                    text: "Cancel"
                    onClicked: shellCard.confirmRestart = false
                }
                PillButton {
                    icon: "\u{f0453}" // restart
                    text: shellCard.confirmRestart ? "Restart now" : "Restart"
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
            label: "Reload compositor"
            description: reload.result || "Re-reads the Hyprland config"
            control: PillButton {
                icon: "\u{f0450}" // reload
                text: reload.running ? "Reloading" : "Reload"
                enabled: !reload.running
                onClicked: reload.start()
            }
        }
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
                reload.result = errs.length ? "Error: " + errs[0].split("\n")[0] : "Reloaded";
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
