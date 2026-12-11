import QtQuick
import "../../quickshell/.config/quickshell/modules/greeter/GreeterLogic.js" as G

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/greeter_logic_test.qml
Item {
    property int failures: 0

    function check(name, got, want) {
        const g = JSON.stringify(got), w = JSON.stringify(want);
        if (g === w) {
            console.log("PASS " + name);
        } else {
            failures++;
            console.log("FAIL " + name + ": got " + g + " want " + w);
        }
    }

    Component.onCompleted: {
        const users = G.parseUsers([
            "root:x:0:0::/root:/usr/bin/bash",
            "greeter:x:960:960::/var/lib/greetd:/bin/bash",
            "ana:x:1000:1000:Ana Souza,,,:/home/ana:/usr/bin/fish",
            "svc:x:1001:1001::/srv:/usr/bin/nologin",
            "bob:x:1002:1002::/home/bob:",
            "nobody:x:65534:65534::/:/usr/bin/nologin",
            ""
        ].join("\n"));
        check("people only", users, [
            { name: "ana", fullName: "Ana Souza", shell: "/usr/bin/fish" },
            { name: "bob", fullName: "", shell: "/bin/sh" }
        ]);

        const sessions = G.parseSessions("hyprland\tHyprland\t/usr/bin/start-hyprland\tHyprland;\nx\t\trun\nbroken\tNo exec\t\n");
        check("sessions", sessions, [
            { id: "hyprland", name: "Hyprland", exec: "/usr/bin/start-hyprland", desktop: "Hyprland" },
            { id: "x", name: "x", exec: "run", desktop: "" }
        ]);

        check("remembered", G.pick(users, "name", "bob", "").name, "bob");
        check("gone falls back to preferred", G.pick(sessions, "id", "sway", "x").id, "x");
        check("else first", G.pick(users, "name", "zed", "").name, "ana");
        check("empty list", G.pick([], "name", "a", "b"), null);
        check("wraps", [G.next(users, users[1], 1).name, G.next(users, users[0], -1).name], ["ana", "bob"]);
        check("through the login shell", G.launchCommand(users[0], sessions[0]), ["/usr/bin/fish", "-l", "-c", "'exec /usr/bin/start-hyprland'", ">\"${XDG_RUNTIME_DIR:-/tmp}/atol-session.log\"", "2>&1"]);
        check("quotes inside the command", G.launchCommand(users[0], { exec: "run 'a b'" })[3], "'exec run '\\''a b'\\'''");
        check("environment", G.launchEnvironment(sessions[0]), ["XDG_SESSION_TYPE=wayland", "XDG_SESSION_DESKTOP=hyprland", "XDG_CURRENT_DESKTOP=Hyprland"]);
        check("no desktop names", G.launchEnvironment(sessions[1]).length, 2);
        check("state", G.parseState('{"user":"ana","session":"x"}'), { user: "ana", session: "x" });
        check("broken state", [G.parseState("{"), G.parseState("null")], [{ user: "", session: "" }, { user: "", session: "" }]);
        Qt.exit(failures ? 1 : 0);
    }
}
