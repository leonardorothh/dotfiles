//@ pragma UseQApplication
import QtQuick
import Quickshell
import qs.services
import qs.config
import qs.modules.bar

// Entry point: instantiates modules only. Modules are added here as they
// are built (bar, osd, notifications, launcher, ...).
ShellRoot {
    Bar {}

    Component.onCompleted: {
        // Touch Colors so the singleton starts loading at startup.
        console.info("rice: shell loaded, ui font", Appearance.font.text, "- colors from", Colors.generatedPath);
    }
}
