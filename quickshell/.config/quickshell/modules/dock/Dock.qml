import QtQuick
import Quickshell
import qs.services

// The dock: one window per screen on the chosen edge, none while turned off.
Scope {
    Variants {
        model: DockSettings.enabled ? Quickshell.screens : []

        DockPanel {}
    }
}
