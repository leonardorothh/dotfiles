import QtQuick
import "../../quickshell/.config/quickshell/services/UserLogic.js" as U

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 20 qml6 tests/qml/user_logic_test.qml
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
        const passwd = "root:x:0:0::/root:/bin/sh\nana:x:1000:1000:Ana Souza,,,:/home/ana:/bin/fish\nbob:x:1001:1001::/home/bob:/bin/sh\n";
        check("real name is the first gecos field", U.realName(passwd, "ana"), "Ana Souza");
        check("empty gecos", U.realName(passwd, "bob"), "");
        check("unknown user", U.realName(passwd, "eve"), "");
        check("good names", ["Ana Souza", "João D'Ávila", ""].map(U.validName), [true, true, true]);
        check("bad names", ["a:b", "a,b", "a=b", "a\nb"].map(U.validName), [false, false, false, false]);
        check("good hosts", ["archlinux", "My-PC2", "a"].map(U.validHost), [true, true, true]);
        check("bad hosts", ["", "-a", "a-", "a b", "a_b", "a.b", "x".repeat(64)].map(U.validHost), [false, false, false, false, false, false, false]);
        Qt.exit(failures === 0 ? 0 : 1);
    }
}
