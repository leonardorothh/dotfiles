import QtQuick
import "../../quickshell/.config/quickshell/services/TrayLogic.js" as T

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/tray_logic_test.qml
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
        check("themed name", [T.iconName("image://icon/spotify-linux-32?path=/opt/spotify/icons"), T.iconName("image://icon/nm-device-wired")], ["spotify-linux-32", "nm-device-wired"]);
        check("own pictures and odd names stay", [T.iconName("image://qsimage/3/1"), T.iconName("image://icon//usr/share/x.png"), T.iconName("image://icon/a*b"), T.iconName("")], ["", "", "", ""]);
        check("dark variant first", T.themeNames("Papirus"), ["Papirus-Dark", "Papirus"]);
        check("suffix ignored", [T.themeNames("Papirus-Light"), T.themeNames("breeze-dark")], [["Papirus-Dark", "Papirus"], ["breeze-dark", "breeze"]]);
        Qt.exit(failures ? 1 : 0);
    }
}
