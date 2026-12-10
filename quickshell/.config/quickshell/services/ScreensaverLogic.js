.pragma library
.import "ScreensaverEffects.js" as Effects

// The ASCII screensaver: the Atol mark with its name beside it, the time and
// the date on a character grid, and the frames of the effects that assemble
// them (ScreensaverEffects.js). Everything is a pure function of its
// arguments; the "random" part comes from a seed.

const effects = Object.keys(Effects.effects);
const colorCount = Effects.colorCount;

const digits = {
    "0": ["###", "#.#", "#.#", "#.#", "###"],
    "1": [".#.", "##.", ".#.", ".#.", "###"],
    "2": ["###", "..#", "###", "#..", "###"],
    "3": ["###", "..#", "###", "..#", "###"],
    "4": ["#.#", "#.#", "###", "..#", "..#"],
    "5": ["###", "#..", "###", "..#", "###"],
    "6": ["###", "#..", "###", "#.#", "###"],
    "7": ["###", "..#", "..#", "..#", "..#"],
    "8": ["###", "#.#", "###", "#.#", "###"],
    "9": ["###", "#.#", "###", "..#", "###"],
    ":": [".", "#", ".", "#", "."]
};

// A pixel font for the name: 4 rows of ascender over 10 of x-height, two
// pixel rows to a character row.
function _letter(ascender, body) {
    const blank = ".".repeat(body[0].length);
    return (ascender.length ? ascender : [blank, blank, blank, blank]).concat(body);
}
function _repeat(line, n) {
    return Array(n).fill(line);
}
const letters = {
    a: _letter([], [".#######.", "#########", "......###", "......###", ".########", "#########", "###...###", "###...###", "#########", ".########"]),
    t: _letter(_repeat(".###....", 4), ["########", "########"].concat(_repeat(".###....", 6), [".#######", "..######"])),
    o: _letter([], [".#######.", "#########"].concat(_repeat("###...###", 6), ["#########", ".#######."])),
    l: _letter(_repeat("###.", 4), _repeat("###.", 8).concat(["####", ".###"])),
    s: _letter([], [".########", "#########", "###......", "###......", "########.", ".########", "......###", "......###", "#########", "########."]),
    h: _letter(_repeat("###......", 4), ["########.", "#########"].concat(_repeat("###...###", 8))),
    e: _letter([], [".#######.", "#########", "###...###", "###...###", "#########", "#########", "###......", "###......", "#########", ".########"]),
    " ": _repeat("..", 14)
};

function wordmark(text) {
    const glyphs = [...text].map(c => letters[c]).filter(g => g);
    const lines = [];
    for (let y = 0; y < 14; y += 2) {
        let line = "";
        for (const glyph of glyphs) {
            line += line ? "  " : "";
            for (let x = 0; x < glyph[y].length; x++) {
                const top = glyph[y][x] === "#", bottom = glyph[y + 1][x] === "#";
                line += top ? (bottom ? "█" : "▀") : (bottom ? "▄" : " ");
            }
        }
        lines.push(line);
    }
    return lines;
}

// A clock in block digits; each font pixel is two cells wide, which is about
// square. Characters without a glyph are skipped.
function bigText(text) {
    const lines = ["", "", "", "", ""];
    for (const c of text) {
        const glyph = digits[c];
        if (!glyph)
            continue;
        for (let i = 0; i < 5; i++)
            lines[i] += (lines[i] ? "  " : "") + glyph[i].replace(/#/g, "██").replace(/\./g, "  ");
    }
    return lines;
}

function _width(lines) {
    return Math.max(0, ...lines.map(l => l.length));
}

// The mark with the name to its right, both centred on the same line.
function _beside(art, name, gap) {
    const height = Math.max(art.length, name.length);
    const artWidth = _width(art);
    const lines = [];
    for (let y = 0; y < height; y++) {
        const a = art[y - Math.floor((height - art.length) / 2)] || "";
        const n = name[y - Math.floor((height - name.length) / 2)] || "";
        lines.push(n ? a.padEnd(artWidth + gap) + n : a);
    }
    return lines;
}

// The cells of the whole picture. "17:45" or "05:45 PM": the suffix joins the
// date line.
function compose(art, name, time, date) {
    const mark = art.replace(/\s+$/, "").split("\n");
    const match = /^([\d:]+)\s*(.*)$/.exec(time) || [time, time, ""];
    const parts = [name ? _beside(mark, wordmark(name), 5) : mark, bigText(match[1]), [match[2] ? match[2] + "  " + date : date]];
    const width = Math.max(...parts.map(_width));
    const cells = [];
    let y = 0;
    for (const lines of parts) {
        const left = Math.floor((width - _width(lines)) / 2);
        for (const line of lines) {
            for (let x = 0; x < line.length; x++) {
                if (line[x] !== " ")
                    cells.push({ x: left + x, y: y, ch: line[x] });
            }
            y++;
        }
        y++;
    }
    return { cells: cells, width: width, height: y - 1 };
}

// 0..1, stable for the same index, seed and salt.
function hash(i, seed, salt) {
    let h = Math.imul(i + 1, 374761393) ^ Math.imul(seed + 1, 668265263) ^ Math.imul(salt + 1, 1274126177);
    h = Math.imul(h ^ (h >>> 13), 1103515245);
    return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
}

// As on omarchy.org: never the one just played, and the more an effect has
// run the less likely it is. `counts` is updated.
function nextEffect(counts, previous, random) {
    const choices = effects.filter(e => e !== previous);
    const weights = choices.map(e => 1 / ((counts[e] || 0) + 1));
    let ticket = random * weights.reduce((a, b) => a + b, 0);
    let chosen = choices[choices.length - 1];
    for (let i = 0; i < choices.length; i++) {
        ticket -= weights[i];
        if (ticket <= 0) {
            chosen = choices[i];
            break;
        }
    }
    counts[chosen] = (counts[chosen] || 0) + 1;
    return chosen;
}

function seconds(effect) {
    return Effects.effects[effect].seconds;
}

// One frame: for each colour, a string of cols x rows to be stacked with the
// others. (left, top) is the picture's corner on the grid.
function frame(picture, effect, p, seed, cols, rows, left, top) {
    const chars = Array.from({ length: rows }, () => null);
    const colors = Array.from({ length: rows }, () => null);
    function put(px, py, ch, color) {
        const x = Math.round(px), y = Math.round(py);
        if (!(x >= 0 && y >= 0 && x < cols && y < rows))
            return;
        if (!chars[y]) {
            chars[y] = new Array(cols);
            colors[y] = new Array(cols);
        }
        chars[y][x] = ch;
        colors[y][x] = color;
    }

    const cells = picture.cells.map((c, i) => {
        const nx = c.x / Math.max(1, picture.width - 1), ny = c.y / Math.max(1, picture.height - 1);
        return { i: i, ch: c.ch, x: left + c.x, y: top + c.y, nx: nx, ny: ny, g: Math.min(5, Math.floor((nx + ny) * 3)) };
    });
    if (p >= 1) {
        for (const c of cells)
            put(c.x, c.y, c.ch, c.g);
    } else {
        Effects.effects[effect].draw({
            p: Math.max(0, p),
            cells: cells,
            cols: cols,
            rows: rows,
            box: { left: left, top: top, width: picture.width, height: picture.height },
            rnd: (i, salt) => hash(i, seed, salt),
            put: put
        });
    }

    const layers = Array.from({ length: colorCount }, () => new Array(rows).fill(""));
    for (let y = 0; y < rows; y++) {
        if (!chars[y])
            continue;
        const line = [];
        for (let x = 0; x < cols; x++) {
            const color = colors[y][x];
            if (color === undefined)
                continue;
            const row = line[color] || (line[color] = []);
            while (row.length < x)
                row.push(" ");
            row.push(chars[y][x]);
        }
        line.forEach((row, color) => layers[color][y] = row.join(""));
    }
    return layers.map(l => l.join("\n"));
}
