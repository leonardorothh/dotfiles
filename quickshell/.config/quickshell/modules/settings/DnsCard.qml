import QtQuick
import qs.components
import qs.config
import qs.services
import "../../services/DnsLogic.js" as Logic

// Settings > Network > DNS (services/Dns.qml): one DNS for every network.
// Edits a draft; Apply asks for the password once.
SettingsCard {
    id: root

    title: I18n.tr("DNS")

    property string mode: "auto"
    property string servers: ""
    property string name: ""

    function load() {
        const c = Dns.current;
        mode = c.mode;
        servers = c.servers;
        name = c.name;
        serverField.text = c.servers;
        nameField.text = c.name;
    }
    Component.onCompleted: load()
    // A string, so a refresh that finds the same setup keeps what is typed.
    readonly property string applied: JSON.stringify(Dns.current)
    onAppliedChanged: load()

    readonly property bool shown: visible && ShellState.settingsOpen
    onShownChanged: if (shown)
        Dns.refresh()

    readonly property bool dirty: mode !== Dns.current.mode || (mode === "custom" && (servers.trim() !== Dns.current.servers || name.trim() !== Dns.current.name))
    readonly property bool valid: Logic.scriptArgs(mode, servers, name) !== null

    SettingRow {
        icon: "\u{f048d}" // server-network
        iconColor: Dns.current.mode === "auto" ? Colors.foreground : Colors.primary
        label: I18n.tr("DNS for every network")
        description: {
            if (root.mode === "auto")
                return I18n.tr("Each network's own servers");
            return I18n.tr("Encrypted when the server allows it. Replaces the DNS set on single connections; a sign-in portal may need Automatic.");
        }
        below: Segmented {
            options: [
                {
                    value: "auto",
                    label: I18n.tr("Automatic")
                },
                {
                    value: "cloudflare",
                    label: I18n.tr("Cloudflare")
                },
                {
                    value: "google",
                    label: I18n.tr("Google")
                },
                {
                    value: "quad9",
                    label: I18n.tr("Quad9")
                },
                {
                    value: "custom",
                    label: I18n.tr("Custom")
                }
            ]
            current: root.mode
            onSelected: v => root.mode = v
        }
    }

    SettingRow {
        visible: root.mode === "custom"
        label: I18n.tr("Servers")
        description: I18n.tr("One or two addresses")
        control: TextField {
            id: serverField
            width: 260
            placeholder: "10.0.0.2, 10.0.0.3"
            valid: text.trim() === "" || Logic.parseServers(text) !== null
            onTextChanged: root.servers = text
        }
    }
    SettingRow {
        visible: root.mode === "custom"
        label: I18n.tr("TLS server name")
        description: I18n.tr("Optional. Opportunistic encryption does not verify the certificate")
        control: TextField {
            id: nameField
            width: 260
            placeholder: "dns.example.com"
            valid: Logic.validName(text.trim())
            onTextChanged: root.name = text
        }
    }

    SettingRow {
        visible: root.dirty || Dns.busy
        label: Dns.busy ? I18n.tr("Applying…") : I18n.tr("Unsaved change")
        description: Dns.setup ? I18n.tr("Asks for your password") : I18n.tr("The first change switches the system to systemd-resolved: the connection drops for a few seconds.")
        control: Row {
            spacing: Appearance.spacing.sm
            PillButton {
                text: I18n.tr("Revert")
                enabled: !Dns.busy
                onClicked: root.load()
            }
            PillButton {
                text: I18n.tr("Apply")
                highlighted: true
                enabled: root.dirty && root.valid && !Dns.busy
                onClicked: Dns.apply(root.mode, root.servers, root.name)
            }
        }
    }

    SettingRow {
        visible: Dns.setup && !root.dirty && !Dns.busy
        label: I18n.tr("Original setup")
        description: I18n.tr("Undo the switch to systemd-resolved")
        control: PillButton {
            text: I18n.tr("Restore original setup")
            onClicked: Dns.restore()
        }
    }

    SettingRow {
        visible: Dns.lastError !== ""
        icon: "\u{f0026}" // alert
        iconColor: Colors.red
        label: I18n.tr("DNS change failed")
        description: Dns.lastError
    }
}
