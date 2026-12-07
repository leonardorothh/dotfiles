import QtQuick
import qs.components
import qs.config
import qs.services
import "../../services/SystemParse.js" as P

// Control center, System tab: CPU, memory and root disk at a glance, the
// network rate with its recent history, and the uptime. SystemInfo only
// runs while the tab is on screen.
Item {
    id: root

    // On screen: the island is expanded on this tab.
    property bool active: false

    readonly property int pad: Appearance.spacing.lg + 4
    readonly property var disk: P.rootDisk(SystemInfo.disks)

    implicitWidth: Appearance.island.expandedWidth
    implicitHeight: content.implicitHeight + Appearance.spacing.md * 2

    onActiveChanged: SystemInfo.monitor(active, root)
    Component.onCompleted: SystemInfo.monitor(active, root)
    Component.onDestruction: SystemInfo.monitor(false, root)

    function _temp(v) {
        return Math.round(v) + " \u00b0C";
    }

    readonly property string cpuDetail: {
        const parts = [];
        if (SystemInfo.temps.cpu !== null)
            parts.push(_temp(SystemInfo.temps.cpu));
        if (SystemInfo.temps.gpu !== null)
            parts.push("GPU " + _temp(SystemInfo.temps.gpu));
        return parts.join(" \u00b7 ");
    }

    readonly property var gauges: [
        {
            label: "CPU",
            // No percentage until two samples exist.
            value: SystemInfo.cpuHistory.length > 0 ? SystemInfo.cpuUsage / 100 : -1,
            detail: cpuDetail
        },
        {
            label: "RAM",
            value: SystemInfo.memTotal > 0 && SystemInfo.memUsed > 0 ? SystemInfo.memUsed / SystemInfo.memTotal : -1,
            detail: SystemInfo.memUsed > 0 ? P.formatBytes(SystemInfo.memUsed, true) + " / " + P.formatBytes(SystemInfo.memTotal, true) : ""
        },
        {
            label: I18n.tr("Disk"),
            value: disk && disk.size > 0 ? disk.used / disk.size : -1,
            detail: disk ? P.formatBytes(disk.used, false) + " / " + P.formatBytes(disk.size, false) : ""
        }
    ]

    Column {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.pad
        anchors.rightMargin: root.pad
        anchors.verticalCenter: parent.verticalCenter
        spacing: Appearance.spacing.md

        Row {
            id: rings
            width: parent.width

            Repeater {
                // A count, so a new sample updates the rings instead of
                // rebuilding them.
                model: 3

                Column {
                    id: gauge
                    required property int index
                    readonly property var info: root.gauges[index]

                    width: rings.width / 3
                    spacing: Appearance.spacing.xs

                    ProgressRing {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Appearance.island.systemRing
                        height: width
                        thickness: Appearance.island.systemRingWidth
                        value: Math.max(0, gauge.info.value)

                        StyledText {
                            anchors.centerIn: parent
                            text: gauge.info.value < 0 ? "\u2014" : Math.round(gauge.info.value * 100) + "%"
                            font.pixelSize: Appearance.font.size.normal
                            font.weight: Appearance.font.weight.semibold
                            font.features: { "tnum": 1 }
                        }
                    }
                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: gauge.info.label
                        font.weight: Appearance.font.weight.semibold
                    }
                    StyledText {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        // A space keeps the three columns the same height.
                        text: gauge.info.detail || " "
                        color: Colors.foregroundMuted
                        font.pixelSize: Appearance.font.size.small
                        font.features: { "tnum": 1 }
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: network.implicitHeight + Appearance.spacing.md * 2
            radius: Appearance.rounding.large
            color: Colors.surfaceContainer

            Column {
                id: network
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Appearance.spacing.md
                anchors.verticalCenter: parent.verticalCenter
                spacing: Appearance.spacing.sm

                Item {
                    width: parent.width
                    height: networkTitle.implicitHeight

                    StyledText {
                        id: networkTitle
                        text: I18n.tr("Network")
                        font.weight: Appearance.font.weight.semibold
                    }
                    StyledText {
                        anchors.right: parent.right
                        // No rate until two samples exist.
                        text: SystemInfo.rxHistory.length > 0 ? "\u2193 " + P.formatRate(SystemInfo.rxRate) + "   \u2191 " + P.formatRate(SystemInfo.txRate) : "\u2014"
                        color: Colors.foregroundMuted
                        font.pixelSize: Appearance.font.size.small
                        font.features: { "tnum": 1 }
                    }
                }
                Sparkline {
                    width: parent.width
                    height: Appearance.s(28)
                    values: SystemInfo.rxHistory
                    values2: SystemInfo.txHistory
                    // 10 kB/s floor so background chatter stays near the bottom.
                    minMax: 10000
                    capacity: SystemInfo.historyLength
                }
            }
        }

        StyledText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: SystemInfo.uptime > 0 ? I18n.tr("Up %1").arg(P.formatUptime(SystemInfo.uptime)) : " "
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small
        }
    }
}
