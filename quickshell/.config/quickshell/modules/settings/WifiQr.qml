import QtQuick
import Quickshell.Io
import qs.components
import qs.config
import qs.services
import "../../services/NetShareLogic.js" as Logic

// Fold-out under a saved Wi-Fi row: the QR code a phone scans to join, with
// the password hidden until asked for. The password is read when the view
// opens, lives only in it, reaches qrencode on stdin and is never written.
Column {
    id: root

    property string uuid: ""

    property var net: null
    property var code: null
    property string error: ""
    property bool revealed: false
    property string _payload: ""

    spacing: Appearance.spacing.sm
    bottomPadding: Appearance.spacing.xs

    Component.onCompleted: reader.running = true

    Process {
        id: reader
        environment: ({ LC_ALL: "C.UTF-8" })
        command: ["nmcli", "-s", "-t", "-e", "no", "-f", "802-11-wireless.ssid,802-11-wireless.hidden,802-11-wireless-security.key-mgmt,802-11-wireless-security.psk", "connection", "show", "uuid", root.uuid]
        stdout: StdioCollector {
            id: readerOut
        }
        onExited: exitCode => {
            if (exitCode !== 0) {
                root.error = I18n.tr("The saved network could not be read");
                return;
            }
            const net = Logic.parseShare(readerOut.text);
            const result = Logic.wifiPayload(net, I18n.tr);
            if (result.error) {
                root.error = result.error;
                return;
            }
            root.net = net;
            root._payload = result.payload;
            encoder.running = true;
        }
    }

    Process {
        id: encoder
        command: ["qrencode", "-t", "ASCII", "-m", "0", "-o", "-"]
        stdinEnabled: true
        stdout: StdioCollector {
            id: encoderOut
        }
        onStarted: {
            write(root._payload);
            root._payload = "";
            stdinEnabled = false;
        }
        onExited: exitCode => {
            root.code = exitCode === 0 ? Logic.qrRuns(encoderOut.text) : null;
            if (!root.code)
                root.error = I18n.tr("The QR code could not be created");
        }
        // A missing qrencode never emits `exited`.
        onRunningChanged: if (!running)
            Qt.callLater(() => {
                if (root && !root.code && !root.error)
                    root.error = "qrencode is not available";
            })
    }

    StyledText {
        visible: text !== ""
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: root.error || (root.code ? "" : I18n.tr("Reading…"))
        color: root.error ? Colors.red : Colors.foregroundMuted
        font.pixelSize: Appearance.font.size.small
        wrapMode: Text.Wrap
    }

    // Dark on white in every theme: cameras need that contrast.
    Rectangle {
        id: sheet

        readonly property int unit: 4
        readonly property int quiet: unit * 4

        visible: root.code !== null
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.code ? root.code.size * unit + quiet * 2 : 0
        height: width
        radius: Appearance.spacing.sm
        color: "white"

        Repeater {
            model: root.code?.runs ?? []
            Rectangle {
                required property var modelData
                x: sheet.quiet + modelData.x * sheet.unit
                y: sheet.quiet + modelData.y * sheet.unit
                width: modelData.w * sheet.unit
                height: sheet.unit
                color: "black"
                antialiasing: false
            }
        }
    }

    StyledText {
        visible: root.code !== null
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        textFormat: Text.PlainText
        text: root.net?.ssid ?? ""
        elide: Text.ElideRight
    }

    Row {
        visible: root.code !== null && (root.net?.password ?? "") !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Appearance.spacing.sm

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: root.revealed ? (root.net?.password ?? "") : "••••••••"
        }
        PillButton {
            text: root.revealed ? I18n.tr("Hide") : I18n.tr("Show")
            onClicked: root.revealed = !root.revealed
        }
    }
}
