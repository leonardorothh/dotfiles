import QtQuick
import qs.components
import qs.config
import qs.services

// Bluetooth pairing request (services/BluetoothAgent.qml `request`), shown
// as a dialog in the settings window or by the island in `bluetooth` mode.
//   header   device icon, title, device name
//   body     the code to compare or type, or a PIN / passkey field
//   footer   countdown line, Cancel / Pair (Deny / Allow)
// Enter accepts, Esc rejects.
Item {
    id: root

    // Set by the host: true while this view is the one on screen.
    property bool shown: false

    readonly property var request: BluetoothAgent.request
    readonly property string type: request?.type ?? ""
    readonly property string device: request?.deviceName || "the device"
    readonly property bool needsInput: type === "pin" || type === "passkey"
    readonly property bool displayOnly: type === "displayPasskey" || type === "displayPin"
    readonly property bool authorizing: type === "authorize" || type === "authorizeService"

    implicitWidth: Appearance.auth.width
    implicitHeight: column.implicitHeight + Appearance.spacing.lg * 2

    // Common Bluetooth service UUIDs (16-bit part), for authorize prompts.
    readonly property var services: ({
            "1101": "Serial port",
            "1105": "File transfer (OPP)",
            "1106": "File transfer (FTP)",
            "1108": "Headset",
            "110a": "Audio source",
            "110b": "Audio sink",
            "110c": "Remote control",
            "110e": "Remote control",
            "1112": "Headset",
            "1115": "Network (PANU)",
            "1116": "Network (NAP)",
            "111e": "Hands-free",
            "111f": "Hands-free gateway",
            "112f": "Phone book",
            "1132": "Messages",
            "1124": "Input device",
            "1812": "Input device"
        })

    function serviceName(uuid) {
        const short = (uuid || "").toLowerCase().substring(4, 8);
        return services[short] ?? (uuid || "a service");
    }

    function code() {
        if (!request)
            return "";
        if (type === "displayPin")
            return request.pin;
        return String(request.passkey).padStart(6, "0");
    }

    function title() {
        switch (type) {
        case "confirm":
            return "Confirm that " + device + " shows this code";
        case "pin":
            return "Enter the PIN for " + device;
        case "passkey":
            return "Enter the passkey for " + device;
        case "displayPasskey":
        case "displayPin":
            return "Type " + code() + " on " + device + ", then press Enter";
        case "authorize":
            return "Allow " + device + " to pair?";
        case "authorizeService":
            return "Allow " + device + " to use " + serviceName(request?.uuid) + "?";
        }
        return "";
    }

    function canAccept() {
        if (type === "pin")
            return input.text.length >= 1 && input.text.length <= 16;
        if (type === "passkey")
            return /^\d{1,6}$/.test(input.text);
        return !displayOnly;
    }

    function acceptNow() {
        if (canAccept())
            BluetoothAgent.accept(input.text);
    }

    function reset() {
        input.text = "";
        if (shown)
            (needsInput ? input : keyCatcher).forceActiveFocus();
    }

    onShownChanged: if (shown)
        reset()
    onRequestChanged: reset()
    Component.onCompleted: if (shown)
        reset()

    // Countdown to the deadline.
    property real remaining: 1
    Timer {
        interval: 100
        repeat: true
        running: root.shown && root.request !== null
        triggeredOnStart: true
        onTriggered: {
            const r = root.request;
            root.remaining = r ? Math.max(0, (r.deadline - Date.now()) / (r.timeout * 1000)) : 0;
        }
    }

    // Takes Enter / Esc when there is no field.
    Item {
        id: keyCatcher
        focus: !root.needsInput
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                root.acceptNow();
                event.accepted = true;
            } else if (event.key === Qt.Key_Escape) {
                BluetoothAgent.reject();
                event.accepted = true;
            }
        }
    }

    Column {
        id: column
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Appearance.spacing.lg
        anchors.leftMargin: Appearance.spacing.xl
        anchors.rightMargin: Appearance.spacing.xl
        spacing: Appearance.spacing.md

        // ---- Header -------------------------------------------------------

        Row {
            width: parent.width
            spacing: Appearance.spacing.md

            Rectangle {
                id: badge
                anchors.verticalCenter: parent.verticalCenter
                width: Appearance.auth.iconSize
                height: width
                radius: width / 2
                color: Colors.alpha(Colors.primary, 0.18)

                Icon {
                    anchors.centerIn: parent
                    icon: BluetoothStatus.deviceIcon(root.request?.device)
                    color: Colors.primary
                    font.pixelSize: Appearance.font.size.large + 2
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - badge.width - parent.spacing
                spacing: 2

                StyledText {
                    width: parent.width
                    text: root.authorizing ? "Bluetooth access" : "Bluetooth pairing"
                    font.pixelSize: Appearance.font.size.large
                    font.weight: Appearance.font.weight.semibold
                }
                StyledText {
                    width: parent.width
                    text: root.title()
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small + 1
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                }
            }
        }

        // ---- Code to compare or type ---------------------------------------

        StyledText {
            width: parent.width
            visible: root.type === "confirm" || root.displayOnly
            horizontalAlignment: Text.AlignHCenter
            text: root.code().split("").join(" ")
            font.family: Appearance.font.mono
            font.pixelSize: Appearance.font.size.title + 6
            font.weight: Appearance.font.weight.semibold
            color: Colors.foreground
        }

        // ---- PIN / passkey field ------------------------------------------

        Rectangle {
            width: parent.width
            height: Appearance.auth.fieldHeight
            visible: root.needsInput
            radius: height / 2
            color: Colors.surfaceContainer
            border.width: 1
            border.color: input.activeFocus ? Colors.alpha(Colors.primary, 0.7) : Colors.alpha(Colors.foreground, 0.12)

            TextInput {
                id: input
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Appearance.spacing.lg
                anchors.rightMargin: Appearance.spacing.lg
                anchors.verticalCenter: parent.verticalCenter
                color: Colors.foreground
                selectionColor: Colors.alpha(Colors.primary, 0.4)
                selectedTextColor: Colors.foreground
                font.family: Appearance.font.mono
                font.pixelSize: Appearance.font.size.normal
                renderType: Text.NativeRendering
                maximumLength: root.type === "passkey" ? 6 : 16
                validator: RegularExpressionValidator {
                    regularExpression: root.type === "passkey" ? /\d{0,6}/ : /.{0,16}/
                }
                clip: true

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        root.acceptNow();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Escape) {
                        BluetoothAgent.reject();
                        event.accepted = true;
                    }
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: input.text.length === 0
                    text: root.type === "passkey" ? "6-digit passkey" : "PIN"
                    color: Colors.foregroundMuted
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.IBeamCursor
                onPressed: mouse => {
                    input.forceActiveFocus();
                    mouse.accepted = false;
                }
            }
        }

        // ---- Countdown + buttons ------------------------------------------

        ProgressLine {
            width: parent.width
            value: root.remaining
            fill: Colors.alpha(Colors.primary, 0.6)
            thickness: 2
        }

        Row {
            anchors.right: parent.right
            spacing: Appearance.spacing.sm

            PillButton {
                text: root.authorizing ? "Deny" : "Cancel"
                onClicked: BluetoothAgent.reject()
            }
            PillButton {
                visible: !root.displayOnly
                text: root.authorizing ? "Allow" : "Pair"
                highlighted: true
                enabled: root.canAccept()
                onClicked: root.acceptNow()
            }
        }
    }
}
