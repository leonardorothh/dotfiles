import QtQuick
import Quickshell
import qs.components
import qs.config
import qs.services
import "../../services/NetworkLogic.js" as Logic
import "../../services/WifiBandLogic.js" as BandLogic

// Settings > Network. Wi-Fi power and the current network, networks found
// by the scan (connect, password, Enterprise form), "Join other network",
// saved networks (auto-connect, forget), Ethernet (on top while connected),
// VPN, SSH server, firewall, proxy and the speed test. Each connection folds out its details and
// IPv4/DNS editor (ConnectionDetails). Scanning runs only while this page is
// on screen. One row is expanded at a time.
Column {
    id: root

    spacing: Appearance.spacing.xl

    // "Available networks" holds still: the page scans for a few seconds when
    // it opens (or on Rescan) and then keeps that result, so the rows do not
    // move under the pointer or the focused field.
    readonly property bool wanted: visible && ShellState.settingsOpen && Network.wifiEnabled
    property bool scanning: false
    property bool showAll: false
    property var found: [] // [{name, signalStrength, security}]
    readonly property var listed: Logic.listedNetworks(found, listSsid, showAll, 10)

    // While a form is open or a connection is running, nothing may move: no
    // scan, the same rows, and the cards above the list keep their height.
    readonly property bool engaged: /^(pw|eap):|^hidden$/.test(expanded) || Network.busy !== ""
    property bool holding: false
    property string listSsid: "" // left out of the list
    property real heldHeight: 0
    // Cards on screen when the hold began: they stay while the link is down,
    // so the held height is not left blank.
    property bool heldCurrent: false
    property bool heldQuality: false
    property string heldUuid: "" // keeps the band selector, and so the height

    // Released later: a failed attempt reopens its form right after.
    onEngagedChanged: engaged ? holding = true : Qt.callLater(release)
    function release() {
        if (!engaged)
            holding = false;
    }
    function syncListSsid() {
        if (!holding)
            listSsid = Network.ssid;
    }
    onHoldingChanged: {
        if (holding) {
            heldHeight = above.implicitHeight;
            heldCurrent = Network.activeWifi !== null;
            heldQuality = NetQuality.ifname !== "";
            heldUuid = currentSaved?.uuid ?? "";
            scanTime.stop();
            scanning = false;
        } else {
            syncListSsid();
        }
    }

    function takeResult() {
        found = Network.networks.map(n => ({
                    name: n.name,
                    signalStrength: n.signalStrength,
                    security: n.security
                }));
    }
    function rescan() {
        if (holding)
            return;
        takeResult();
        scanning = true;
        scanTime.restart();
    }
    onWantedChanged: {
        if (wanted) {
            rescan();
        } else {
            scanTime.stop();
            scanning = false;
            showAll = false;
        }
    }
    onScanningChanged: Network.scan(scanning, root)
    Component.onCompleted: {
        syncListSsid();
        if (wanted)
            rescan();
    }
    Component.onDestruction: {
        Network.scan(false, root);
        Network.clearError();
    }

    Timer {
        id: scanTime
        interval: 8000
        onTriggered: {
            root.takeResult();
            root.scanning = false;
        }
    }
    Connections {
        target: Network
        function onRestarted() {
            if (root.wanted)
                root.rescan();
        }
    }
    // The first results may arrive after the page opened with nothing.
    Connections {
        target: Network
        enabled: root.scanning && root.listed.total === 0
        function onNetworksChanged() {
            root.takeResult();
        }
    }

    // Expanded row: "pw:<ssid>", "eap:<ssid>", "details:<uuid>",
    // "forget:<uuid>", "hidden", "vpnpath", "vpnlogin", "vpnremove:<uuid>",
    // or "".
    property string expanded: ""

    function toggle(key) {
        expanded = expanded === key ? "" : key;
    }

    // The service asks for a password / the Enterprise form after a failure.
    Connections {
        target: Network
        // A network without a scan row (hidden) keeps its "Join other
        // network" form open, which shows the error.
        function onNeedsPasswordChanged() {
            if (Network.needsPassword && root.hasRow(Network.needsPassword))
                root.expanded = "pw:" + Network.needsPassword;
        }
        function onNeedsEnterpriseChanged() {
            if (Network.needsEnterprise && root.hasRow(Network.needsEnterprise))
                root.expanded = "eap:" + Network.needsEnterprise;
        }
        // Close the form of the network that just connected.
        function onSsidChanged() {
            root.syncListSsid();
            if (Network.ssid && (root.expanded === "pw:" + Network.ssid || root.expanded === "eap:" + Network.ssid || root.expanded === "hidden"))
                root.expanded = "";
        }
    }

    function hasRow(ssid) {
        return listed.rows.some(n => n.name === ssid);
    }

    function errorFor(ssid) {
        return Network.lastError.ssid === ssid ? Network.lastError.text : "";
    }

    // By name too: with two adapters the first active profile may be the other's.
    readonly property var currentSaved: Network.saved.find(s => s.active && s.ssid === Network.ssid) ?? Network.saved.find(s => s.active) ?? null

    // Saved profiles locked to a band offer the way back in their row.
    function readLocks() {
        if (shown)
            WifiBand.refreshLocks(Network.saved.map(s => s.uuid));
    }
    Connections {
        target: Network
        function onSavedChanged() {
            root.readLocks();
        }
    }
    onShownChanged: {
        if (shown)
            readLocks();
        else
            Network.clearError();
    }
    // On screen: secrets are read and probes run only then.
    readonly property bool shown: visible && ShellState.settingsOpen

    Column {
        id: above
        width: parent.width
        height: root.holding ? Math.max(implicitHeight, root.heldHeight) : implicitHeight
        spacing: root.spacing

        EthernetCard {
            width: parent.width
            page: root
            onTop: true
        }

        // --- Wi-Fi ---
        SettingsCard {
            width: parent.width

            SettingRow {
                label: I18n.tr("Wi-Fi")
                // A band change in progress owns the connection.
                description: !Network.wifiAvailable ? I18n.tr("Blocked by a hardware switch or key: unblock it on the computer") : (Network.wifiEnabled ? "" : I18n.tr("Off"))
                descriptionColor: Network.wifiAvailable ? Colors.foregroundMuted : Colors.red
                enabled: Network.wifiAvailable && !WifiBand.busy
                control: Toggle {
                    checked: Network.wifiEnabled
                    onToggled: Network.toggleWifi()
                }
            }
            SettingRow {
                id: currentRow
                readonly property bool linked: Network.activeWifi !== null
                visible: linked || (root.holding && root.heldCurrent)
                readonly property string key: "current:" + (root.currentSaved?.uuid ?? "")
                readonly property string qrKey: "qr:current:" + (root.currentSaved?.uuid ?? "")
                icon: Network.signalIcon(Network.signal)
                iconColor: Colors.primary
                label: linked ? Network.ssid : (Network.busy || root.listSsid)
                description: linked ? I18n.tr("Connected · %1 · %2 %").arg(Network.securityLabel(Network.activeWifi)).arg(Math.round(Network.signal * 100)) : (Network.busy !== "" ? I18n.tr("Connecting…") : I18n.tr("Not connected"))
                control: Row {
                    visible: currentRow.linked
                    spacing: Appearance.spacing.sm
                    PillButton {
                        text: I18n.tr("Disconnect")
                        enabled: !WifiBand.busy
                        onClicked: Network.disconnectWifi()
                    }
                    IconButton {
                        visible: root.currentSaved !== null && !root.currentSaved.enterprise
                        icon: root.expanded === currentRow.qrKey ? "\u{f0143}" : "\u{f0432}" // chevron-up / qrcode
                        onClicked: root.toggle(currentRow.qrKey)
                    }
                    IconButton {
                        icon: root.expanded === currentRow.key ? "\u{f0143}" : "\u{f02fd}" // chevron-up / information-outline
                        enabled: root.currentSaved !== null
                        onClicked: root.toggle(currentRow.key)
                    }
                }
                below: Column {
                    width: parent.width
                    height: visible ? implicitHeight : 0
                    // Not by height: inside a hidden Column the selector measures 0.
                    visible: currentDetails.active || currentQr.active || (bandLoader.item?.offered ?? false)
                    spacing: Appearance.spacing.sm

                    Loader {
                        id: bandLoader
                        width: parent.width
                        // A sized Loader sizes its item: read the implicit height.
                        height: item?.offered ? item.implicitHeight : 0
                        readonly property string uuid: root.currentSaved?.uuid ?? (root.holding && !currentRow.linked ? root.heldUuid : "")
                        active: root.shown && uuid !== ""
                        enabled: currentRow.linked
                        sourceComponent: BandSelector {
                            uuid: bandLoader.uuid
                            ssid: currentRow.linked ? Network.ssid : root.listSsid
                        }
                    }

                    Loader {
                        id: currentDetails
                        width: parent.width
                        // An inactive Loader keeps its last size: collapse it.
                        height: item ? item.implicitHeight : 0
                        active: root.expanded === currentRow.key && root.currentSaved !== null
                        visible: active
                        enabled: !WifiBand.busy
                        sourceComponent: ConnectionDetails {
                            uuid: root.currentSaved?.uuid ?? ""
                            active: true
                        }
                    }
                    Loader {
                        id: currentQr
                        width: parent.width
                        height: item ? item.implicitHeight : 0
                        active: root.shown && root.expanded === currentRow.qrKey && root.currentSaved !== null
                        visible: active
                        sourceComponent: WifiQr {
                            uuid: root.currentSaved?.uuid ?? ""
                        }
                    }
                }
            }
            SettingRow {
                visible: Network.portal
                icon: "\u{f059f}" // web
                iconColor: Colors.yellow
                label: I18n.tr("Sign-in required")
                description: I18n.tr("This network wants you to log in through a web page")
                control: PillButton {
                    text: I18n.tr("Open")
                    highlighted: true
                    onClicked: Network.openPortal()
                }
            }
            SettingRow {
                label: I18n.tr("Wi-Fi not working?")
                description: Network.restarting ? I18n.tr("Restarting…") : (Network.restartError || I18n.tr("Unblocks the radio and turns it off and on"))
                descriptionColor: Network.restartError !== "" && !Network.restarting ? Colors.red : Colors.foregroundMuted
                control: PillButton {
                    text: I18n.tr("Restart Wi-Fi")
                    enabled: !Network.restarting && !WifiBand.busy
                    onClicked: Network.restartWifi()
                }
            }
            // Revert armed on a profile whose details are closed: keep it visible.
            SettingRow {
                visible: Network.pendingRevert !== null && root.expanded !== "details:" + Network.pendingRevert.uuid && root.expanded !== "current:" + Network.pendingRevert.uuid
                icon: "\u{f0450}" // restore
                iconColor: Colors.yellow
                label: I18n.tr("IP settings changed")
                description: I18n.tr("They revert automatically unless you keep them")
                control: Row {
                    spacing: Appearance.spacing.sm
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
            }
        }

        QualityCard {
            width: parent.width
            active: root.shown
            hold: root.holding && root.heldQuality
        }
    }

    // --- Available networks ---
    SettingsCard {
        width: parent.width
        enabled: !WifiBand.busy
        opacity: enabled ? 1 : 0.45
        visible: Network.wifiEnabled
        title: I18n.tr("Available networks") + (root.scanning ? "  ·  " + I18n.tr("scanning…") : "")

        Repeater {
            // Matched by name: a new scan result keeps the delegates (and
            // what is typed in their forms).
            model: ScriptModel {
                values: root.listed.rows
                objectProp: "name"
            }

            SettingRow {
                id: netRow
                required property var modelData
                readonly property var net: root.found.find(n => n.name === modelData.name) ?? modelData
                readonly property string ssid: net.name
                readonly property string kind: Network.securityKind(net)
                readonly property bool known: Network.savedFor(ssid) !== null
                readonly property bool connecting: Network.busy === ssid
                readonly property string error: root.errorFor(ssid)

                icon: Network.signalIcon(net.signalStrength)
                label: ssid
                opacity: kind === "unsupported" ? 0.5 : 1
                description: {
                    const parts = [];
                    if (connecting)
                        return I18n.tr("Connecting…");
                    parts.push(kind === "unsupported" ? I18n.tr("Unsupported security (%1)").arg(Network.securityLabel(net)) : Network.securityLabel(net));
                    if (known)
                        parts.push(I18n.tr("Saved"));
                    return parts.join(" · ");
                }
                control: Row {
                    spacing: Appearance.spacing.sm
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: netRow.kind !== "open"
                        icon: "\u{f033e}" // lock
                        color: Colors.foregroundMuted
                    }
                    PillButton {
                        visible: netRow.kind !== "unsupported"
                        text: I18n.tr("Connect")
                        enabled: !netRow.connecting && Network.busy === ""
                        onClicked: Network.connectNetwork(netRow.ssid, netRow.net)
                    }
                }
                below: Column {
                    width: parent.width
                    height: visible ? implicitHeight : 0
                    spacing: Appearance.spacing.sm
                    visible: netRow.error !== "" || root.expanded === "pw:" + netRow.ssid || root.expanded === "eap:" + netRow.ssid

                    StyledText {
                        visible: netRow.error !== ""
                        text: netRow.error
                        color: Colors.red
                        font.pixelSize: Appearance.font.size.small
                    }
                    Row {
                        id: pwRow
                        visible: root.expanded === "pw:" + netRow.ssid
                        spacing: Appearance.spacing.sm
                        onVisibleChanged: if (visible)
                            pw.focusField()
                        TextField {
                            id: pw
                            width: 240
                            password: true
                            placeholder: I18n.tr("Password")
                            valid: Network.validPsk(text)
                            onAccepted: if (valid)
                                Network.connectWithPassword(netRow.ssid, text)
                            onCanceled: root.expanded = ""
                        }
                        PillButton {
                            text: I18n.tr("Cancel")
                            onClicked: root.expanded = ""
                        }
                        PillButton {
                            text: I18n.tr("Connect")
                            highlighted: true
                            enabled: pw.valid && !netRow.connecting
                            onClicked: Network.connectWithPassword(netRow.ssid, pw.text)
                        }
                    }
                    Loader {
                        id: eapLoader
                        width: parent.width
                        active: root.expanded === "eap:" + netRow.ssid
                        visible: active
                        sourceComponent: EnterpriseForm {
                            ssid: netRow.ssid
                            onCanceled: root.expanded = ""
                            Component.onCompleted: focusFirst()
                        }
                    }
                }
            }
        }

        SettingRow {
            label: root.listed.total === 0 ? (root.scanning ? I18n.tr("Looking for networks") : I18n.tr("No networks found")) : I18n.tr("%1 of %2 networks").arg(root.listed.rows.length).arg(root.listed.total)
            description: root.listed.total === 0 ? I18n.tr("Networks in range appear here") : I18n.tr("Strongest first")
            control: Row {
                spacing: Appearance.spacing.sm
                PillButton {
                    visible: root.listed.total > 10
                    text: root.showAll ? I18n.tr("Show fewer") : I18n.tr("Show all")
                    onClicked: root.showAll = !root.showAll
                }
                PillButton {
                    text: root.scanning ? I18n.tr("Scanning…") : I18n.tr("Rescan")
                    enabled: !root.scanning && !root.holding
                    onClicked: root.rescan()
                }
            }
        }

        // --- Join other network (hidden SSID) ---
        SettingRow {
            id: hiddenRow
            icon: "\u{f0415}" // plus
            label: I18n.tr("Join other network…")
            description: I18n.tr("A network that does not broadcast its name")
            property string security: "psk"
            control: IconButton {
                icon: root.expanded === "hidden" ? "\u{f0143}" : "\u{f0140}" // chevron-up / chevron-down
                onClicked: root.toggle("hidden")
            }
            below: Column {
                width: parent.width
                height: visible ? implicitHeight : 0
                visible: root.expanded === "hidden"
                spacing: Appearance.spacing.sm

                Row {
                    spacing: Appearance.spacing.sm
                    TextField {
                        id: hiddenSsid
                        width: 200
                        placeholder: I18n.tr("Network name")
                    }
                    Segmented {
                        options: [
                            {
                                value: "open",
                                label: I18n.tr("Open")
                            },
                            {
                                value: "psk",
                                label: I18n.tr("Password")
                            },
                            {
                                value: "enterprise",
                                label: I18n.tr("Enterprise")
                            }
                        ]
                        current: hiddenRow.security
                        onSelected: v => hiddenRow.security = v
                    }
                }
                Row {
                    visible: hiddenRow.security !== "enterprise"
                    spacing: Appearance.spacing.sm
                    TextField {
                        id: hiddenPw
                        visible: hiddenRow.security === "psk"
                        width: 200
                        password: true
                        placeholder: I18n.tr("Password")
                        valid: Network.validPsk(text)
                    }
                    PillButton {
                        text: I18n.tr("Join")
                        highlighted: true
                        enabled: hiddenSsid.text !== "" && (hiddenRow.security === "open" || hiddenPw.valid) && Network.busy === ""
                        onClicked: Network.connectHidden(hiddenSsid.text, hiddenRow.security, hiddenPw.text, {})
                    }
                }
                Loader {
                    width: parent.width
                    active: root.expanded === "hidden" && hiddenRow.security === "enterprise"
                    visible: active
                    sourceComponent: EnterpriseForm {
                        ssid: hiddenSsid.text
                        hidden: true
                        onCanceled: root.expanded = ""
                    }
                }
                StyledText {
                    visible: text !== ""
                    text: root.errorFor(hiddenSsid.text)
                    color: Colors.red
                    font.pixelSize: Appearance.font.size.small
                }
            }
        }
    }

    // --- Saved networks ---
    SettingsCard {
        width: parent.width
        title: I18n.tr("Saved networks")
        visible: Network.saved.length > 0
        enabled: !WifiBand.busy
        opacity: enabled ? 1 : 0.45

        Repeater {
            // Matched by uuid: each refresh builds new objects, the delegates
            // (and an open IP editor) stay.
            model: ScriptModel {
                values: Network.saved
                objectProp: "uuid"
            }

            SettingRow {
                id: savedRow
                required property var modelData
                readonly property var prof: Network.saved.find(s => s.uuid === modelData.uuid) ?? modelData
                readonly property string detailsKey: "details:" + prof.uuid
                readonly property string forgetKey: "forget:" + prof.uuid
                readonly property string qrKey: "qr:" + prof.uuid

                icon: prof.enterprise ? "\u{f0306}" : "\u{f05a9}" // key / wifi
                iconColor: prof.active ? Colors.primary : Colors.foreground
                label: prof.name
                readonly property string error: root.errorFor(prof.ssid)
                descriptionColor: error !== "" && !prof.active ? Colors.red : Colors.foregroundMuted
                description: {
                    if (Network.busy === prof.ssid && !prof.active)
                        return I18n.tr("Connecting…");
                    if (error !== "" && !prof.active)
                        return error;
                    const parts = [];
                    if (prof.active)
                        parts.push(I18n.tr("Connected"));
                    else if (prof.lastUsed > 0)
                        parts.push(I18n.tr("Last used %1").arg(new Date(prof.lastUsed * 1000).toLocaleDateString(I18n.locale, "d MMM yyyy")));
                    else
                        parts.push(I18n.tr("Never used"));
                    if (prof.enterprise)
                        parts.push(I18n.tr("Enterprise"));
                    if (prof.hidden)
                        parts.push(I18n.tr("Hidden"));
                    if (prof.ssid !== prof.name)
                        parts.push(prof.ssid);
                    return parts.join(" · ");
                }
                control: Row {
                    spacing: Appearance.spacing.sm
                    PillButton {
                        visible: !savedRow.prof.active
                        text: I18n.tr("Connect")
                        enabled: Network.busy === "" && Network.wifiEnabled
                        onClicked: Network.connectSaved(savedRow.prof.uuid, savedRow.prof.ssid, savedRow.prof.enterprise)
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.tr("Auto-connect")
                        color: Colors.foregroundMuted
                        font.pixelSize: Appearance.font.size.small
                    }
                    Toggle {
                        anchors.verticalCenter: parent.verticalCenter
                        checked: savedRow.prof.autoconnect
                        onToggled: Network.setAutoconnect(savedRow.prof.uuid, !savedRow.prof.autoconnect)
                    }
                    PillButton {
                        visible: !savedRow.prof.active && WifiBand.locks[savedRow.prof.uuid] !== undefined
                        text: I18n.tr("Unlock %1").arg(BandLogic.label(WifiBand.locks[savedRow.prof.uuid] ?? ""))
                        onClicked: WifiBand.unlock(savedRow.prof.uuid)
                    }
                    IconButton {
                        visible: !savedRow.prof.enterprise
                        icon: root.expanded === savedRow.qrKey ? "\u{f0143}" : "\u{f0432}" // chevron-up / qrcode
                        onClicked: root.toggle(savedRow.qrKey)
                    }
                    IconButton {
                        icon: root.expanded === savedRow.detailsKey ? "\u{f0143}" : "\u{f02fd}"
                        onClicked: root.toggle(savedRow.detailsKey)
                    }
                    PillButton {
                        text: I18n.tr("Forget")
                        accent: Colors.red
                        onClicked: root.toggle(savedRow.forgetKey)
                    }
                }
                below: Column {
                    width: parent.width
                    height: visible ? implicitHeight : 0
                    visible: root.expanded === savedRow.forgetKey || detailsLoader.active || qrLoader.active
                    spacing: Appearance.spacing.sm

                    Row {
                        visible: root.expanded === savedRow.forgetKey
                        spacing: Appearance.spacing.sm
                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            rightPadding: Appearance.spacing.sm
                            text: I18n.tr("Forget %1? The password is deleted.").arg(savedRow.prof.name)
                        }
                        PillButton {
                            text: I18n.tr("Cancel")
                            onClicked: root.expanded = ""
                        }
                        PillButton {
                            text: I18n.tr("Forget")
                            highlighted: true
                            accent: Colors.red
                            onClicked: {
                                root.expanded = "";
                                Network.forget(savedRow.prof.uuid);
                            }
                        }
                    }
                    Loader {
                        id: qrLoader
                        width: parent.width
                        height: item ? item.implicitHeight : 0
                        active: root.shown && root.expanded === savedRow.qrKey
                        visible: active
                        sourceComponent: WifiQr {
                            uuid: savedRow.prof.uuid
                        }
                    }
                    Loader {
                        id: detailsLoader
                        width: parent.width
                        active: root.expanded === savedRow.detailsKey
                        visible: active
                        sourceComponent: ConnectionDetails {
                            uuid: savedRow.prof.uuid
                            active: savedRow.prof.active
                        }
                    }
                }
            }
        }
    }

    EthernetCard {
        width: parent.width
        page: root
    }

    VpnCard {
        width: parent.width
        page: root
    }

    SshCard {
        width: parent.width
    }

    FirewallCard {
        width: parent.width
    }

    DnsCard {
        width: parent.width
    }

    ProxyCard {
        width: parent.width
    }

    SpeedTestCard {
        width: parent.width
        active: root.visible && ShellState.settingsOpen
    }
}
