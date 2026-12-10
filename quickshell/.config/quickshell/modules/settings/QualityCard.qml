import QtQuick
import qs.components
import qs.config
import qs.services
import "../../services/NetShareLogic.js" as Logic

// Settings > Network > Connection quality: is a slow network the router or
// the internet? Measures only while `active`.
SettingsCard {
    id: root

    property bool active: true
    property bool hold: false // stay on screen while the link is down

    title: I18n.tr("Connection quality")
    visible: NetQuality.ifname !== "" || hold

    Binding {
        target: NetQuality
        property: "active"
        value: root.active && root.visible
    }
    Component.onDestruction: NetQuality.active = false

    function latency(ms) {
        if (ms === null)
            return "—";
        return (ms < 10 ? ms.toFixed(1) : Math.round(ms)) + " ms";
    }

    function tint(ms) {
        switch (Logic.level(ms)) {
        case "good":
            return Colors.green;
        case "fair":
            return Colors.yellow;
        case "bad":
            return Colors.red;
        }
        return Colors.foregroundMuted;
    }

    function loss(stats) {
        return stats.loss === null ? I18n.tr("Measuring…") : I18n.tr("%1 % lost").arg(stats.loss);
    }

    component LatencyRow: SettingRow {
        id: row

        property var stats: ({ ms: null, loss: null })
        property string target: ""

        description: row.target === "" ? I18n.tr("No gateway") : row.target + " · " + root.loss(row.stats)
        iconColor: root.tint(row.stats.ms)
        control: StyledText {
            text: root.latency(row.stats.ms)
            color: root.tint(row.stats.ms)
            font.features: {
                "tnum": 1
            }
        }
    }

    LatencyRow {
        icon: "\u{f0469}" // router-wireless
        label: I18n.tr("Router")
        target: NetQuality.gateway
        stats: NetQuality.router
    }
    LatencyRow {
        icon: "\u{f059f}" // web
        label: I18n.tr("Internet")
        target: NetQuality.internetHost
        stats: NetQuality.internet
    }
    SettingRow {
        icon: "\u{f04e1}" // swap-vertical
        label: I18n.tr("Traffic")
        description: NetQuality.ifname
        control: StyledText {
            text: "↓ " + Logic.formatRate(NetQuality.down) + "   ↑ " + Logic.formatRate(NetQuality.up)
            font.features: {
                "tnum": 1
            }
        }
    }
}
