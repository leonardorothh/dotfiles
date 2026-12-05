import QtQuick
import Quickshell.Wayland

// IdleMonitor whose timeout may change. A plain IdleMonitor stops firing for
// good once `timeout` changes after creation (Quickshell 0.3.2), which also
// happens at startup when the settings load. Disabling and enabling it again
// registers a new notification. Set `seconds` and `active`, not `timeout`
// and `enabled`.
IdleMonitor {
    id: root

    property int seconds: 0
    property bool active: true
    property bool _fresh: true

    enabled: active && seconds > 0 && _fresh
    timeout: Math.max(1, seconds)
    respectInhibitors: true

    onSecondsChanged: {
        _fresh = false;
        Qt.callLater(() => root._fresh = true);
    }
}
