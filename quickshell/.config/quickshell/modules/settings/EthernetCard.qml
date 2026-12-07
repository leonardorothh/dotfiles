import QtQuick
import qs.components
import qs.config
import qs.services

// Settings > Network > Ethernet: one row per wired device with its details
// fold-out. The page holds two instances and shows one: above Wi-Fi while a
// cable is in use (`onTop`), below the saved networks otherwise.
SettingsCard {
    id: root

    property var page
    property bool onTop: false

    title: I18n.tr("Ethernet")
    visible: Network.wiredDevices.length > 0 && onTop === Network.wiredUp

    Repeater {
        // The hidden instance builds no rows: only one editor exists.
        model: root.onTop === Network.wiredUp ? Network.wiredDevices.length : 0

        SettingRow {
            id: row
            required property int index
            readonly property var dev: Network.wiredRows[index] ?? null
            readonly property string uuid: dev?.uuid ?? ""
            // The page's pending-revert row already excludes this key.
            readonly property string key: "details:" + uuid
            readonly property bool open: uuid !== "" && root.page.expanded === key

            icon: "\u{f0200}" // ethernet
            iconColor: dev?.connected ? Colors.primary : Colors.foreground
            label: dev?.name || dev?.ifname || ""
            description: {
                if (!dev?.hasLink)
                    return I18n.tr("Cable unplugged");
                const parts = [dev.connected ? I18n.tr("Connected") : I18n.tr("Not connected")];
                if (dev.address)
                    parts.push(dev.address);
                if (dev.speed > 0)
                    parts.push(dev.speed + " Mb/s");
                return parts.join(" · ");
            }
            control: IconButton {
                icon: row.open ? "\u{f0143}" : "\u{f02fd}" // chevron-up / information-outline
                enabled: row.uuid !== ""
                onClicked: root.page.toggle(row.key)
            }
            below: Loader {
                width: parent.width
                // An inactive Loader keeps its last size: collapse it.
                height: item ? item.implicitHeight : 0
                active: row.open
                visible: active
                sourceComponent: ConnectionDetails {
                    uuid: row.uuid
                    active: true
                }
            }
        }
    }
}
