import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import qs.config
import qs.services

// Settings > System > Restore defaults: one area at a time, with a copy kept
// to undo it (scripts/restore-defaults.sh).
SettingsCard {
    id: root

    title: I18n.tr("Restore defaults")

    readonly property string _script: Quickshell.shellDir + "/scripts/restore-defaults.sh"
    readonly property var areas: [
        { domain: "appearance", label: I18n.tr("Appearance") },
        { domain: "bar", label: I18n.tr("Bar") },
        { domain: "dock", label: I18n.tr("Dock") },
        { domain: "hyprland", label: I18n.tr("Windows") },
        { domain: "input", label: I18n.tr("Keyboard & Mouse") },
        { domain: "shortcuts", label: I18n.tr("Shortcuts") },
        { domain: "displays", label: I18n.tr("Displays") },
        { domain: "idle", label: I18n.tr("Idle timers") },
        { domain: "power", label: I18n.tr("Lid and power button") },
        { domain: "notifications", label: I18n.tr("Notifications") },
        { domain: "capture", label: I18n.tr("Screenshot and recording") },
        { domain: "wallpaper", label: I18n.tr("Wallpaper") }
    ]
    property bool shown: false     // the list is folded until asked for
    property string confirm: ""    // domain waiting for the second click
    property var undoable: []      // domains with a copy
    property string message: ""

    Process {
        id: copies
        running: true
        command: ["bash", root._script, "list"]
        stdout: StdioCollector {
            onStreamFinished: root.undoable = text.split("\n").filter(l => l)
        }
    }
    Process {
        id: run
        property string domain: ""
        onExited: code => {
            root.message = code === 0 ? "" : code === 3 ? I18n.tr("Already at the defaults") : I18n.tr("Could not restore it");
            // Hyprland reads its own areas on a reload.
            if (code === 0 && ["hyprland", "input", "shortcuts", "displays"].includes(domain))
                reload.restart();
            copies.running = true;
        }
    }
    Timer {
        id: reload
        interval: 600
        onTriggered: Quickshell.execDetached(["hyprctl", "reload"])
    }
    function apply(domain, undo) {
        if (run.running)
            return;
        confirm = "";
        run.domain = domain;
        run.command = ["bash", _script].concat(undo ? ["undo", domain] : [domain]);
        run.running = true;
    }

    SettingRow {
        label: I18n.tr("Put an area back to how it came")
        description: root.message || I18n.tr("A copy is kept, so it can be undone")
        control: PillButton {
            text: root.shown ? I18n.tr("Hide") : I18n.tr("Choose…")
            onClicked: root.shown = !root.shown
        }
    }

    Repeater {
        model: root.shown ? root.areas : []

        SettingRow {
            id: area
            required property var modelData
            readonly property bool asking: root.confirm === modelData.domain
            label: modelData.label
            control: Row {
                spacing: Appearance.spacing.sm
                PillButton {
                    visible: root.undoable.includes(area.modelData.domain)
                    text: I18n.tr("Undo")
                    onClicked: root.apply(area.modelData.domain, true)
                }
                PillButton {
                    visible: area.asking
                    text: I18n.tr("Cancel")
                    onClicked: root.confirm = ""
                }
                PillButton {
                    text: area.asking ? I18n.tr("Restore now") : I18n.tr("Restore")
                    highlighted: area.asking
                    onClicked: area.asking ? root.apply(area.modelData.domain, false) : root.confirm = area.modelData.domain
                }
            }
        }
    }
}
