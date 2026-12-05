import QtQuick
import Quickshell
import qs.components
import qs.config
import qs.services
import "../../services/KeyboardLogic.js" as Keyboard

// Settings > Keyboard & Mouse. Keyboard layouts and repeat, pointer,
// touchpad and global shortcuts. Every change is a draft in services/Input
// (Hyprland follows it live); the window's save bar keeps or reverts it.
// A row the user changed offers "Default", which goes back to the value in
// the hand-written hypr lua/config/input.lua.
Column {
    id: root

    spacing: Appearance.spacing.xl

    property string editing: ""     // shortcut id being edited, "+" for a new one
    property string query: ""

    readonly property var layouts: Input.value("layouts") ?? []
    readonly property var capsOptions: [
        {
            value: "normal",
            label: "Caps Lock"
        },
        {
            value: "ctrl",
            label: "Ctrl"
        },
        {
            value: "esc",
            label: "Esc"
        },
        {
            value: "off",
            label: "Nothing"
        }
    ]
    readonly property var switchOptions: [
        {
            value: "grp:alt_shift_toggle",
            label: "Alt + Shift"
        },
        {
            value: "grp:win_space_toggle",
            label: "Super + Space"
        },
        {
            value: "grp:ctrl_shift_toggle",
            label: "Ctrl + Shift"
        },
        {
            value: "grp:caps_toggle",
            label: "Caps Lock"
        },
        {
            value: "",
            label: "None"
        }
    ]

    function layoutLabel(l) {
        return Keyboard.label(l, Input.layoutsAvailable);
    }

    // "Default" button for rows the user changed.
    component DefaultButton: PillButton {
        property string key: ""
        visible: Input.isSet(key)
        text: "Default"
        onClicked: Input.resetKey(key)
    }

    component ToggleRow: SettingRow {
        id: trow
        property string key: ""
        control: Row {
            spacing: Appearance.spacing.sm
            DefaultButton {
                anchors.verticalCenter: parent.verticalCenter
                key: trow.key
            }
            Toggle {
                anchors.verticalCenter: parent.verticalCenter
                checked: !!Input.value(trow.key)
                onToggled: Input.set(trow.key, !checked)
            }
        }
    }

    component SliderRow: SettingRow {
        id: srow
        property string key: ""
        property real from: 0
        property real to: 1
        property real step: 0.1
        property string unit: ""
        property int decimals: 0
        valueText: Number(Input.value(key) ?? 0).toFixed(decimals) + unit
        control: DefaultButton {
            key: srow.key
        }
        below: StepSlider {
            width: parent.width
            from: srow.from
            to: srow.to
            stepSize: srow.step
            value: Input.value(srow.key) ?? 0
            onMoved: v => Input.set(srow.key, Math.round(v / srow.step) * srow.step)
            onCommitted: v => Input.set(srow.key, Math.round(v / srow.step) * srow.step)
        }
    }

    // --- Keyboard ---
    SettingsCard {
        width: parent.width
        title: "Keyboard"

        SettingRow {
            label: "Layouts"
            description: root.layouts.length > 1 ? "The highlighted one is in use; SUPER+M switches" : "Add another to switch between them"
            control: Row {
                spacing: Appearance.spacing.sm
                DefaultButton {
                    anchors.verticalCenter: parent.verticalCenter
                    key: "layouts"
                }
                Dropdown {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 200
                    searchable: true
                    current: "Add layout"
                    model: Input.layoutsAvailable.map(l => l.description)
                    onSelected: v => {
                        const l = Input.layoutsAvailable.find(x => x.description === v);
                        if (l && !root.layouts.some(x => x.layout === l.layout && (x.variant ?? "") === l.variant))
                            Input.set("layouts", root.layouts.concat([
                                {
                                    layout: l.layout,
                                    variant: l.variant
                                }
                            ]));
                    }
                }
            }
            below: Flow {
                width: parent.width
                spacing: Appearance.spacing.xs

                Repeater {
                    model: root.layouts
                    Rectangle {
                        required property var modelData
                        required property int index
                        height: 30
                        width: chipRow.implicitWidth + Appearance.spacing.md * 2
                        radius: height / 2
                        color: Colors.surfaceContainer
                        border.width: index === 0 && root.layouts.length > 1 ? 1 : 0
                        border.color: Colors.primary

                        Row {
                            id: chipRow
                            anchors.centerIn: parent
                            spacing: Appearance.spacing.xs
                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.layoutLabel(modelData)
                            }
                            IconButton {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: root.layouts.length > 1
                                size: 20
                                icon: "\u{f0156}" // close
                                onClicked: Input.set("layouts", root.layouts.filter((_, i) => i !== index))
                            }
                        }
                    }
                }
            }
        }
        SettingRow {
            visible: root.layouts.length > 1
            label: "Switch layouts with"
            control: Dropdown {
                width: 160
                model: root.switchOptions.map(o => o.label)
                current: root.switchOptions.find(o => o.value === (Input.value("switchKeys") ?? ""))?.label ?? "None"
                onSelected: v => Input.set("switchKeys", root.switchOptions.find(o => o.label === v).value)
            }
        }
        SettingRow {
            label: "Caps Lock key acts as"
            control: Row {
                spacing: Appearance.spacing.sm
                DefaultButton {
                    anchors.verticalCenter: parent.verticalCenter
                    key: "capsLock"
                }
                Dropdown {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 140
                    model: root.capsOptions.map(o => o.label)
                    current: root.capsOptions.find(o => o.value === (Input.value("capsLock") ?? "normal"))?.label ?? "Caps Lock"
                    onSelected: v => Input.set("capsLock", root.capsOptions.find(o => o.label === v).value)
                }
            }
        }
        SliderRow {
            label: "Repeat delay"
            description: "Time before a held key repeats"
            key: "repeatDelay"
            from: 150
            to: 1000
            step: 50
            unit: " ms"
        }
        SliderRow {
            label: "Repeat rate"
            key: "repeatRate"
            from: 10
            to: 60
            step: 5
            unit: " / s"
        }
        ToggleRow {
            label: "Num Lock on at start"
            key: "numlock"
        }
        SettingRow {
            label: "Try it"
            below: TextField {
                width: parent.width
                placeholder: "Hold a key here to feel the repeat"
            }
        }
    }

    // --- Pointer ---
    SettingsCard {
        width: parent.width
        title: "Mouse & pointer"

        SliderRow {
            label: "Pointer speed"
            key: "sensitivity"
            from: -1
            to: 1
            step: 0.1
            decimals: 1
        }
        SettingRow {
            label: "Acceleration"
            description: "Flat moves the pointer exactly as far as the mouse"
            control: Row {
                spacing: Appearance.spacing.sm
                DefaultButton {
                    anchors.verticalCenter: parent.verticalCenter
                    key: "accelProfile"
                }
                Segmented {
                    anchors.verticalCenter: parent.verticalCenter
                    options: [
                        {
                            value: "adaptive",
                            label: "Adaptive"
                        },
                        {
                            value: "flat",
                            label: "Flat"
                        }
                    ]
                    current: Input.value("accelProfile") ?? "adaptive"
                    onSelected: v => Input.set("accelProfile", v)
                }
            }
        }
        SliderRow {
            label: "Scroll speed"
            key: "scrollFactor"
            from: 0.2
            to: 3
            step: 0.1
            decimals: 1
            unit: "×"
        }
        ToggleRow {
            label: "Natural scrolling"
            description: "Content follows the wheel, like on a phone"
            key: "naturalScroll"
        }
        ToggleRow {
            label: "Left-handed"
            description: "Swap the left and right buttons"
            key: "leftHanded"
        }
        ToggleRow {
            label: "Focus follows mouse"
            description: "Windows take the focus when the pointer enters them"
            key: "followMouse"
        }
    }

    // --- Touchpad ---
    SettingsCard {
        visible: Input.hasTouchpad
        width: parent.width
        title: "Touchpad"

        ToggleRow {
            label: "Natural scrolling"
            key: "touchpad.naturalScroll"
        }
        ToggleRow {
            label: "Tap to click"
            key: "touchpad.tapToClick"
        }
        ToggleRow {
            label: "Disable while typing"
            key: "touchpad.disableWhileTyping"
        }
        SettingRow {
            label: "Right click"
            description: root.clickDescription
            control: Row {
                spacing: Appearance.spacing.sm
                DefaultButton {
                    anchors.verticalCenter: parent.verticalCenter
                    key: "touchpad.clickMethod"
                }
                Segmented {
                    anchors.verticalCenter: parent.verticalCenter
                    options: [
                        {
                            value: "areas",
                            label: "Corner"
                        },
                        {
                            value: "fingers",
                            label: "Two fingers"
                        }
                    ]
                    current: Input.value("touchpad.clickMethod") ?? "areas"
                    onSelected: v => Input.set("touchpad.clickMethod", v)
                }
            }
        }
        ToggleRow {
            label: "Swipe with three fingers to change workspace"
            description: "Applies on save (reloads Hyprland)"
            key: "touchpad.swipeWorkspaces"
        }
    }
    readonly property string clickDescription: (Input.value("touchpad.clickMethod") ?? "areas") === "fingers" ? "Click with two fingers for a right click" : "Click the bottom-right corner for a right click"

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

    readonly property var categories: {
        const out = [];
        for (const s of filtered)
            if (!out.includes(s.category))
                out.push(s.category);
        return out;
    }

    SettingsCard {
        width: parent.width
        title: "Shortcuts"

        // While a new shortcut is being added the search field hides (its
        // filter is cleared), so its field is not mistaken for the name.
        SettingRow {
            readonly property bool adding: root.editing === "+"
            label: adding ? "New shortcut" : "Search"
            description: adding ? "Keys, name and action" : Input.shortcuts.length + " shortcuts"
            control: PillButton {
                visible: root.editing !== "+"
                text: "Add shortcut"
                icon: "\u{f0415}" // plus
                onClicked: {
                    search.text = "";
                    root.editing = "+";
                }
            }
            below: Column {
                width: parent.width
                spacing: Appearance.spacing.sm
                TextField {
                    id: search
                    visible: root.editing !== "+"
                    width: parent.width
                    placeholder: "Search shortcuts by name, key or command"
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
            title: modelData

            Repeater {
                model: ScriptModel {
                    values: root.filtered.filter(s => s.category === group.modelData)
                    objectProp: "id"
                }

                SettingRow {
                    id: srow
                    required property var modelData
                    readonly property var s: modelData
                    label: s.name
                    description: (s.disabled ? "Off · " : "") + (s.conflict ? "Conflict · " : "") + s.action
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
                            text: "Reset"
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
