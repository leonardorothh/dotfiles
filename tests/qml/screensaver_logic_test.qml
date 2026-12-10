import QtQuick
import "../../quickshell/.config/quickshell/services/ScreensaverLogic.js" as S

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/screensaver_logic_test.qml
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

    // The colour layers merged into one grid.
    function merged(layers, cols, rows) {
        const out = Array.from({ length: rows }, () => new Array(cols).fill(" "));
        for (const layer of layers)
            layer.split("\n").forEach((line, y) => {
                for (let x = 0; x < line.length; x++)
                    if (line[x] !== " ")
                        out[y][x] = line[x];
            });
        return out.map(r => r.join(""));
    }

    Component.onCompleted: {
        check("clock digits", S.bigText("1:")[0], "  ██      ");
        check("unknown characters are skipped", S.bigText("1 PM"), S.bigText("1"));

        const name = S.wordmark("atol shell");
        check("name: seven rows of one width", [name.length, name.every(l => l.length === name[0].length)], [7, true]);

        const small = S.compose("██\n▀▀\n", "", "07:05 PM", "Tue");
        check("height: art, gap, clock, gap, date", small.height, 2 + 1 + 5 + 1 + 1);
        check("the suffix joins the date", small.cells.filter(c => c.y === small.height - 1).map(c => c.ch).join(""), "PMTue");

        const art = Array(20).fill("█".repeat(40)).join("\n");
        const picture = S.compose(art, "atol shell", "07:05", "quinta-feira");
        check("name beside the mark", picture.cells.some(c => c.y === 10 && c.x > 44), true);

        const cols = 150, rows = 40, left = 8, top = 5;
        check("fits the test grid", picture.width + left <= cols && picture.height + top <= rows, true);
        const done = merged(S.frame(picture, "wipe", 1, 1, cols, rows, left, top), cols, rows);
        check("finished: every cell in place", picture.cells.every(c => done[top + c.y][left + c.x] === c.ch), true);

        check("all the effects", S.effects.length, 37);
        for (const effect of S.effects) {
            let drawn = 0;
            for (const p of [0.15, 0.35, 0.5, 0.7, 0.85]) {
                const layers = S.frame(picture, effect, p, 5, cols, rows, left, top);
                const grid = merged(layers, cols, rows);
                drawn += grid.join("").replace(/ /g, "").length > 0 ? 1 : 0;
                if (layers.length !== S.colorCount || grid.length !== rows)
                    check(effect + " at " + p + ": grid", [layers.length, grid.length], [S.colorCount, rows]);
            }
            // Just before the end it already is the picture: no jump.
            const last = merged(S.frame(picture, effect, 0.999, 5, cols, rows, left, top), cols, rows);
            const placed = picture.cells.filter(c => last[top + c.y][left + c.x] === c.ch).length / picture.cells.length;
            const started = performanceNow();
            for (let i = 0; i < 10; i++)
                S.frame(picture, effect, i / 10, 5, cols, rows, left, top);
            const ms = (performanceNow() - started) / 10;
            check(effect + ": draws, and arrives", [drawn >= 4, placed > 0.97, ms < 25], [true, true, true]);
        }

        const counts = {};
        let previous = "", repeated = false;
        for (let i = 0; i < 400; i++) {
            const next = S.nextEffect(counts, previous, (i * 0.618) % 1);
            repeated = repeated || next === previous || !S.effects.includes(next);
            previous = next;
        }
        check("never the same effect twice in a row", repeated, false);
        check("all of them get their turn", Object.keys(counts).length, S.effects.length);

        console.log(failures ? failures + " FAILED" : "ALL PASS");
        Qt.exit(failures ? 1 : 0);
    }

    function performanceNow() {
        return Date.now();
    }
}
