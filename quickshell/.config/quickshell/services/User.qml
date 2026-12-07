pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "UserLogic.js" as Logic

// The account behind Settings > User. Changes run scripts/user-profile.sh,
// one at a time. The login name is read-only: usermod refuses to rename a
// user with a running session.
//
// qs ipc call user info | avatar <path> | removeAvatar | name <real name> | host <hostname>
Singleton {
    id: root

    property string hostName: ""
    readonly property bool busy: proc.running
    property string error: ""

    property string _action: ""
    property string _value: ""

    function setAvatar(path) {
        _run("avatar", path);
    }

    function removeAvatar() {
        _run("remove-avatar", "");
    }

    function setName(name) {
        const n = name.trim();
        if (!Logic.validName(n)) {
            error = I18n.tr("The name cannot contain : , or =");
            return;
        }
        _run("name", n);
    }

    function setHost(host) {
        const h = host.trim();
        if (!Logic.validHost(h)) {
            error = I18n.tr("Use letters, digits and hyphens (at most 63)");
            return;
        }
        _run("host", h);
    }

    function _run(action, value) {
        if (proc.running)
            return;
        error = "";
        _action = action;
        _value = value;
        proc.command = ["sh", Quickshell.shellDir + "/scripts/user-profile.sh", action, value];
        proc.running = true;
    }

    function _done(code) {
        const out = stdout.text.trim();
        const err = stderr.text.trim().split("\n").pop();
        if (code === 0) {
            if (_action === "avatar")
                Settings.profile.avatar = out;
            else if (_action === "remove-avatar")
                Settings.profile.avatar = "";
            else if (_action === "name")
                Settings.profile.name = ""; // the system name is used
        } else if (_action === "name") {
            // The shell still shows the name when the system refuses it.
            Settings.profile.name = _value;
            error = I18n.tr("Saved for the shell only: %1").arg(err);
        } else {
            error = err || I18n.tr("The change failed");
        }
        hostFile.reload();
    }

    Process {
        id: proc
        stdout: StdioCollector {
            id: stdout
            waitForEnd: true
        }
        stderr: StdioCollector {
            id: stderr
            waitForEnd: true
        }
        onExited: code => root._done(code)
    }

    FileView {
        id: hostFile
        path: "/etc/hostname"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.hostName = text().trim()
    }

    IpcHandler {
        target: "user"
        function info(): string {
            return JSON.stringify({
                user: Settings.userName,
                name: Settings.displayName,
                avatar: Settings.avatarPath,
                host: root.hostName,
                busy: root.busy,
                error: root.error
            });
        }
        function avatar(path: string): void {
            root.setAvatar(path);
        }
        function removeAvatar(): void {
            root.removeAvatar();
        }
        function name(value: string): void {
            root.setName(value);
        }
        function host(value: string): void {
            root.setHost(value);
        }
    }
}
