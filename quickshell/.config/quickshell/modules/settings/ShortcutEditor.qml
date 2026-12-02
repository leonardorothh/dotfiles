import QtQuick
import qs.components
import qs.config
import qs.services

// Inline editor for one shortcut (Settings > Keyboard & Mouse). For a base
// bind only the keys change; a custom bind (or a new one, `entry: null`)
// also has a name and an action. Changes go to the Input draft (previewed
// live, kept on Save). Recording sends Hyprland to an empty submap so even
// bound combos reach this window; Esc there cancels (Hyprland handles it).
Column {
    id: root

    property var entry: null          // Input.shortcuts item, or null for a new one
    property string startKeys: ""     // keys to start with instead of the entry's (turning a bind back on)
    signal done

    readonly property bool isNew: entry === null
    readonly property bool isCustom: isNew || (entry?.custom ?? false)

    property string name: entry?.name ?? ""
    property string keys: startKeys || entry?.keys || entry?.defaultKeys || ""
    property string actionType: entry?.customAction?.type ?? "exec"
    property string command: entry?.customAction?.type === "exec" ? entry.customAction.command : ""
    property int shellIndex: 0
    property int windowIndex: 0
    property int workspace: 1
    property bool recording: false

    readonly property var shellActions: [
        {
            label: "Open launcher",
            target: "launcher",
            fn: "toggle",
            args: []
        },
        {
            label: "Open clipboard",
            target: "launcher",
            fn: "open",
            args: ["clipboard"]
        },
        {
            label: "Open emoji picker",
            target: "launcher",
            fn: "open",
            args: ["emoji"]
        },
        {
            label: "Open settings",
            target: "settings",
            fn: "toggle",
            args: []
        },
        {
            label: "Lock screen",
            target: "lock",
            fn: "lock",
            args: []
        },
        {
            label: "Control center",
            target: "island",
            fn: "open",
            args: ["general"]
        },
        {
            label: "Notifications",
            target: "island",
            fn: "open",
            args: ["overview"]
        },
        {
            label: "Wallpapers",
            target: "island",
            fn: "open",
            args: ["wallpaper"]
        },
        {
            label: "Clear notifications",
            target: "notifs",
            fn: "clear",
            args: []
        },
        {
            label: "Toggle Do Not Disturb",
            target: "notifs",
            fn: "dnd",
            args: []
        },
        {
            label: "Random wallpaper",
            target: "wallpaper",
            fn: "random",
            args: []
        }
    ]
    readonly property var windowActions: [
        {
            label: "Close window",
            action: "close"
        },
        {
            label: "Toggle floating",
            action: "float"
        },
        {
            label: "Toggle fullscreen",
            action: "fullscreen"
        },
        {
            label: "Toggle pseudotile",
            action: "pseudo"
        },
        {
            label: "Go to workspace",
            action: "workspace"
        },
        {
            label: "Move window to workspace",
            action: "movetoworkspace"
        }
    ]

    readonly property var conflict: keys ? Input.conflictFor(keys, entry?.id ?? "") : null

    function action() {
        if (actionType === "shell") {
            const s = shellActions[shellIndex];
            return {
                type: "shell",
                target: s.target,
                fn: s.fn,
                args: s.args
            };
        }
        if (actionType === "window") {
            const w = windowActions[windowIndex];
            const a = {
                type: "window",
                action: w.action
            };
            if (w.action === "workspace" || w.action === "movetoworkspace")
                a.arg = workspace;
            return a;
        }
        return {
            type: "exec",
            command: command.trim()
        };
    }

    readonly property bool canApply: !recording && keys !== "" && (!isCustom || (name.trim() !== "" && (actionType !== "exec" || command.trim() !== "")))

    function apply(replace) {
        if (conflict && (!replace || conflict.fixed))
            return;
        if (replace) {
            if (!Input.turnOff(conflict.id))
                return;
        }
        if (isNew)
            Input.addCustom(name.trim(), keys, action());
        else if (isCustom)
            Input.updateCustom(entry.id, name.trim(), keys, action());
        else
            Input.setKeys(entry.id, keys);
        done();
    }

    function startRecording() {
        recording = true;
        Input.beginCapture();
        catcher.forceActiveFocus();
    }
    function stopRecording() {
        if (!recording)
            return;
        recording = false;
        Input.endCapture();
    }

    // Qt key -> Hyprland key name. Shifted digits fall back to their key
    // position; anything unknown becomes code:<xkb keycode>.
    function keyName(event) {
        const k = event.key;
        if (k >= Qt.Key_A && k <= Qt.Key_Z)
            return String.fromCharCode(k);
        if (k >= Qt.Key_0 && k <= Qt.Key_9)
            return String.fromCharCode(k);
        if (k >= Qt.Key_F1 && k <= Qt.Key_F24)
            return "F" + (k - Qt.Key_F1 + 1);
        const named = {
            [Qt.Key_Print]: "Print",
            [Qt.Key_Return]: "Return",
            [Qt.Key_Enter]: "KP_Enter",
            [Qt.Key_Space]: "space",
            [Qt.Key_Tab]: "Tab",
            [Qt.Key_Backtab]: "Tab",
            [Qt.Key_Backspace]: "BackSpace",
            [Qt.Key_Delete]: "Delete",
            [Qt.Key_Insert]: "Insert",
            [Qt.Key_Home]: "Home",
            [Qt.Key_End]: "End",
            [Qt.Key_PageUp]: "Prior",
            [Qt.Key_PageDown]: "Next",
            [Qt.Key_Left]: "left",
            [Qt.Key_Right]: "right",
            [Qt.Key_Up]: "up",
            [Qt.Key_Down]: "down",
            [Qt.Key_Comma]: "comma",
            [Qt.Key_Period]: "period",
            [Qt.Key_Minus]: "minus",
            [Qt.Key_Equal]: "equal",
            [Qt.Key_Slash]: "slash",
            [Qt.Key_Backslash]: "backslash",
            [Qt.Key_Semicolon]: "semicolon",
            [Qt.Key_Apostrophe]: "apostrophe",
            [Qt.Key_BracketLeft]: "bracketleft",
            [Qt.Key_BracketRight]: "bracketright",
            [Qt.Key_QuoteLeft]: "grave",
            [Qt.Key_Ccedilla]: "ccedilla"
        };
        if (named[k])
            return named[k];
        const sc = event.nativeScanCode;
        if (sc >= 10 && sc <= 19)
            return String((sc - 9) % 10);
        return sc > 0 ? "code:" + sc : "";
    }

    readonly property var _modifierKeys: [Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_AltGr, Qt.Key_Hyper_L, Qt.Key_Hyper_R, Qt.Key_CapsLock]

    spacing: Appearance.spacing.sm
    width: parent?.width ?? implicitWidth

    Connections {
        target: Input
        function onCaptureCancelled() {
            root.recording = false;
        }
    }
    Component.onDestruction: stopRecording()
    onVisibleChanged: if (!visible)
        stopRecording()

    // Name (custom only)
    TextField {
        visible: root.isCustom
        width: parent.width
        placeholder: "Name"
        text: root.name
        onTextChanged: root.name = text
    }

    // Keys
    Rectangle {
        width: parent.width
        height: 44
        radius: Appearance.rounding.normal
        color: Colors.surfaceContainer
        border.width: 1
        border.color: root.recording ? Colors.primary : Colors.alpha(Colors.border, 0.6)

        Item {
            id: catcher
            anchors.fill: parent
            focus: root.recording
            Keys.onPressed: event => {
                event.accepted = true;
                if (!root.recording || root._modifierKeys.includes(event.key))
                    return;
                const name = root.keyName(event);
                if (!name)
                    return;
                const m = event.modifiers;
                const mods = [];
                if (m & Qt.MetaModifier)
                    mods.push("SUPER");
                if (m & Qt.ControlModifier)
                    mods.push("CTRL");
                if (m & Qt.AltModifier)
                    mods.push("ALT");
                if (m & Qt.ShiftModifier)
                    mods.push("SHIFT");
                root.keys = mods.concat([name]).join(" + ");
                root.stopRecording();
            }
            onActiveFocusChanged: if (!activeFocus)
                root.stopRecording()
        }

        StyledText {
            visible: root.recording || root.keys === ""
            anchors.left: parent.left
            anchors.leftMargin: Appearance.spacing.md
            anchors.verticalCenter: parent.verticalCenter
            text: root.recording ? "Press the new shortcut… (Esc cancels)" : "No keys"
            color: Colors.foregroundMuted
        }
        KeyChips {
            visible: !root.recording
            anchors.left: parent.left
            anchors.leftMargin: Appearance.spacing.md
            anchors.verticalCenter: parent.verticalCenter
            keys: root.keys
        }
        PillButton {
            anchors.right: parent.right
            anchors.rightMargin: Appearance.spacing.xs + 2
            anchors.verticalCenter: parent.verticalCenter
            text: root.recording ? "Cancel" : "Record"
            icon: root.recording ? "" : "\u{f044a}" // record-rec
            onClicked: root.recording ? root.stopRecording() : root.startRecording()
        }
    }

    // Action (custom only)
    Column {
        visible: root.isCustom
        width: parent.width
        height: visible ? implicitHeight : 0
        spacing: Appearance.spacing.sm

        Segmented {
            options: [
                {
                    value: "exec",
                    label: "App or command"
                },
                {
                    value: "shell",
                    label: "Shell action"
                },
                {
                    value: "window",
                    label: "Window action"
                }
            ]
            current: root.actionType
            onSelected: v => root.actionType = v
        }

        Row {
            visible: root.actionType === "exec"
            width: parent.width
            height: visible ? implicitHeight : 0
            spacing: Appearance.spacing.sm

            TextField {
                width: parent.width - appPick.width - parent.spacing
                placeholder: "Command, e.g. kitty -e btop"
                text: root.command
                onTextChanged: root.command = text
            }
            Dropdown {
                id: appPick
                width: 180
                searchable: true
                current: "Pick an app"
                model: Apps.entries.map(e => e.name)
                onSelected: v => {
                    const e = Apps.entries.find(x => x.name === v);
                    if (e)
                        root.command = e.execString.replace(/%[a-zA-Z]/g, "").trim();
                    if (root.name.trim() === "")
                        root.name = "Open " + v;
                }
            }
        }

        Dropdown {
            visible: root.actionType === "shell"
            width: 260
            model: root.shellActions.map(s => s.label)
            current: root.shellActions[root.shellIndex].label
            onSelected: v => {
                root.shellIndex = root.shellActions.findIndex(s => s.label === v);
                if (root.name.trim() === "")
                    root.name = v;
            }
        }

        Row {
            visible: root.actionType === "window"
            height: visible ? implicitHeight : 0
            spacing: Appearance.spacing.sm

            Dropdown {
                width: 260
                model: root.windowActions.map(w => w.label)
                current: root.windowActions[root.windowIndex].label
                onSelected: v => {
                    root.windowIndex = root.windowActions.findIndex(w => w.label === v);
                    if (root.name.trim() === "")
                        root.name = v;
                }
            }
            Dropdown {
                readonly property string a: root.windowActions[root.windowIndex].action
                visible: a === "workspace" || a === "movetoworkspace"
                width: 80
                model: ["1", "2", "3", "4", "5", "6", "7", "8", "9", "10"]
                current: String(root.workspace)
                onSelected: v => root.workspace = parseInt(v)
            }
        }
    }

    // Conflict
    Rectangle {
        visible: root.conflict !== null && !root.recording
        width: parent.width
        height: visible ? conflictRow.implicitHeight + Appearance.spacing.sm * 2 : 0
        radius: Appearance.rounding.normal
        color: Colors.alpha(Colors.yellow, 0.14)

        Row {
            id: conflictRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: Appearance.spacing.md
            spacing: Appearance.spacing.sm

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                icon: "\u{f0026}" // alert
                color: Colors.yellow
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: "Used by " + (root.conflict?.name ?? "") + (root.conflict?.fixed ? " (fixed, pick other keys)" : " · Replace turns it off")
            }
        }
    }

    // Buttons
    Row {
        anchors.right: parent.right
        spacing: Appearance.spacing.sm

        PillButton {
            text: "Cancel"
            onClicked: {
                root.stopRecording();
                root.done();
            }
        }
        PillButton {
            visible: root.conflict !== null && !root.conflict.fixed
            text: "Replace"
            enabled: root.canApply
            onClicked: root.apply(true)
        }
        PillButton {
            visible: root.conflict === null
            text: root.isNew ? "Add" : "Apply"
            icon: "\u{f012c}" // check
            highlighted: true
            enabled: root.canApply
            onClicked: root.apply(false)
        }
    }

    Component.onCompleted: {
        const a = entry?.customAction;
        if (a?.type === "shell")
            shellIndex = Math.max(0, shellActions.findIndex(s => s.target === a.target && s.fn === a.fn && JSON.stringify(s.args) === JSON.stringify(a.args ?? [])));
        if (a?.type === "window") {
            windowIndex = Math.max(0, windowActions.findIndex(w => w.action === a.action));
            if (a.arg)
                workspace = a.arg;
        }
    }
}
