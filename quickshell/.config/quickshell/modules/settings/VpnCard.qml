import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import qs.config
import qs.services

// Settings > Network > VPN: WireGuard and OpenVPN profiles (connect toggle,
// state, remove with confirmation) and "Import…" for a .conf / .ovpn file.
// An .ovpn that asks for a login opens a username/password row first.
// `page` is the NetworkPage: its `expanded` key keeps one row open.
SettingsCard {
    id: root

    required property Item page

    title: I18n.tr("VPN")

    // File picker found once (zenity, else kdialog, else a path field).
    property string picker: ""
    property string pendingPath: ""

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
                const path = text.trim().split("\n")[0] ?? "";
                if (path)
                    root.importFile(path);
            }
        }
    }

    function browse() {
        if (picker === "zenity")
            chooser.command = ["zenity", "--file-selection", "--title=Import VPN", "--file-filter=VPN | *.conf *.ovpn"];
        else if (picker === "kdialog")
            chooser.command = ["kdialog", "--getopenfilename", Quickshell.env("HOME"), "*.conf *.ovpn"];
        else {
            page.toggle("vpnpath");
            return;
        }
        chooser.running = true;
    }

    // Asks for a login first when the .ovpn needs one.
    function importFile(path) {
        pendingPath = path;
        Network.vpnNeedsLogin(path, needs => {
            if (needs && Network.openvpnAvailable) {
                loginUser.text = "";
                loginPw.text = "";
                page.expanded = "vpnlogin";
            } else {
                page.expanded = "";
                Network.vpnImport(path, "", "");
            }
        });
    }

    function typeLabel(t) {
        return t === "wireguard" ? "WireGuard" : t === "openvpn" ? "OpenVPN" : "VPN";
    }

    function stateLabel(v) {
        if (Network.vpnError.uuid === v.uuid)
            return Network.vpnError.text;
        if (v.state === "activated")
            return I18n.tr("Connected");
        if (v.state === "activating" || Network.vpnBusy === v.uuid)
            return I18n.tr("Connecting…");
        if (v.state === "deactivating")
            return I18n.tr("Disconnecting…");
        return I18n.tr("Not connected");
    }

    // --- Import ---
    SettingRow {
        icon: "\u{f0415}" // plus
        label: I18n.tr("Import VPN…")
        description: Network.openvpnAvailable ? I18n.tr("WireGuard .conf or OpenVPN .ovpn file") : I18n.tr("WireGuard .conf file. %1").arg(Network.openvpnHint)
        control: PillButton {
            text: Network.vpnBusy === "import" ? I18n.tr("Importing…") : I18n.tr("Import…")
            enabled: Network.vpnBusy === ""
            onClicked: root.browse()
        }
        below: Column {
            width: parent.width
            height: visible ? implicitHeight : 0
            visible: root.page.expanded === "vpnpath" || root.page.expanded === "vpnlogin" || errorText.text !== ""
            spacing: Appearance.spacing.sm

            Row {
                visible: root.page.expanded === "vpnpath"
                spacing: Appearance.spacing.sm
                TextField {
                    id: pathField
                    width: 320
                    placeholder: I18n.tr("Path to a .conf or .ovpn file")
                    valid: Network.vpnFileType(text) !== ""
                    onAccepted: if (valid)
                        root.importFile(text)
                }
                PillButton {
                    text: I18n.tr("Import")
                    highlighted: true
                    enabled: pathField.valid && pathField.text !== ""
                    onClicked: root.importFile(pathField.text)
                }
            }
            Column {
                visible: root.page.expanded === "vpnlogin"
                spacing: Appearance.spacing.sm
                StyledText {
                    text: I18n.tr("This VPN asks for a login. It is stored by NetworkManager.")
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small
                }
                Row {
                    spacing: Appearance.spacing.sm
                    TextField {
                        id: loginUser
                        width: 160
                        placeholder: I18n.tr("Username")
                    }
                    TextField {
                        id: loginPw
                        width: 160
                        password: true
                        placeholder: I18n.tr("Password")
                        onAccepted: importLogin.clicked()
                    }
                    PillButton {
                        text: I18n.tr("Cancel")
                        onClicked: root.page.expanded = ""
                    }
                    PillButton {
                        id: importLogin
                        text: I18n.tr("Import")
                        highlighted: true
                        enabled: loginUser.text !== "" && loginPw.text !== ""
                        onClicked: {
                            root.page.expanded = "";
                            Network.vpnImport(root.pendingPath, loginUser.text, loginPw.text);
                            loginPw.text = "";
                        }
                    }
                }
            }
            StyledText {
                id: errorText
                width: parent.width
                visible: text !== ""
                text: Network.vpnError.uuid === "import" ? Network.vpnError.text : ""
                color: Colors.red
                wrapMode: Text.Wrap
                font.pixelSize: Appearance.font.size.small
            }
        }
    }

    // --- Profiles ---
    Repeater {
        model: ScriptModel {
            values: Network.vpns
            objectProp: "uuid"
        }

        SettingRow {
            id: vpnRow
            required property var modelData
            readonly property var vpn: Network.vpns.find(v => v.uuid === modelData.uuid) ?? modelData
            readonly property bool on: vpn.state === "activated" || vpn.state === "activating"
            readonly property string removeKey: "vpnremove:" + vpn.uuid

            icon: "\u{f0582}" // vpn
            iconColor: Network.vpnError.uuid === vpn.uuid ? Colors.red : vpn.state === "activated" ? Colors.primary : Colors.foreground
            label: vpn.name
            description: root.typeLabel(vpn.type) + " · " + root.stateLabel(vpn)
            control: Row {
                spacing: Appearance.spacing.sm
                Toggle {
                    anchors.verticalCenter: parent.verticalCenter
                    checked: vpnRow.on
                    enabled: Network.vpnBusy === ""
                    onToggled: vpnRow.on ? Network.vpnDown(vpnRow.vpn.uuid) : Network.vpnUp(vpnRow.vpn.uuid)
                }
                PillButton {
                    text: I18n.tr("Remove")
                    accent: Colors.red
                    onClicked: root.page.toggle(vpnRow.removeKey)
                }
            }
            below: Row {
                height: visible ? implicitHeight : 0
                visible: root.page.expanded === vpnRow.removeKey
                spacing: Appearance.spacing.sm
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    rightPadding: Appearance.spacing.sm
                    text: I18n.tr("Remove %1? Its keys and login are deleted.").arg(vpnRow.vpn.name)
                }
                PillButton {
                    text: I18n.tr("Cancel")
                    onClicked: root.page.expanded = ""
                }
                PillButton {
                    text: I18n.tr("Remove")
                    highlighted: true
                    accent: Colors.red
                    onClicked: {
                        root.page.expanded = "";
                        Network.vpnRemove(vpnRow.vpn.uuid);
                    }
                }
            }
        }
    }

    SettingRow {
        visible: Network.vpns.length === 0
        label: I18n.tr("No VPN profiles")
        description: I18n.tr("Imported profiles appear here")
    }
}
