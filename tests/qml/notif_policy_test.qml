import QtQuick
import "../../quickshell/.config/quickshell/services/NotifPolicy.js" as P

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/notif_policy_test.qml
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
        // 2026-12-07 is a Monday (day 1).
        const at = (d, h, m) => new Date(2026, 11, d, h, m);
        const night = { enabled: true, start: "22:00", end: "07:00", days: [1] };
        check("time ok", [P.parseTime("07:05"), P.parseTime("7:05")], [425, 425]);
        check("time bad", ["25:00", "9", "", "12:60"].map(t => P.parseTime(t)), [-1, -1, -1, -1]);
        check("night start", P.inSchedule(night, at(7, 22, 0)), true);
        check("night after midnight", P.inSchedule(night, at(8, 6, 59)), true);
        check("night end", P.inSchedule(night, at(8, 7, 0)), false);
        check("other day", P.inSchedule(night, at(8, 22, 0)), false);
        check("monday morning belongs to sunday", P.inSchedule(night, at(7, 6, 0)), false);
        check("equal times", P.inSchedule({ enabled: true, start: "08:00", end: "08:00", days: [1] }, at(7, 8, 0)), false);
        check("no days", P.inSchedule({ enabled: true, start: "08:00", end: "09:00", days: [] }, at(7, 8, 30)), false);
        check("boundary inside", P.nextBoundary(night, at(7, 23, 0)), at(8, 7, 0).getTime());
        check("boundary outside", P.nextBoundary(night, at(8, 12, 0)), at(14, 22, 0).getTime());
        check("boundary none", P.nextBoundary({ enabled: true, start: "08:00", end: "09:00", days: [] }, at(7, 0, 0)), 0);
        check("override holds", P.effectiveDnd(false, at(8, 7, 0).getTime(), night, at(7, 23, 0)), false);
        check("override expired", P.effectiveDnd(false, at(8, 7, 0).getTime(), night, at(14, 23, 0)), true);
        check("no schedule", P.effectiveDnd(true, 0, { enabled: false }, at(7, 12, 0)), true);
        const empty = { enabled: true, start: "08:00", end: "09:00", days: [] };
        const equal = { enabled: true, start: "08:00", end: "08:00", days: [1] };
        check("override end", P.overrideUntil(night, at(7, 23, 0)), at(8, 7, 0).getTime());
        check("override without schedule", P.overrideUntil({ enabled: false }, at(7, 12, 0)), 0);
        for (const [name, sched] of [["no days", empty], ["equal times", equal]]) {
            const until = P.overrideUntil(sched, at(7, 12, 0));
            check("manual on holds, " + name, P.effectiveDnd(true, until, sched, at(7, 12, 0)), true);
            check("manual off holds, " + name, P.effectiveDnd(false, until, sched, at(7, 12, 0)), false);
        }
        check("windowless override ends with a real schedule", P.effectiveDnd(true, -1, night, at(8, 12, 0)), false);
        check("steam", P.isGame("steam_app_570", []), true);
        check("steam client", P.isGame("steam", []), false);
        check("manual class", P.isGame("Minecraft", [" minecraft "]), true);
        check("no window", P.isGame(undefined, [""]), false);
        check("bad rule", P.appRule({ A: { mode: "x" } }, "A"), { mode: "allow", priority: false });

        const s = { enabled: true, apps: { B: { mode: "block" }, H: { mode: "history", priority: true }, P: { priority: true } }, hideInGames: true, showOverFullscreen: false };
        const quiet = { dnd: false, gaming: false };
        const d = (n, st, o) => P.decide(Object.assign({ app: "A", critical: false, announced: false }, n), Object.assign({}, s, o), st);
        check("plain", d({}, quiet), { action: "popup", overFullscreen: false });
        check("fullscreen on", d({}, quiet, { showOverFullscreen: true }), { action: "popup", overFullscreen: true });
        check("dnd", d({}, { dnd: true, gaming: false }).action, "history");
        check("game", d({}, { dnd: false, gaming: true }).action, "history");
        check("game allowed", d({}, { dnd: false, gaming: true }, { hideInGames: false }).action, "popup");
        check("critical pierces", d({ critical: true }, { dnd: true, gaming: true }), { action: "popup", overFullscreen: true });
        check("priority pierces", d({ app: "P" }, { dnd: true, gaming: true }), { action: "popup", overFullscreen: true });
        check("history beats priority and critical", d({ app: "H", critical: true }, quiet).action, "history");
        check("block beats critical", d({ app: "B", critical: true }, quiet).action, "drop");
        check("off beats critical", d({ critical: true }, quiet, { enabled: false }).action, "history");
        check("announced skips rules", d({ app: "B", announced: true }, quiet).action, "history");
        const media = (on, dnd, gaming, hide) => P.showTrackPopup({ trackPopups: on, hideInGames: hide }, { dnd: dnd, gaming: gaming });
        check("track popup", media(true, false, false, true), true);
        check("track popup off", media(false, false, false, true), false);
        check("track popup dnd", media(true, true, false, true), false);
        check("track popup game", media(true, false, true, true), false);
        check("track popup game allowed", media(true, false, true, false), true);
        Qt.exit(failures ? 1 : 0);
    }
}
