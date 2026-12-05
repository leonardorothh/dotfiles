import QtQuick
import "../../quickshell/.config/quickshell/services/UpdatesLogic.js" as U

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/updates_logic_test.qml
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
        check("system pending", U.result("system", 0, "a 1 -> 2\n", ""), "pending");
        check("system none", U.result("system", 2, "", ""), "none");
        check("system failed", U.result("system", 1, "", "==> ERROR: Cannot fetch updates"), "failed");
        check("aur pending", U.result("aur", 0, "b 1 -> 2\n", ""), "pending");
        check("aur none", U.result("aur", 1, "", ""), "none");
        check("aur offline", U.result("aur", 1, "", " -> request failed: Get \"https://aur.archlinux.org\""), "failed");
        check("aur warning naming a package with error", U.result("aur", 1, "", " -> Orphan (unmaintained) AUR Packages:  libgpg-error-git  error-prone"), "none");
        check("aur error line", U.result("aur", 1, "", " -> error: could not parse response"), "failed");
        check("aur pacman error", U.result("aur", 1, "", "error: failed to initialize alpm library"), "failed");
        check("flatpak pending", U.result("flatpak", 0, "org.x.App\n", ""), "pending");
        check("flatpak none", U.result("flatpak", 0, "\n", ""), "none");
        check("flatpak offline", U.result("flatpak", 1, "", "error: Unable to load summary"), "failed");
        check("missing tool", U.result("aur", 127, "", ""), "skipped");
        check("timeout", U.result("system", 124, "", ""), "failed");
        check("two pending", U.summary({ system: "pending", aur: "pending", flatpak: "none" }), { state: "pending", detail: "System · AUR" });
        check("pending beats failure", U.summary({ system: "failed", aur: "none", flatpak: "pending" }), { state: "pending", detail: "Flatpak" });
        check("failure beats none", U.summary({ system: "none", aur: "failed", flatpak: "none" }), { state: "failed", detail: "AUR" });
        check("all none", U.summary({ system: "none", aur: "none", flatpak: "skipped" }), { state: "none", detail: "" });
        check("all skipped", U.summary({ system: "skipped", aur: "skipped", flatpak: "skipped" }), { state: "failed", detail: "" });

        console.log(failures === 0 ? "ALL PASS" : failures + " FAILED");
        Qt.exit(failures === 0 ? 0 : 1);
    }
}
