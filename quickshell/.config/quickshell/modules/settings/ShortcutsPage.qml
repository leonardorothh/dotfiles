import QtQuick
import Quickshell
import qs.components
import qs.config
import qs.services
import "../../services/KeysLogic.js" as Logic

// Settings > Shortcuts: every bind of Hyprland, to change, turn off or add.
// Changes are part of the draft in services/Input, like the Keyboard page;
// the window's save bar keeps or reverts them.
Column {
    id: root

    spacing: Appearance.spacing.xl

    property string editing: ""     // shortcut id being edited, "+" for a new one
    property string query: ""

    // --- Shortcuts ---
    readonly property var filtered: {
        const q = query.trim().toLowerCase();
        return Input.shortcuts.filter(s => !q || s.name.toLowerCase().includes(q) || s.keys.toLowerCase().includes(q) || s.action.toLowerCase().includes(q) || s.category.toLowerCase().includes(q));
    }
    // Turns a bind back on (toggle or Reset) with its default keys; when
    // another bind took them meanwhile, the editor opens on them instead,
    // so the conflict strip offers Replace.
    property string editStart: ""
    function turnOn(s) {
        if (Input.conflictFor(s.defaultKeys, s.id)) {
            editStart = s.defaultKeys;
            editing = s.id;
            return;
        }
        if (s.custom)
            Input.setCustomEnabled(s.id, true);
        else
            Input.resetShortcut(s.id);
    }

    // In the order of the shortcuts screen (SUPER+K).
    readonly property var categories: Logic.groups(filtered).map(g => g.category)

    SettingsCard {
        width: parent.width
        title: I18n.tr("Shortcuts")

        // While a new shortcut is being added the search field hides (its
        // filter is cleared), so its field is not mistaken for the name.
        SettingRow {
            readonly property bool adding: root.editing === "+"
            label: adding ? I18n.tr("New shortcut") : I18n.tr("Search")
            description: adding ? I18n.tr("Keys, name and action") : I18n.tr("%1 shortcuts").arg(Input.shortcuts.length)
            control: Row {
                visible: root.editing !== "+"
                spacing: Appearance.spacing.sm
                PillButton {
                    text: I18n.tr("Show on screen")
                    icon: "\u{f030c}" // keyboard
                    onClicked: {
                        ShellState.settingsOpen = false;
                        Quickshell.execDetached(["qs", "ipc", "call", "keys", "open"]);
                    }
                }
                PillButton {
                    text: I18n.tr("Add shortcut")
                    icon: "\u{f0415}" // plus
                    onClicked: {
                        search.text = "";
                        root.editing = "+";
                    }
                }
            }
            below: Column {
                width: parent.width
                spacing: Appearance.spacing.sm
                TextField {
                    id: search
                    visible: root.editing !== "+"
                    width: parent.width
                    placeholder: I18n.tr("Search shortcuts by name, key or command")
                    onTextChanged: root.query = text
                }
                Loader {
                    width: parent.width
                    active: root.editing === "+"
                    height: item ? item.implicitHeight : 0
                    sourceComponent: ShortcutEditor {
                        entry: null
                        onDone: root.editing = ""
                    }
                }
            }
        }
    }

    Repeater {
        // ScriptModel keeps the cards (and an open editor) when the list is
        // rebuilt: every draft change and every catalog reload.
        model: ScriptModel {
            values: root.categories
        }

        SettingsCard {
            id: group
            required property string modelData
            width: root.width
            title: I18n.tr(modelData) // i18n-dynamic: names from binds.lua, see scripts/i18n-extract.sh

            Repeater {
                model: ScriptModel {
                    values: root.filtered.filter(s => s.category === group.modelData)
                    objectProp: "id"
                }

                SettingRow {
                    id: srow
                    required property var modelData
                    readonly property var s: modelData
                    label: I18n.tr(s.name) // i18n-dynamic: custom shortcuts are the user's own text
                    description: (s.disabled ? I18n.tr("Off") + " · " : "") + (s.conflict ? I18n.tr("Conflict") + " · " : "") + s.action
                    icon: s.conflict ? "\u{f0026}" : ""
                    iconColor: Colors.yellow

                    control: Row {
                        spacing: Appearance.spacing.sm

                        KeyChips {
                            anchors.verticalCenter: parent.verticalCenter
                            keys: srow.s.disabled ? srow.s.defaultKeys : (srow.s.group ? srow.s.defaultKeys : srow.s.keys)
                            dim: srow.s.disabled
                        }
                        PillButton {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: srow.s.changed
                            text: I18n.tr("Reset")
                            onClicked: root.turnOn(srow.s)
                        }
                        Toggle {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: srow.s.editable && !srow.s.group
                            checked: !srow.s.disabled
                            onToggled: checked ? Input.turnOff(srow.s.id) : root.turnOn(srow.s)
                        }
                        IconButton {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: srow.s.editable && !srow.s.group && !srow.s.disabled
                            icon: "\u{f03eb}" // pencil
                            onClicked: {
                                root.editStart = "";
                                root.editing = root.editing === srow.s.id ? "" : srow.s.id;
                            }
                        }
                        IconButton {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: srow.s.custom
                            icon: "\u{f01b4}" // delete
                            onClicked: Input.removeCustom(srow.s.id)
                        }
                    }
                    below: Loader {
                        width: parent.width
                        active: root.editing === srow.s.id
                        height: item ? item.implicitHeight : 0
                        sourceComponent: ShortcutEditor {
                            entry: srow.s
                            startKeys: root.editStart
                            onDone: root.editing = ""
                        }
                    }
                }
            }
        }
    }
}
