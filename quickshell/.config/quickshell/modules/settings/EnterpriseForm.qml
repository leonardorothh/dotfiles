import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import qs.config
import qs.services

// WPA-Enterprise (eduroam) form, shown under a network row or in "Join
// other network". Builds the options for Network.connectEnterprise():
// PEAP/TTLS, inner authentication, username, optional anonymous identity,
// password and how to check the server certificate. Connect stays disabled
// until Network.enterpriseError() has nothing to say.
Column {
    id: root

    property string ssid: ""
    property bool hidden: false
    signal canceled

    spacing: Appearance.spacing.sm

    property string eap: "peap"
    property string phase2: "mschapv2"
    property string ca: "system"
    property bool domainTouched: false

    readonly property var phase2Options: eap === "peap" ? ["MSCHAPv2", "GTC"] : ["MSCHAPv2", "PAP"]
    readonly property var caOptions: [I18n.tr("System certificates + domain"), I18n.tr("Don't validate"), I18n.tr("Certificate file")]
    readonly property var caValues: ["system", "none", "file"]

    readonly property var opts: ({
            eap: eap,
            phase2: phase2,
            identity: identity.text,
            anonymousIdentity: anon.text,
            password: pass.text,
            ca: ca,
            domain: domain.text,
            caFile: caFile.text,
            hidden: hidden
        })
    readonly property string problem: Network.enterpriseError(opts)

    function submit() {
        if (problem !== "" || ssid === "")
            return;
        // The form stays open with its values; the page closes it once the
        // network is connected. A failure leaves the password empty.
        if (Network.connectEnterprise(ssid, opts))
            pass.text = "";
    }

    function focusFirst() {
        identity.focusField();
    }

    // Domain follows the part of the username after "@" until edited.
    function syncDomain() {
        if (domainTouched)
            return;
        const at = identity.text.indexOf("@");
        domain.text = at >= 0 ? identity.text.slice(at + 1) : "";
    }

    component FormRow: Row {
        property alias label: lbl.text
        spacing: Appearance.spacing.md
        StyledText {
            id: lbl
            width: 150
            anchors.verticalCenter: parent.verticalCenter
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small + 1
        }
    }

    FormRow {
        label: I18n.tr("Method")
        Segmented {
            options: [
                {
                    value: "peap",
                    label: I18n.tr("PEAP")
                },
                {
                    value: "ttls",
                    label: I18n.tr("TTLS")
                }
            ]
            current: root.eap
            onSelected: v => {
                root.eap = v;
                root.phase2 = "mschapv2";
            }
        }
    }
    FormRow {
        label: I18n.tr("Inner authentication")
        Dropdown {
            width: 160
            model: root.phase2Options
            current: root.phase2Options.find(o => o.toLowerCase() === root.phase2) ?? "MSCHAPv2"
            onSelected: v => root.phase2 = v.toLowerCase()
        }
    }
    FormRow {
        label: I18n.tr("Username")
        TextField {
            id: identity
            width: 260
            placeholder: I18n.tr("Username or e-mail")
            onTextChanged: root.syncDomain()
            onAccepted: pass.focusField()
            onCanceled: root.canceled()
        }
    }
    FormRow {
        label: I18n.tr("Password")
        TextField {
            id: pass
            width: 260
            password: true
            onAccepted: root.submit()
            onCanceled: root.canceled()
        }
    }
    FormRow {
        label: I18n.tr("Anonymous identity")
        TextField {
            id: anon
            width: 260
            placeholder: I18n.tr("Optional")
            onAccepted: root.submit()
            onCanceled: root.canceled()
        }
    }
    FormRow {
        label: I18n.tr("Certificate")
        Dropdown {
            width: 260
            model: root.caOptions
            current: root.caOptions[root.caValues.indexOf(root.ca)]
            onSelected: v => root.ca = root.caValues[root.caOptions.indexOf(v)]
        }
    }
    FormRow {
        visible: root.ca === "system"
        label: I18n.tr("Server domain")
        TextField {
            id: domain
            width: 260
            placeholder: "e.g. university.edu"
            onTextChanged: if (inputFocus)
                root.domainTouched = true
            onAccepted: root.submit()
            onCanceled: root.canceled()
        }
    }
    FormRow {
        visible: root.ca === "file"
        label: I18n.tr("CA certificate")
        Row {
            spacing: Appearance.spacing.sm
            TextField {
                id: caFile
                width: 200
                placeholder: "/path/to/ca.pem"
                onAccepted: root.submit()
                onCanceled: root.canceled()
            }
            PillButton {
                visible: root.picker !== ""
                text: I18n.tr("Browse")
                onClicked: root.browse()
            }
        }
    }
    StyledText {
        visible: root.ca === "none"
        width: parent.width
        wrapMode: Text.WordWrap
        text: I18n.tr("Without validation, a fake network with the same name can capture your password.")
        color: Colors.yellow
        font.pixelSize: Appearance.font.size.small
    }

    Row {
        spacing: Appearance.spacing.sm
        PillButton {
            text: I18n.tr("Cancel")
            onClicked: root.canceled()
        }
        PillButton {
            text: I18n.tr("Connect")
            highlighted: true
            enabled: root.problem === ""
            onClicked: root.submit()
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: Appearance.spacing.sm
            visible: root.problem !== "" && (identity.text !== "" || pass.text !== "")
            text: root.problem
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small
        }
    }

    // File picker for the CA certificate (zenity or kdialog when present).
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
            onStreamFinished: if (text.trim())
                caFile.text = text.trim()
        }
    }
    function browse() {
        if (picker === "zenity")
            chooser.command = ["zenity", "--file-selection", "--title=CA certificate", "--file-filter=Certificates | *.pem *.crt *.cer *.der"];
        else if (picker === "kdialog")
            chooser.command = ["kdialog", "--getopenfilename", Quickshell.env("HOME"), "*.pem *.crt *.cer *.der"];
        else
            return;
        chooser.running = true;
    }
}
