import QtQuick
import "../../quickshell/.config/quickshell/services/CaptureLogic.js" as C

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 30 qml6 tests/qml/capture_logic_test.qml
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
        check("drag backwards", C.dragRect(100, 80, 20, 10, 1366, 768), {x: 20, y: 10, w: 80, h: 70});
        check("drag clamped", C.dragRect(-5, 700, 50, 900, 1366, 768), {x: 0, y: 700, w: 50, h: 68});
        check("click is nothing", C.dragRect(40, 40, 40, 40, 1366, 768), null);
        check("tiny is nothing", C.dragRect(0, 0, 7, 100, 1366, 768), null);
        check("scale", C.toPixels({x: 3, y: 5, w: 101, h: 51}, 1.25), {x: 4, y: 6, w: 126, h: 64});
        check("fps", [C.fps(60.059, 60), C.fps(143.9, 60), C.fps(48, 60), C.fps(0, 60)], [60, 60, 48, 60]);
        check("screen, both sounds", C.recorderArgs({target: "eDP-1", fps: 60, system: true, mic: true, output: "/o.mp4"}),
            ["-w", "eDP-1", "-f", "60", "-k", "h264", "-fallback-cpu-encoding", "yes", "-cursor", "yes", "-v", "no", "-a", "default_output|default_input", "-o", "/o.mp4"]);
        check("region, mic only", C.recorderArgs({target: "region", region: {x: 1366, y: 0, w: 640, h: 360}, fps: 48, system: false, mic: true, output: "/o.mp4"}),
            ["-w", "region", "-region", "640x360+1366+0", "-f", "48", "-k", "h264", "-fallback-cpu-encoding", "yes", "-cursor", "yes", "-v", "no", "-a", "default_input", "-o", "/o.mp4"]);
        check("silent has no -a", C.recorderArgs({target: "eDP-1", fps: 60, system: false, mic: false, output: "/o.mp4"}).includes("-a"), false);
        check("name", C.fileName(new Date(2026, 11, 5, 9, 3, 7), "png"), "2026-12-05_09-03-07.png");
        check("elapsed running", C.elapsed({started: 100, pausedAt: 0, pausedTotal: 10}, 175), 65);
        check("elapsed paused holds", C.elapsed({started: 100, pausedAt: 150, pausedTotal: 10}, 900), 40);
        check("format", [C.formatElapsed(65), C.formatElapsed(3725), C.formatElapsed(0)], ["1:05", "1:02:05", "0:00"]);
        const mon = {id: 0, x: 1366, y: 0, width: 1920, height: 1080, scale: 1, transform: 0, activeWorkspace: {id: 2}, specialWorkspace: {name: "", address: ""}};
        const win = (at, size, ws, floating, focus, extra) => Object.assign({at, size, workspace: {id: ws}, floating, focusHistoryID: focus, mapped: true, hidden: false, monitor: 0}, extra || {});
        const rects = C.visibleWindows([win([1366, 0], [960, 1080], 2, false, 0), win([1400, 50], [200, 100], 2, true, 3),
            win([1366, 0], [100, 100], 5, false, 1), win([1366, 0], [100, 100], 2, false, 2, {hidden: true})], mon);
        check("visible windows", rects, [{x: 34, y: 50, w: 200, h: 100}, {x: 0, y: 0, w: 960, h: 1080}]);
        check("floating on top", C.windowAt(rects, 40, 60), {x: 34, y: 50, w: 200, h: 100});
        check("nothing there", C.windowAt(rects, 1500, 500), null);
        check("window clipped to scaled monitor", C.visibleWindows([win([-20, 700], [100, 100], 1, false, 0)],
            {id: 0, x: 0, y: 0, width: 1920, height: 1080, scale: 1.5, transform: 0, activeWorkspace: {id: 1}, specialWorkspace: {name: ""}}),
            [{x: 0, y: 700, w: 80, h: 20}]);

        check("hidden behind a fullscreen window", C.visibleWindows([win([1400, 50], [200, 100], 2, true, 1, {visible: false}),
            win([1366, 0], [1920, 1080], 2, false, 0, {visible: true, fullscreen: 2})], mon), [{x: 0, y: 0, w: 1920, h: 1080}]);
        // Hyprland gives special workspaces a name and no id.
        const special = (name, at) => win(at, [100, 100], 0, false, 1, {workspace: {name: name, type: "special"}});
        check("closed special workspace", C.visibleWindows([special("special:a", [1366, 0])], mon), []);
        check("shown special workspace on top", C.visibleWindows([win([1366, 0], [500, 500], 2, true, 0), special("special:a", [1376, 10]), special("special:b", [1386, 20])],
            Object.assign({}, mon, {specialWorkspace: {name: "special:a"}})), [{x: 10, y: 10, w: 100, h: 100}, {x: 0, y: 0, w: 500, h: 500}]);
        const q = (quality, size) => C.recorderArgs({target: "eDP-1", fps: 60, system: false, mic: false, output: "/o.mp4", quality, size}).slice(12, -2);
        check("normal quality", q("normal", {w: 1366, h: 768}), []);
        check("high quality", q("high", {w: 1366, h: 768}), ["-q", "ultra", "-cr", "full"]);
        check("max quality", q("max", {w: 1366, h: 768}), ["-bm", "cbr", "-q", "12000", "-cr", "full"]);
        check("bitrate follows the size", [C.bitrate(1920, 1080, 60), C.bitrate(400, 300, 30), C.bitrate(3840, 2160, 60)], [24000, 8000, 80000]);
        check("unknown quality", [C.quality("bogus"), C.quality("max"), C.quality(undefined)], ["high", "max", "high"]);

        console.log(failures === 0 ? "ALL PASS" : failures + " FAILURES");
        Qt.exit(failures === 0 ? 0 : 1);
    }
}
