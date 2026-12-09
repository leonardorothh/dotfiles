import QtQuick
import Quickshell
import qs.services

// One black overlay per screen while the screensaver is up; nothing exists
// otherwise.
Scope {
    Variants {
        model: Screensaver.active ? Quickshell.screens : []

        ScreensaverWindow {
            required property var modelData
            screen: modelData
        }
    }
}
