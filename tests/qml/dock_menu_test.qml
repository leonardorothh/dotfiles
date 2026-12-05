import QtQuick
import qs.services
import "../../quickshell/.config/quickshell/modules/dock"

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 -I tests/qml/stubs tests/qml/dock_menu_test.qml
Item {
    id: test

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

    function areas(node, out) {
        for (const child of node.children) {
            if (child instanceof MouseArea)
                out.push(child);
            areas(child, out);
        }
        return out;
    }

    // As in DockPanel: choosing an entry closes the menu, which drops its item.
    DockMenu {
        id: menu
        onChosen: item = null
    }

    // Opens the menu on `item` and clicks entry `index`.
    function click(item, index) {
        DockApps.calls = [];
        menu.item = item;
        try {
            areas(menu, [])[index].clicked(null);
        } catch (e) {
            return String(e);
        }
        return DockApps.calls;
    }

    Component.onCompleted: {
        const running = { key: "kitty", id: "kitty", pinned: false, windows: ["w"] };
        const pinned = { key: "kitty", id: "kitty", pinned: true, windows: ["w"] };
        check("pin", click(running, 0), ["pin kitty"]);
        check("unpin", click(pinned, 0), ["unpin kitty"]);
        check("new window", click(running, 1), ["new kitty"]);
        check("close", click(running, 2), ["close kitty"]);
        check("close without a desktop entry", click({ key: "class:odd", id: "", pinned: false, windows: ["w"] }, 0), ["close class:odd"]);

        console.log(failures === 0 ? "ALL PASS" : failures + " FAILED");
        Qt.exit(failures === 0 ? 0 : 1);
    }
}
