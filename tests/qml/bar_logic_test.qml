import QtQuick
import "../../quickshell/.config/quickshell/services/BarLogic.js" as B

// Run: QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/bar_logic_test.qml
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

    // The real defaults file, so the checks follow it.
    function readJson(rel) {
        const x = new XMLHttpRequest();
        x.open("GET", Qt.resolvedUrl(rel), false);
        x.send();
        return JSON.parse(x.responseText);
    }
    readonly property var defs: readJson("../../rice/.config/rice/defaults/bar.json")

    Component.onCompleted: {
        const d = defs;
        const with_ = o => Object.assign({}, d, o);
        const none = { focus: false, playing: false, hasBattery: false };
        const on = (o, bat) => B.enabledContent(with_(o), bat);
        const allOff = { showTime: false, showWeather: false, showDate: false, showBattery: false, pillWorkspaces: false };
        const only = o => Object.assign({}, allOff, o);
        check("default pill", B.segments(d, none), ["clock"]);
        check("default content", on({}, false), ["showTime"]);
        check("playing and focus stay leftmost", B.segments(with_({ pillWorkspaces: true, showWeather: true, showDate: true, showBattery: true }),
            { focus: true, playing: true, hasBattery: true }), ["equalizer", "focus", "workspaces", "weather", "date", "clock", "battery"]);
        check("equalizer left of the dots without time", B.segments(with_(only({ pillWorkspaces: true })),
            { focus: false, playing: true, hasBattery: false }), ["equalizer", "workspaces"]);
        check("no battery machine", B.segments(with_({ showBattery: true }), none), ["clock"]);
        check("time off with date", B.segments(with_(only({ showDate: true })), none), ["date"]);
        check("cannot turn off the last item", [B.canSet(d, "showTime", false, false), B.canSet(with_(only({ showDate: true })), "showDate", false, true)], [false, false]);
        check("can turn off one of two", [B.canSet(with_({ showDate: true }), "showTime", false, false), B.canSet(with_({ showDate: true }), "showDate", false, false)], [true, true]);
        check("turning on and other keys are free", [B.canSet(d, "showDate", true, false), B.canSet(d, "notch", false, false)], [true, true]);
        check("battery does not count without one", B.canSet(with_({ showBattery: true }), "showTime", false, false), false);
        check("battery counts on a laptop", B.canSet(with_({ showBattery: true }), "showTime", false, true), true);
        check("hand edited all off keeps the time", [on(allOff, false), B.segments(with_(allOff), none)], [["showTime"], ["clock"]]);
        check("battery only on a desktop keeps the time", on(only({ showBattery: true }), false), ["showTime"]);
        check("focus is not an item", B.segments(with_(allOff), { focus: true, playing: false, hasBattery: false }), ["focus", "clock"]);
        check("recording leftmost", B.segments(d, { focus: false, playing: true, hasBattery: false, recording: true }), ["recording", "equalizer", "clock"]);
        check("recording with all off", B.segments(with_(allOff), { focus: false, playing: false, hasBattery: false, recording: true }), ["recording", "clock"]);
        check("separators", [B.separated(["equalizer", "clock"], "clock"), B.separated(["equalizer", "clock"], "equalizer"),
            B.separated(["equalizer", "focus", "clock"], "focus"), B.separated(["focus", "clock"], "clock"), B.separated(["equalizer", "workspaces"], "workspaces")],
            [false, false, true, true, true]);
        check("clamp", [B.sanitize("topGap", 99, defs), B.sanitize("height", 2, defs), B.sanitize("padding", 12.6, defs), B.sanitize("opacity", 0, defs), B.sanitize("workspaceMin", 50, defs)], [16, 24, 13, 0.3, 10]);
        check("wrong type", [B.sanitize("height", "tall", defs), B.sanitize("notch", "yes", defs), B.sanitize("opacity", null, defs), B.sanitize("topGap", NaN, defs)], [30, defs.notch, defs.opacity, 6]);
        check("parse ipc", [B.parse("notch", "true", defs), B.parse("notch", "false", defs), B.parse("height", "36", defs), B.parse("height", "abc", defs), B.parse("height", "", defs)], [true, false, 36, 30, 30]);
        check("default order", B.cleanOrder(d.order), ["workspaces", "weather", "date", "clock", "battery", "tailscale"]);
        check("tailscale only while connected", [B.segments(with_({ showTailscale: true }), none), B.segments(with_({ showTailscale: true }), Object.assign({}, none, { tailscale: true }))], [["clock"], ["clock", "tailscale"]]);
        check("order cleaned", [B.cleanOrder(["clock", "bogus", "clock", "date"]), B.cleanOrder("x"), B.cleanOrder(undefined)],
            [["clock", "date", "workspaces", "weather", "battery", "tailscale"], B.orderItems, B.orderItems]);
        check("order moves", [B.moveItem(["a", "b", "c"], 0, 1), B.moveItem(["a", "b", "c"], 0, -1), B.moveItem(["a", "b", "c"], 2, -1)],
            [["b", "a", "c"], ["a", "b", "c"], ["a", "c", "b"]]);
        check("pill follows order", B.segments(with_({ showDate: true, showBattery: true, order: ["battery", "clock", "date", "weather", "workspaces"] }),
            { focus: true, playing: true, hasBattery: true }), ["equalizer", "focus", "battery", "clock", "date"]);
        check("order sanitize and parse", [B.sanitize("order", ["date"], d), B.parse("order", "clock, date", d)],
            [["date", "workspaces", "weather", "clock", "battery", "tailscale"], ["clock", "date", "workspaces", "weather", "battery", "tailscale"]]);
        check("12h", B.timeFormats(false), { time: "hh:mm AP", ampm: "AP" });
        check("24h", B.timeFormats(true), { time: "HH:mm", ampm: "" });
        const at = (h, m) => new Date(2026, 11, 5, h, m);
        check("short 12h", [B.shortTime(at(17, 7), false), B.shortTime(at(0, 5), false), B.shortTime(at(12, 0), false)], ["5:07", "12:05", "12:00"]);
        check("short 24h", [B.shortTime(at(17, 7), true), B.shortTime(at(0, 5), true)], ["17:07", "00:05"]);
        check("seconds", [B.seconds(new Date(2026, 11, 5, 1, 2, 7)), B.seconds(new Date(2026, 11, 5, 1, 2, 45))], ["07", "45"]);
        const noCity = { focus: false, playing: false, hasBattery: false, hasWeather: false };
        check("weather without a city is hidden", B.segments(with_({ showWeather: true, showDate: true }), noCity), ["date", "clock"]);
        check("only weather without a city keeps the time", B.segments(with_(only({ showWeather: true })), noCity), ["clock"]);
        check("weather with a city shows", B.segments(with_({ showWeather: true }), Object.assign({}, noCity, { hasWeather: true })), ["weather", "clock"]);
        check("visualizer on by default", defs.visualizer, true);
        check("visualizer off hides the equalizer", B.segments(with_({ visualizer: false }), { focus: false, playing: true, hasBattery: false }), ["clock"]);
        check("visualizer is not content", B.canSet(with_(allOff), "visualizer", false, false), true);
        check("digit changes", [B.digitChanged("1", "2"), B.digitChanged("5", "5"), B.digitChanged("A", "P"), B.digitChanged("", "3"), B.digitChanged(" ", "1")], [true, false, false, false, false]);
        const covers = (kind, critical, pointer) => B.coversDashboard(kind, critical, pointer);
        check("volume and critical notifications cover the dashboard", [covers("osd", false, false), covers("notification", true, false)], [true, true]);
        check("other popups do not", [covers("notification", false, false), covers("media", false, false)], [false, false]);
        check("nothing covers it under the pointer", [covers("osd", false, true), covers("notification", true, true)], [false, false]);
        Qt.exit(failures ? 1 : 0);
    }
}
