import QtQuick
import qs.components
import qs.config
import qs.services

// Settings > Network > SSH server (services/Ssh.qml): starts and stops sshd.
// Separate from the firewall, which only decides who reaches the port.
SettingsCard {
    id: root

    title: I18n.tr("Remote access")

    readonly property bool shown: visible && ShellState.settingsOpen
    onShownChanged: if (shown)
        refresh()

    // A terminal can start or stop it while the page is open.
    Timer {
        interval: 5000
        repeat: true
        running: root.shown
        onTriggered: root.refresh()
    }

    function refresh() {
        Ssh.refresh();
        Firewall.refreshAddresses();
    }

    // The local network cannot get in: say it next to the switch.
    readonly property bool blocked: Ssh.active && Firewall.enabled && Firewall.known && Firewall.stateOf("ssh") === "off"

    SettingRow {
        icon: "\u{f018d}" // console
        iconColor: Ssh.active ? Colors.primary : Colors.foreground
        label: I18n.tr("SSH server")
        description: Ssh.status + (root.blocked ? "\nThe firewall blocks it on the local network" + (Firewall.addresses.tailscale ? "; Tailscale still reaches it" : "") : "")
        control: Toggle {
            checked: Ssh.on
            enabled: Ssh.installed && !Ssh.busy
            onToggled: Ssh.setEnabled(!Ssh.on)
        }
    }

    SettingRow {
        visible: Ssh.lastError !== ""
        icon: "\u{f0026}" // alert
        iconColor: Colors.red
        label: I18n.tr("SSH server change failed")
        description: Ssh.lastError
    }
}
