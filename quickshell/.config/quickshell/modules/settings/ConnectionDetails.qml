import QtQuick
import qs.components
import qs.config
import qs.services

// Fold-out under a connection row: addresses, gateway, DNS, MAC, band and
// security, plus an editor for IPv4 (Automatic / Manual) and DNS
// (Automatic / Custom). Applying a change to the active connection arms
// Network's 20 s automatic revert; the "Keep these settings?" row shows
// while it runs.
Column {
    id: root

    property string uuid: ""
    property bool active: false

    spacing: Appearance.spacing.sm

    // Fades in while the row above grows to make room for it.
    opacity: 0
    NumberAnimation {
        id: fadeIn
        target: root
        property: "opacity"
        to: 1
        duration: Appearance.anim.slow
        easing.type: Appearance.anim.curve
    }

    property var info: null
    property bool editing: false

    // Editor state, filled from `info` when editing starts.
    property string method: "auto"
    property string dnsMode: "auto"

    readonly property var cfg: ({
            method: method,
            address: addr.text.trim(),
            prefix: parseInt(prefix.text),
            gateway: gw.text.trim(),
            dns: dnsMode === "custom" ? dns.text.split(/[,\s]+/).filter(s => s) : [],
            ignoreAutoDns: dnsMode === "custom" && ignoreAuto.checked
        })
    readonly property string problem: Network.ipv4Error(cfg)
    readonly property bool pending: Network.pendingRevert?.uuid === uuid

    function reload() {
        if (uuid)
            Network.details(uuid, d => root.info = d);
    }

    function startEdit() {
        if (!info)
            return;
        method = info.ipv4Method;
        addr.text = info.manualAddress || (info.ipv4[0] ?? "").split("/")[0];
        prefix.text = String(info.manualAddress ? info.manualPrefix : (parseInt((info.ipv4[0] ?? "/24").split("/")[1]) || 24));
        gw.text = info.manualGateway || info.gateway;
        dnsMode = info.manualDns.length ? "custom" : "auto";
        dns.text = info.manualDns.join(", ");
        ignoreAuto.checked = info.ignoreAutoDns;
        Network.ipv4Message = "";
        editing = true;
    }

    function apply() {
        if (problem !== "")
            return;
        if (Network.setIpv4(uuid, cfg, active))
            editing = false;
    }

    Component.onCompleted: {
        reload();
        fadeIn.start();
    }
    onUuidChanged: reload()
    Connections {
        target: Network
        function onSavedChanged() {
            if (!root.editing)
                root.reload();
        }
    }

    component InfoRow: Row {
        property alias label: lbl.text
        property alias value: val.text
        visible: val.text !== ""
        spacing: Appearance.spacing.md
        StyledText {
            id: lbl
            width: 110
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small + 1
        }
        StyledText {
            id: val
            font.pixelSize: Appearance.font.size.small + 1
        }
    }

    component FormRow: Row {
        property alias label: flbl.text
        spacing: Appearance.spacing.md
        StyledText {
            id: flbl
            width: 110
            anchors.verticalCenter: parent.verticalCenter
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small + 1
        }
    }

    // --- Pending revert ---
    Row {
        visible: root.pending
        spacing: Appearance.spacing.sm
        StyledText {
            id: countdown
            anchors.verticalCenter: parent.verticalCenter
            rightPadding: Appearance.spacing.sm
            property int secs: 0
            text: I18n.tr("Keep these settings? Reverting in %1 s").arg(secs)
            color: Colors.yellow
            Timer {
                running: root.pending
                interval: 250
                repeat: true
                triggeredOnStart: true
                onTriggered: countdown.secs = Math.max(0, Math.ceil(((Network.pendingRevert?.deadline ?? 0) - Date.now()) / 1000))
            }
        }
        PillButton {
            text: I18n.tr("Revert")
            onClicked: Network.revertIpv4()
        }
        PillButton {
            text: I18n.tr("Keep")
            highlighted: true
            onClicked: Network.keepIpv4()
        }
    }

    // --- Read-only view ---
    Column {
        visible: !root.editing
        spacing: 2
        InfoRow {
            label: I18n.tr("IPv4")
            value: root.info?.ipv4.join(", ") ?? ""
        }
        InfoRow {
            label: I18n.tr("IPv6")
            value: (root.info?.ipv6 ?? []).filter(a => !a.startsWith("fe80")).join(", ")
        }
        InfoRow {
            label: I18n.tr("Gateway")
            value: root.info?.gateway ?? ""
        }
        InfoRow {
            label: I18n.tr("DNS")
            value: root.info?.dns.join(", ") ?? ""
        }
        InfoRow {
            label: I18n.tr("MAC")
            value: root.info?.mac ?? ""
        }
        InfoRow {
            label: I18n.tr("Frequency")
            value: root.info?.frequency ?? ""
        }
        InfoRow {
            label: I18n.tr("Security")
            value: root.info?.security ?? ""
        }
        InfoRow {
            label: I18n.tr("IP settings")
            value: root.info ? (root.info.ipv4Method === "manual" ? I18n.tr("Manual") : I18n.tr("Automatic (DHCP)")) + (root.info.manualDns.length ? " · DNS " + root.info.manualDns.join(", ") : "") : ""
        }
    }

    // --- Editor ---
    Column {
        visible: root.editing
        spacing: Appearance.spacing.sm

        FormRow {
            label: I18n.tr("IPv4")
            Segmented {
                options: [
                    {
                        value: "auto",
                        label: I18n.tr("Automatic")
                    },
                    {
                        value: "manual",
                        label: I18n.tr("Manual")
                    }
                ]
                current: root.method
                onSelected: v => root.method = v
            }
        }
        FormRow {
            visible: root.method === "manual"
            label: I18n.tr("Address")
            Row {
                spacing: Appearance.spacing.sm
                TextField {
                    id: addr
                    width: 150
                    valid: Network.validIpv4(text)
                    placeholder: "192.168.1.20"
                    onAccepted: root.apply()
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "/"
                }
                TextField {
                    id: prefix
                    width: 54
                    valid: /^\d+$/.test(text) && parseInt(text) <= 32
                    onAccepted: root.apply()
                }
            }
        }
        FormRow {
            visible: root.method === "manual"
            label: I18n.tr("Gateway")
            TextField {
                id: gw
                width: 150
                valid: text === "" || Network.validIpv4(text)
                onAccepted: root.apply()
            }
        }
        FormRow {
            label: I18n.tr("DNS")
            Segmented {
                options: [
                    {
                        value: "auto",
                        label: I18n.tr("Automatic")
                    },
                    {
                        value: "custom",
                        label: I18n.tr("Custom")
                    }
                ]
                current: root.dnsMode
                onSelected: v => root.dnsMode = v
            }
        }
        FormRow {
            visible: root.dnsMode === "custom"
            label: I18n.tr("Servers")
            TextField {
                id: dns
                width: 260
                placeholder: "1.1.1.1, 9.9.9.9"
                onAccepted: root.apply()
            }
        }
        FormRow {
            visible: root.dnsMode === "custom"
            label: I18n.tr("Only these")
            Toggle {
                id: ignoreAuto
                onToggled: checked = !checked
            }
        }
        StyledText {
            visible: root.active
            width: 420
            wrapMode: Text.WordWrap
            text: I18n.tr("The connection restarts. Changes revert after 20 s unless you keep them.")
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small
        }
    }

    StyledText {
        visible: text !== ""
        text: root.editing && root.problem !== "" && (addr.text !== "" || dns.text !== "") ? root.problem : Network.ipv4Message
        color: Colors.red
        font.pixelSize: Appearance.font.size.small
    }

    Row {
        spacing: Appearance.spacing.sm
        PillButton {
            visible: !root.editing && !root.pending
            text: I18n.tr("Edit IP settings")
            enabled: root.info !== null
            onClicked: root.startEdit()
        }
        PillButton {
            visible: root.editing
            text: I18n.tr("Cancel")
            onClicked: root.editing = false
        }
        PillButton {
            visible: root.editing
            text: I18n.tr("Apply")
            highlighted: true
            enabled: root.problem === ""
            onClicked: root.apply()
        }
    }
}
