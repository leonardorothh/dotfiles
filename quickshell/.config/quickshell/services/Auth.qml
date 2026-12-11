pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Polkit
import qs.config

// Password prompts shown in the island ("auth" mode). Two sources share one
// request shape, so the view does not care where a prompt came from:
//
//   polkit  this shell is the session's polkit agent (pkexec, run0,
//           systemctl, GUI apps asking for admin rights)
//   sudo    `sudo -A` runs scripts/askpass.sh (SUDO_ASKPASS), which makes a
//           FIFO in $XDG_RUNTIME_DIR and calls `qs ipc call askpass request`.
//           The answer goes back through the FIFO, never as an argument, so
//           it does not show up in /proc/*/cmdline.
//
// One request is shown at a time; the others wait in a queue. A polkit flow
// goes first once the current request ends.
Singleton {
    id: root

    // ---- Current request (read by the view) -------------------------------

    // "" (nothing to show), "polkit" or "sudo".
    property string kind: ""
    readonly property bool active: kind !== ""

    // The polkit flow being shown, or null.
    property var flow: null
    // The sudo request being shown ({ fifo, pid, command, prompt }), or null.
    property var sudo: null

    readonly property string title: kind === "sudo" ? I18n.tr("Run as administrator") : I18n.tr("Authentication required")
    readonly property string message: {
        if (kind === "polkit")
            return flow?.message ?? "";
        if (kind === "sudo")
            return I18n.tr("Enter your password to run this command with sudo.");
        return "";
    }
    // Secondary line: the polkit action id, or the command sudo runs.
    readonly property string detail: kind === "polkit" ? (flow?.actionId ?? "") : (sudo?.command ?? "")
    readonly property string iconName: kind === "polkit" ? (flow?.iconName ?? "") : ""
    readonly property string prompt: {
        const p = kind === "polkit" ? (flow?.inputPrompt ?? "") : (sudo?.prompt ?? "");
        // "Password: " / "[sudo] password for user: " -> "Password"
        return p.indexOf("assword") >= 0 || p.trim() === "" ? I18n.tr("Password") : p.replace(/:\s*$/, "");
    }
    // Show the typed text (polkit asks for that on non-secret questions).
    readonly property bool echo: kind === "polkit" && (flow?.responseVisible ?? false)
    // Waiting for an answer after a submit.
    readonly property bool busy: {
        if (kind === "polkit")
            return !(flow?.isResponseRequired ?? false);
        return _sudoSubmitted;
    }
    // A new prompt checks for a faillock lockout (shown instead of errors).
    onKindChanged: if (kind !== "")
        Faillock.refresh()

    // Last error to show under the field ("" when none).
    property string error: ""
    // Bumped on every failed attempt; the view shakes on change.
    property int failSerial: 0

    // ---- Actions -----------------------------------------------------------

    function submit(text) {
        if (busy)
            return;
        error = "";
        if (kind === "polkit" && flow) {
            flow.submit(text);
        } else if (kind === "sudo" && sudo) {
            _sudoSubmitted = true;
            _answer(sudo.fifo, "+" + text);
        }
    }

    function cancel() {
        if (kind === "polkit" && flow) {
            flow.cancelAuthenticationRequest();
        } else if (kind === "sudo" && sudo) {
            _answer(sudo.fifo, "-");
            _finish();
        }
    }

    // ---- Polkit ------------------------------------------------------------

    PolkitAgent {
        id: agent
        onIsRegisteredChanged: console.info("auth: polkit agent registered:", isRegistered)
        onFlowChanged: root._advance()
    }

    // Without the registration every pkexec waits for a prompt that never
    // comes (seen after Quickshell restarted itself from a crash).
    Timer {
        interval: 5000
        running: true
        onTriggered: if (!agent.isRegistered)
            Quickshell.execDetached(["notify-send", "-u", "critical", "-a", "Atol", I18n.tr("Password prompts are unavailable"), I18n.tr("Log out and in again to change system settings.")])
    }

    // The shown flow: errors and completion.
    Connections {
        target: root.kind === "polkit" ? root.flow : null
        ignoreUnknownSignals: true

        function onAuthenticationFailed() {
            Faillock.refresh();
            root.error = root.flow?.supplementaryMessage || I18n.tr("Wrong password");
            root.failSerial++;
        }
        function onSupplementaryMessageChanged() {
            if (root.flow?.supplementaryIsError && root.flow.supplementaryMessage !== "")
                root.error = root.flow.supplementaryMessage;
        }
        function onIsCompletedChanged() {
            if (root.flow?.isCompleted)
                root._finish();
        }
    }

    // ---- sudo (askpass) ----------------------------------------------------

    property var _queue: []
    property bool _sudoSubmitted: false

    // Writes one line into the helper's FIFO, one process per answer so two
    // quick answers never share a writer. `[ -p ]` makes sure a request that
    // timed out (FIFO removed) never turns into a regular file holding the
    // password.
    Component {
        id: writerComponent
        Process {
            property string payload: ""
            stdinEnabled: true
            onStarted: {
                write(payload + "\n");
                payload = "";
                stdinEnabled = false;
            }
            onExited: destroy()
        }
    }
    function _answer(fifo, line) {
        const w = writerComponent.createObject(root, {
            payload: line,
            command: ["sh", "-c", "[ -p \"$1\" ] && exec cat > \"$1\"", "rice-askpass", fifo]
        });
        w.running = true;
    }

    // Pending sudo requests survive config reloads (Quickshell reloads on
    // every file save; the helpers would otherwise wait until they time out).
    PersistentProperties {
        id: persist
        reloadableId: "auth"
        property string pending: "[]"
        onReloaded: {
            const list = JSON.parse(pending);
            if (list.length > 0) {
                root._queue = list;
                root._advance();
            }
        }
    }
    function _savePending() {
        persist.pending = JSON.stringify((sudo ? [sudo] : []).concat(_queue));
    }
    onSudoChanged: _savePending()
    on_QueueChanged: _savePending()

    // After a submit the helper exits and sudo checks the password. Keep the
    // prompt open a moment: a retry from the same sudo means it was wrong.
    Timer {
        id: retryWindow
        interval: Config.auth.retryWindowMs
        onTriggered: if (root.kind === "sudo" && root._sudoSubmitted)
            root._finish()
    }

    IpcHandler {
        target: "askpass"

        // Called by scripts/askpass.sh.
        function request(fifo: string, pid: int, command: string, prompt: string): void {
            const req = {
                fifo: fifo,
                pid: pid,
                command: command,
                prompt: prompt
            };
            // sudo asks again (same pid) after a wrong password: the retry
            // replaces the request just answered, with an error.
            if (root.kind === "sudo" && root._sudoSubmitted && pid === root.sudo.pid) {
                retryWindow.stop();
                root.sudo = req;
                root._sudoSubmitted = false;
                root.error = I18n.tr("Wrong password, try again");
                Faillock.refresh();
                root.failSerial++;
                return;
            }
            root._queue = root._queue.concat([req]);
            root._advance();
        }

        // The helper is gone (answered, timed out, Ctrl+C).
        function done(fifo: string): void {
            root._queue = root._queue.filter(r => r.fifo !== fifo);
            if (root.kind === "sudo" && root.sudo?.fifo === fifo) {
                if (root._sudoSubmitted)
                    retryWindow.restart();
                else
                    root._finish();
            }
        }

        function cancel(): void {
            root.cancel();
        }

        // Debug: what is shown and what waits.
        function state(): string {
            return JSON.stringify({
                kind: root.kind,
                busy: root.busy,
                shown: root.sudo?.fifo ?? root.flow?.actionId ?? null,
                queue: root._queue.map(r => r.fifo)
            });
        }
    }

    // ---- Queue -------------------------------------------------------------

    function _finish() {
        retryWindow.stop();
        kind = "";
        flow = null;
        sudo = null;
        error = "";
        _sudoSubmitted = false;
        _advance();
    }

    function _advance() {
        if (kind !== "")
            return;
        if (agent.flow && !agent.flow.isCompleted) {
            flow = agent.flow;
            kind = "polkit";
        } else if (_queue.length > 0) {
            sudo = _queue[0];
            _queue = _queue.slice(1);
            kind = "sudo";
        }
    }
}
