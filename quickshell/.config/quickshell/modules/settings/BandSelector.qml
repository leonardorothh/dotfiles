import QtQuick
import qs.components
import qs.config
import qs.services
import "../../services/WifiBandLogic.js" as Logic

// Under the connected network: lock it to a band (services/WifiBand.qml).
// Takes no space when the network answers on one band and is not locked.
Column {
    id: root

    property string uuid: ""
    property string ssid: ""

    readonly property bool mine: WifiBand.uuid === uuid
    readonly property string error: WifiBand.errorUuid === uuid ? WifiBand.lastError : ""
    readonly property bool offered: mine && (WifiBand.choices.length > 0 || WifiBand.busy || error !== "")

    spacing: Appearance.spacing.sm
    visible: offered

    function refresh() {
        WifiBand.refresh(uuid, ssid);
    }
    onUuidChanged: refresh()
    Component.onCompleted: refresh()
    // The profile also changes outside this page (a terminal, a revert):
    // `saved` is read again after every NetworkManager event.
    Connections {
        target: Network
        function onSavedChanged() {
            if (!WifiBand.busy)
                root.refresh();
        }
    }
    // Again once a change ends and the network is back.
    Connections {
        target: WifiBand
        function onBusyChanged() {
            if (!WifiBand.busy)
                root.refresh();
        }
    }

    StyledText {
        text: {
            if (WifiBand.busy)
                return I18n.tr("Changing the band…");
            const now = Logic.label(WifiBand.scan.current);
            return now ? I18n.tr("Wi-Fi band  ·  on %1").arg(now) : I18n.tr("Wi-Fi band");
        }
        color: Colors.foregroundMuted
        font.pixelSize: Appearance.font.size.small
    }
    Segmented {
        enabled: !WifiBand.busy && Network.pendingRevert === null
        opacity: enabled ? 1 : 0.45
        options: WifiBand.choices
        current: WifiBand.selected || "auto"
        onSelected: v => {
            if (v !== (WifiBand.selected || "auto"))
                WifiBand.apply(root.uuid, v);
        }
    }
    StyledText {
        visible: root.error !== ""
        width: parent.width
        text: root.error
        color: Colors.red
        font.pixelSize: Appearance.font.size.small
        wrapMode: Text.Wrap
    }
}
