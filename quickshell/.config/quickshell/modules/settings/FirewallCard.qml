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

    title: I18n.tr("Firewall")

    readonly property bool shown: visible && ShellState.settingsOpen
    // The terminal may have changed the rules since the last look.
    onShownChanged: if (shown) {
        Firewall.refresh();
        Firewall.refreshAddresses();
    }

    // Networks and Tailscale come and go while the page is open.
    Timer {
        interval: 5000
        repeat: true
        running: root.shown
        onTriggered: Firewall.refreshAddresses()
    }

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
        label: I18n.tr("ufw is not installed")
        description: I18n.tr("Install the ufw package to use the firewall")
    }

    SettingRow {
        visible: Firewall.installed && Firewall.locked
        icon: "\u{f033e}" // lock
        label: Firewall.known ? I18n.tr("Rules read as administrator") : I18n.tr("The rules need your password")
        description: I18n.tr("On this system only the administrator may read them")
        control: PillButton {
            text: Firewall.known ? I18n.tr("Refresh") : I18n.tr("Show")
            enabled: !Firewall.busy
            onClicked: Firewall.unlock()
        }
    }

    SettingRow {
        visible: Firewall.installed && Firewall.known
        readonly property bool open: Firewall.policy.input === "ACCEPT"
        icon: "\u{f0498}" // shield
        iconColor: open ? Colors.yellow : (Firewall.enabled ? Colors.primary : Colors.foreground)
        label: I18n.tr("Firewall")
        descriptionColor: open ? Colors.yellow : Colors.foregroundMuted
        description: open ? I18n.tr("Warning: incoming connections are allowed by default") : (Firewall.enabled ? Firewall.policyText : I18n.tr("Off"))
        control: Toggle {
            checked: Firewall.enabled
            enabled: !Firewall.busy
            onToggled: Firewall.setEnabled(!Firewall.enabled)
        }
    }

    SettingRow {
        visible: Firewall.installed && Firewall.known
        label: I18n.tr("Allow other devices to connect")
        description: I18n.tr("Exceptions apply on every network, public ones included.")
    }

    component ExceptionList: Repeater {
        id: list
        property bool imported: false

        // Matched by id: rows stay while the state is read again.
        model: ScriptModel {
            values: Firewall.installed && Firewall.known ? Firewall.exceptions.filter(e => e.imported === list.imported) : []
            objectProp: "id"
        }

        delegate: ExceptionRow {}
    }

    component ExceptionRow: SettingRow {
        id: row
        required property var modelData
        readonly property var item: Firewall.find(modelData.id) ?? modelData
        readonly property string status: Firewall.rules ? Firewall.stateOf(modelData.id) : "off"

        readonly property string note: Firewall.rules ? Firewall.noteOf(modelData.id) : ""

        label: item.title
        // Under SSH: where to point the client.
        description: Firewall.summary(item.specs) + (note ? " · " + note : "") + (modelData.id === "ssh" ? "\n" + Firewall.addressLines : "")
        control: Row {
            spacing: Appearance.spacing.sm
            PillButton {
                anchors.verticalCenter: parent.verticalCenter
                visible: row.item.imported
                text: I18n.tr("Remove")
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

    ExceptionList {}

    // Right under SSH, the usual thing to reach through it.
    SettingRow {
        readonly property bool connected: Firewall.addresses.tailscale !== ""
        label: I18n.tr("Tailscale")
        description: connected ? I18n.tr("Connected. Reaches this computer from anywhere, without passing this firewall.") : I18n.tr("Reach this computer from anywhere. Opens a terminal with the commands.")
        control: Toggle {
            checked: Firewall.addresses.tailscale !== ""
            onToggled: Firewall.setTailscale(Firewall.addresses.tailscale === "")
        }
    }

    ExceptionList {
        imported: true
    }

    SettingRow {
        visible: Firewall.installed && Firewall.known
        label: I18n.tr("Own exceptions")
        description: I18n.tr("From a ufw application profile file")
        control: PillButton {
            visible: root.picker !== ""
            text: I18n.tr("Import…")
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
                    text: I18n.tr("Import")
                    enabled: !Firewall.busy && path.text.trim() !== ""
                    onClicked: Firewall.importFile(path.text.trim())
                }
            }
        }
    }

    SettingRow {
        visible: Firewall.installed && Firewall.otherRules > 0
        label: I18n.tr("Other rules: %1").arg(Firewall.otherRules)
        description: I18n.tr("Managed from the terminal")
    }

    SettingRow {
        visible: Firewall.lastError !== ""
        icon: "\u{f0026}" // alert
        iconColor: Colors.red
        label: I18n.tr("Firewall change failed")
        description: Firewall.lastError
    }
}
