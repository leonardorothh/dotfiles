pragma Singleton

import QtQuick
import Quickshell
import qs.components

// Idle actions (lock, screen off, suspend) driven by `Settings.idle`, so
// changing a timeout applies at once without restarting anything.
// Idle inhibitors (video playback) and Caffeine pause every timer.
Singleton {
    id: root

    readonly property bool idle: lockMonitor.isIdle || screenMonitor.isIdle

    // Dim before the screen goes off. Machines with a light sensor use
    // automatic brightness instead.
    IdleTimer {
        id: dimMonitor
        active: !Caffeine.enabled && !Brightness.hasLightSensor
        seconds: Settings.power.dimMinutes * 60
        onIsIdleChanged: isIdle ? Brightness.dim(Settings.power.dimPercent) : Brightness.undim()
    }

    IdleTimer {
        id: screensaverMonitor
        active: !Caffeine.enabled
        seconds: Settings.idle.screensaverMinutes * 60
        onIsIdleChanged: isIdle ? Screensaver.start() : Screensaver.stop()
    }

    IdleTimer {
        id: lockMonitor
        active: !Caffeine.enabled
        seconds: Settings.idle.lockMinutes * 60
        onIsIdleChanged: if (isIdle)
            Session.lock()
    }

    IdleTimer {
        id: screenMonitor
        active: !Caffeine.enabled
        seconds: Settings.idle.screenOffMinutes * 60
        onIsIdleChanged: {
            if (!isIdle) {
                Session.screensOn();
                return;
            }
            // Nothing to animate on a dark screen (matters with lock off).
            Screensaver.stop();
            Session.screensOff();
        }
    }

    IdleTimer {
        id: suspendMonitor
        active: !Caffeine.enabled
        seconds: Settings.idle.suspendMinutes * 60
        onIsIdleChanged: if (isIdle)
            Session.suspend()
    }
}
