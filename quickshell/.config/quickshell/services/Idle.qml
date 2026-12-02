pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland

// Idle actions (lock, screen off, suspend) driven by `Settings.idle`, so
// changing a timeout applies at once without restarting anything.
// Idle inhibitors (video playback) pause every timer.
Singleton {
    id: root

    readonly property bool idle: lockMonitor.isIdle || screenMonitor.isIdle

    // Dim before the screen goes off. Machines with a light sensor use
    // automatic brightness instead.
    IdleMonitor {
        id: dimMonitor
        enabled: Settings.power.dimMinutes > 0 && !Brightness.hasLightSensor
        timeout: Math.max(1, Settings.power.dimMinutes) * 60
        respectInhibitors: true
        onIsIdleChanged: isIdle ? Brightness.dim(Settings.power.dimPercent) : Brightness.undim()
    }

    IdleMonitor {
        id: lockMonitor
        enabled: Settings.idle.lockMinutes > 0
        timeout: Math.max(1, Settings.idle.lockMinutes) * 60
        respectInhibitors: true
        onIsIdleChanged: if (isIdle)
            Session.lock()
    }

    IdleMonitor {
        id: screenMonitor
        enabled: Settings.idle.screenOffMinutes > 0
        timeout: Math.max(1, Settings.idle.screenOffMinutes) * 60
        respectInhibitors: true
        onIsIdleChanged: isIdle ? Session.screensOff() : Session.screensOn()
    }

    IdleMonitor {
        id: suspendMonitor
        enabled: Settings.idle.suspendMinutes > 0
        timeout: Math.max(1, Settings.idle.suspendMinutes) * 60
        respectInhibitors: true
        onIsIdleChanged: if (isIdle)
            Session.suspend()
    }
}
