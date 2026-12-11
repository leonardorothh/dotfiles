import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.services
import "GreeterLogic.js" as Logic

// The greeter: users, sessions, the data of the chosen user and one surface
// per monitor. Installed by tools/install-greeter.sh; see
// design/references/greeter/brief.md.
//
// ATOL_GREETER_PREVIEW=1 shows it in a normal window (tools/greeter/preview.sh).
Scope {
    id: root

    readonly property string dataDir: Quickshell.env("ATOL_GREETER_DIR") || "/var/cache/atol-greeter"
    readonly property string statePath: Quickshell.env("ATOL_GREETER_STATE") || "/var/lib/atol-greeter/state.json"
    readonly property string wallpaperDir: Quickshell.env("ATOL_GREETER_WALLPAPERS") || (Quickshell.env("ATOL_GREETER_SHARE") || "/usr/share/atol-greeter") + "/atol/wallpapers"
    readonly property string defaultWallpaper: "file://" + wallpaperDir + "/atol-" + Theme.mode + ".jpg"
    readonly property bool preview: Quickshell.env("ATOL_GREETER_PREVIEW") === "1"

    property var users: []
    property var sessions: []
    property var user: null
    property var session: null
    property var userInfo: ({})
    readonly property string displayName: userInfo.name || user?.fullName || user?.name || ""

    property string keymap: ""
    property int layoutCount: 0

    property var _state: ({
            user: "",
            session: ""
        })

    readonly property GreeterAuth auth: GreeterAuth {
        user: root.user?.name ?? ""
        command: root.user && root.session ? Logic.launchCommand(root.user, root.session) : []
        environment: root.session ? Logic.launchEnvironment(root.session) : []
        onAccepted: stateFile.setText(JSON.stringify({
            user: root.user.name,
            session: root.session.id
        }) + "\n")
    }

    function fileOf(name, file) {
        return name ? "file://" + dataDir + "/" + name + "/" + file : "";
    }

    function userFile(file) {
        return fileOf(user?.name ?? "", file);
    }

    function selectUser(next) {
        if (!next || next.name === user?.name || auth.unlocking)
            return;
        user = next;
        userInfo = ({});
        _load();
    }

    function stepUser(step) {
        if (users.length > 1)
            selectUser(Logic.next(users, user, step));
    }

    function stepSession(step) {
        session = Logic.next(sessions, session, step);
    }

    function nextLayout() {
        Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]);
    }

    function _load() {
        if (loader.running) {
            loader.pending = true;
            return;
        }
        loader.command = ["sh", Quickshell.shellDir + "/scripts/greeter-load.sh", user?.name ?? ""];
        loader.running = true;
    }

    // Both are read on demand (blocking) at start: the user must be known
    // before anything of theirs is loaded.
    FileView {
        id: passwdFile
        path: "/etc/passwd"
        blockLoading: true
    }

    FileView {
        id: stateFile
        path: root.statePath
        blockLoading: true
        blockWrites: true
        atomicWrites: true
        printErrors: false
    }

    FileView {
        path: root.user ? root.dataDir + "/" + root.user.name + "/user.json" : ""
        printErrors: false
        onLoaded: {
            try {
                root.userInfo = JSON.parse(text());
            } catch (e) {
                root.userInfo = ({});
            }
        }
    }

    Process {
        command: ["sh", Quickshell.shellDir + "/scripts/greeter-sessions.sh"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.sessions = Logic.parseSessions(text);
                root.session = Logic.pick(root.sessions, "id", root._state.session, "hyprland");
            }
        }
    }

    Process {
        id: loader
        property bool pending: false
        onExited: {
            if (pending) {
                pending = false;
                root._load();
                return;
            }
            // The keyboard of this user, through the session's own mapping.
            Quickshell.execDetached(["hyprctl", "eval", 'require("lib.input").apply_input(require("lib.settings").load("input"))']);
            layoutDelay.restart();
        }
    }

    Timer {
        id: layoutDelay
        interval: 200
        onTriggered: devices.running = true
    }

    Process {
        id: devices
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const board = JSON.parse(text).keyboards.find(k => k.main);
                    root.keymap = board.active_keymap;
                    root.layoutCount = board.layout.split(",").length;
                } catch (e) {
                    root.layoutCount = 0;
                }
            }
        }
    }

    Connections {
        target: Hyprland
        enabled: !root.preview
        function onRawEvent(event) {
            if (event.name === "activelayout")
                devices.running = true;
        }
    }

    Component.onCompleted: {
        users = Logic.parseUsers(passwdFile.text());
        _state = Logic.parseState(stateFile.text());
        user = Logic.pick(users, "name", _state.user, "");
        _load();
    }

    Variants {
        model: root.preview ? [] : Quickshell.screens

        PanelWindow {
            required property var modelData

            screen: modelData
            color: "black"
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            WlrLayershell.namespace: "atol-greeter"

            GreeterSurface {
                anchors.fill: parent
                greeter: root
            }
        }
    }

    LazyLoader {
        active: root.preview

        FloatingWindow {
            title: "Atol Greeter preview"
            implicitWidth: 1366
            implicitHeight: 768
            color: "black"

            GreeterSurface {
                anchors.fill: parent
                greeter: root
            }
        }
    }
}
