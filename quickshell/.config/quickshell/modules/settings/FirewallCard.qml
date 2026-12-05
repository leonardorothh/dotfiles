import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import qs.config
import qs.services

// Settings > Network > Firewall (services/Firewall.qml): on/off, exceptions
// that let other devices connect, import of ufw application profiles. Each
// change asks for the password in the island.
SettingsCard {
    id: root

    title: "Firewall"

    readonly property bool shown: visible && ShellState.settingsOpen
    // The terminal may have changed the rules since the last look.
    onShownChanged: if (shown)
        Firewall.refresh()

    // A file picker when one is installed, else a path field.
    property string picker: ""
    Process {
        command: ["sh", "-c", "command -v zenity || command -v kdialog"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.picker = text.trim().split("/").pop()
        }
    }

    Process {
        id: chooser
        stdout: StdioCollector {
            onStreamFinished: {
                const file = text.split("\n")[0].trim();
                if (file !== "")
                    Firewall.importFile(file);
            }
        }
    }

    function choose() {
        if (picker === "zenity")
            chooser.command = ["zenity", "--file-selection", "--title=Import a ufw application profile"];
        else if (picker === "kdialog")
            chooser.command = ["kdialog", "--getopenfilename", Quickshell.env("HOME")];
        else
            return;
        chooser.running = true;
    }

    SettingRow {
        visible: Firewall.ready && !Firewall.installed
        label: "ufw is not installed"
        description: "Install the ufw package to use the firewall"
    }

    SettingRow {
        visible: Firewall.installed
        readonly property bool open: Firewall.policy.input === "ACCEPT"
        icon: "\u{f0498}" // shield
        iconColor: open ? Colors.yellow : (Firewall.enabled ? Colors.primary : Colors.foreground)
        label: "Firewall"
        description: open ? "Warning: incoming connections are allowed by default" : (Firewall.enabled ? "Incoming connections blocked, outgoing allowed" : "Off")
        control: Toggle {
            checked: Firewall.enabled
            enabled: !Firewall.busy
            onToggled: Firewall.setEnabled(!Firewall.enabled)
        }
    }

    SettingRow {
        visible: Firewall.installed
        label: "Allow other devices to connect"
        description: "Exceptions apply on every network, public ones included."
    }

    Repeater {
        // Matched by id: rows stay while the state is read again.
        model: ScriptModel {
            values: Firewall.installed ? Firewall.exceptions : []
            objectProp: "id"
        }

        SettingRow {
            id: row
            required property var modelData
            readonly property var item: Firewall.find(modelData.id) ?? modelData
            readonly property string status: Firewall.rules ? Firewall.stateOf(modelData.id) : "off"

            label: item.title
            description: Firewall.summary(item.specs) + (status === "conflict" ? " · already allowed by another rule" : (status === "partial" ? " · partly open" : ""))
            control: Row {
                spacing: Appearance.spacing.sm
                PillButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: row.item.imported
                    text: "Remove"
                    enabled: !Firewall.busy
                    onClicked: Firewall.remove(row.modelData.id)
                }
                Toggle {
                    anchors.verticalCenter: parent.verticalCenter
                    checked: row.status === "on" || row.status === "partial"
                    enabled: !Firewall.busy && row.status !== "conflict"
                    onToggled: Firewall.setException(row.modelData.id, row.status === "off")
                }
            }
        }
    }

    SettingRow {
        visible: Firewall.installed
        label: "Own exceptions"
        description: "From a ufw application profile file"
        control: PillButton {
            visible: root.picker !== ""
            text: "Import…"
            enabled: !Firewall.busy && !chooser.running
            onClicked: root.choose()
        }
        below: Loader {
            width: parent.width
            height: item ? item.implicitHeight : 0
            active: root.picker === ""
            visible: active
            sourceComponent: Row {
                spacing: Appearance.spacing.sm
                TextField {
                    id: path
                    width: parent.width - apply.width - parent.spacing
                    placeholder: "/path/to/profile (install zenity for a file picker)"
                    onAccepted: apply.clicked()
                }
                PillButton {
                    id: apply
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Import"
                    enabled: !Firewall.busy && path.text.trim() !== ""
                    onClicked: Firewall.importFile(path.text.trim())
                }
            }
        }
    }

    SettingRow {
        visible: Firewall.installed && Firewall.rules.other > 0
        label: "Other rules: " + Firewall.rules.other
        description: "Managed from the terminal"
    }

    SettingRow {
        visible: Firewall.lastError !== ""
        icon: "\u{f0026}" // alert
        iconColor: Colors.red
        label: "Firewall change failed"
        description: Firewall.lastError
    }
}
