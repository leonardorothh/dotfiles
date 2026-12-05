import QtQuick
import Quickshell
import qs.services

// One overlay per screen, only while a capture is being picked.
Scope {
    Variants {
        model: Capture.active ? Quickshell.screens : []

        CaptureOverlay {
            required property var modelData
            target: modelData
        }
    }
}
