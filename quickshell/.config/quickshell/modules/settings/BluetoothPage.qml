import QtQuick
import Quickshell.Bluetooth
import qs.components
import qs.config
import qs.services

// Settings > Bluetooth. Adapter power and name, paired devices (connect,
// disconnect, battery, and a fold-out with rename, trusted, block, remove)
// and the devices found by the scan (pair). While this page is on screen
// with the adapter on, the computer scans and is visible and pairable;
// all three stop when the page goes away. Pairing prompts come from
// BluetoothAgent (PairingView).
Column {
    id: root

    spacing: Appearance.spacing.xl

    // Scan / visible / pairable only while the page is shown.
    readonly property bool scanning: visible && ShellState.settingsOpen && BluetoothStatus.enabled
    onScanningChanged: BluetoothStatus.discover(scanning)
    Component.onCompleted: if (scanning)
        BluetoothStatus.discover(true)
    Component.onDestruction: BluetoothStatus.discover(false)

    // Row of a paired device that folds open with the less used actions.
    property string openDevice: ""     // address of the folded-open row
    property string confirmRemove: ""  // address waiting for "Remove?"

    // Inline text field (rename): Enter commits, Esc cancels.
    component NameField: Rectangle {
        id: nameField
        property string initial: ""
        readonly property alias text: input.text
        signal committed(string text)
        signal canceled

        width: 220
        height: 30
        radius: height / 2
        color: Colors.surfaceContainer
        border.width: 1
        border.color: input.activeFocus ? Colors.alpha(Colors.primary, 0.7) : Colors.alpha(Colors.foreground, 0.12)

        function start() {
            input.text = initial;
            input.selectAll();
            input.forceActiveFocus();
        }

        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: Appearance.spacing.md
            anchors.rightMargin: Appearance.spacing.md
            verticalAlignment: TextInput.AlignVCenter
            color: Colors.foreground
            selectionColor: Colors.alpha(Colors.primary, 0.4)
            selectedTextColor: Colors.foreground
            font.family: Appearance.font.text
            font.pixelSize: Appearance.font.size.normal
            renderType: Text.NativeRendering
            maximumLength: 248
            clip: true
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    nameField.committed(input.text);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Escape) {
                    nameField.canceled();
                    event.accepted = true;
                }
            }
        }
    }

    // --- Adapter ---
    SettingsCard {
        width: parent.width

        SettingRow {
            label: "Bluetooth"
            description: !BluetoothStatus.available ? "No Bluetooth adapter found" : (BluetoothStatus.enabled ? "Visible to other devices while this page is open" : "Off")
            enabled: BluetoothStatus.available
            control: Toggle {
                checked: BluetoothStatus.enabled
                onToggled: BluetoothStatus.toggle()
            }
        }
        SettingRow {
            id: nameRow
            property bool editing: false
            visible: BluetoothStatus.available
            label: "Computer name"
            description: editing ? "" : (BluetoothStatus.adapter?.name ?? "")
            control: Row {
                spacing: Appearance.spacing.sm
                NameField {
                    id: adapterName
                    visible: nameRow.editing
                    initial: BluetoothStatus.adapter?.name ?? ""
                    onCommitted: text => {
                        BluetoothStatus.setAdapterName(text);
                        nameRow.editing = false;
                    }
                    onCanceled: nameRow.editing = false
                }
                PillButton {
                    text: nameRow.editing ? "Done" : "Rename"
                    onClicked: {
                        if (nameRow.editing) {
                            adapterName.committed(adapterName.text);
                        } else {
                            nameRow.editing = true;
                            adapterName.start();
                        }
                    }
                }
            }
        }
    }

    // --- Paired devices ---
    SettingsCard {
        width: parent.width
        title: "My devices"
        visible: BluetoothStatus.available
        opacity: BluetoothStatus.enabled ? 1 : 0.5

        Repeater {
            model: BluetoothStatus.paired

            SettingRow {
                id: devRow
                required property var modelData
                readonly property var dev: modelData
                readonly property bool open: root.openDevice === dev.address
                readonly property int battery: BluetoothStatus.batteryPercent(dev)
                readonly property bool hasError: BluetoothStatus.lastErrorDevice === dev.address && BluetoothStatus.lastError !== ""
                property bool renaming: false

                icon: BluetoothStatus.deviceIcon(dev)
                iconColor: dev.connected ? Colors.primary : Colors.foreground
                label: BluetoothStatus.displayName(dev)
                description: BluetoothStatus.deviceStatus(dev) + (battery >= 0 ? " · " + battery + " %" : "")
                control: Row {
                    spacing: Appearance.spacing.sm
                    PillButton {
                        text: devRow.dev.connected ? "Disconnect" : "Connect"
                        enabled: BluetoothStatus.enabled && !devRow.dev.blocked && devRow.dev.state !== BluetoothDeviceState.Connecting && devRow.dev.state !== BluetoothDeviceState.Disconnecting
                        onClicked: devRow.dev.connected ? BluetoothStatus.disconnectDevice(devRow.dev) : BluetoothStatus.connectDevice(devRow.dev)
                    }
                    IconButton {
                        icon: devRow.open ? "\u{f0143}" : "\u{f01d9}" // chevron-up / dots-vertical
                        onClicked: {
                            root.openDevice = devRow.open ? "" : devRow.dev.address;
                            root.confirmRemove = "";
                            devRow.renaming = false;
                        }
                    }
                }
                below: Column {
                    width: parent.width
                    spacing: Appearance.spacing.sm
                    visible: devRow.hasError || devRow.open

                    StyledText {
                        width: parent.width
                        visible: devRow.hasError
                        text: BluetoothStatus.lastError
                        color: Colors.red
                        font.pixelSize: Appearance.font.size.small
                    }

                    // Fold-out: rename, trusted, block, remove.
                    Row {
                        visible: devRow.open && root.confirmRemove !== devRow.dev.address
                        spacing: Appearance.spacing.sm

                        NameField {
                            id: devName
                            visible: devRow.renaming
                            initial: BluetoothStatus.displayName(devRow.dev)
                            onCommitted: text => {
                                BluetoothStatus.rename(devRow.dev, text);
                                devRow.renaming = false;
                            }
                            onCanceled: devRow.renaming = false
                        }
                        PillButton {
                            text: devRow.renaming ? "Done" : "Rename"
                            onClicked: {
                                if (devRow.renaming) {
                                    devName.committed(devName.text);
                                } else {
                                    devRow.renaming = true;
                                    devName.start();
                                }
                            }
                        }
                        PillButton {
                            visible: !devRow.renaming
                            text: "Trusted"
                            icon: devRow.dev.trusted ? "\u{f012c}" : "" // check
                            highlighted: devRow.dev.trusted
                            onClicked: BluetoothStatus.setTrusted(devRow.dev, !devRow.dev.trusted)
                        }
                        PillButton {
                            visible: !devRow.renaming
                            text: devRow.dev.blocked ? "Unblock" : "Block"
                            onClicked: BluetoothStatus.setBlocked(devRow.dev, !devRow.dev.blocked)
                        }
                        PillButton {
                            visible: !devRow.renaming
                            text: "Remove"
                            accent: Colors.red
                            onClicked: root.confirmRemove = devRow.dev.address
                        }
                    }

                    Row {
                        visible: devRow.open && root.confirmRemove === devRow.dev.address
                        spacing: Appearance.spacing.sm

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            rightPadding: Appearance.spacing.sm
                            text: "Remove " + BluetoothStatus.displayName(devRow.dev) + "? It will need to pair again."
                        }
                        PillButton {
                            text: "Cancel"
                            onClicked: root.confirmRemove = ""
                        }
                        PillButton {
                            text: "Remove"
                            highlighted: true
                            accent: Colors.red
                            onClicked: {
                                root.confirmRemove = "";
                                root.openDevice = "";
                                BluetoothStatus.forget(devRow.dev);
                            }
                        }
                    }
                }
            }
        }
        SettingRow {
            visible: BluetoothStatus.paired.length === 0
            label: "No paired devices"
            description: "Devices you pair appear here"
        }
    }

    // --- Devices found by the scan ---
    SettingsCard {
        width: parent.width
        title: "Other devices" + (BluetoothStatus.adapter?.discovering ? "  ·  searching…" : "")
        visible: BluetoothStatus.enabled

        Repeater {
            model: BluetoothStatus.others

            SettingRow {
                id: otherRow
                required property var modelData
                readonly property var dev: modelData
                readonly property bool hasError: BluetoothStatus.lastErrorDevice === dev.address && BluetoothStatus.lastError !== ""

                icon: BluetoothStatus.deviceIcon(dev)
                label: BluetoothStatus.displayName(dev)
                description: dev.pairing ? "Pairing..." : (hasError ? BluetoothStatus.lastError : "")
                control: PillButton {
                    text: otherRow.dev.pairing ? "Cancel" : "Pair"
                    highlighted: !otherRow.dev.pairing
                    onClicked: otherRow.dev.pairing ? BluetoothStatus.cancelPair(otherRow.dev) : BluetoothStatus.pair(otherRow.dev)
                }
            }
        }
        SettingRow {
            visible: BluetoothStatus.others.length === 0
            label: "Looking for devices"
            description: "Put the device in pairing mode to see it here"
        }
    }
}
