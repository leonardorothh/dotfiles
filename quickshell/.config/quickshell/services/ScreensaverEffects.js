.pragma library

// The effects of the screensaver, after the ones of TerminalTextEffects
// (github.com/ChrisBuilds/terminaltexteffects, MIT), which Omarchy's
// screensaver plays. Redrawn here from their descriptions: each one is a pure
// function of its progress that puts characters on a grid.
//
// A drawing context `s` has:
//   p            progress, 0..1; the picture is complete at 1
//   cells        {i, ch, x, y, nx, ny, g}: place on the grid, place inside
//                the picture (0..1) and final colour
//   cols, rows   the grid
//   box          {left, top, width, height} of the picture
//   rnd(i, salt) 0..1, stable for one run
//   put(x, y, ch, colour)

// Colours: 0..5 are the final gradient.
const WHITE = 6, DIM = 7, YELLOW = 8, ORANGE = 9, RED = 10, CYAN = 11, GREEN = 12, DEEP = 13;
const colorCount = 14;

const noise = "░▒▓█▀▄▌▐#*+=<>/\\|";
const symbols = "!\"#$%&'()*+,-./:;<=>?@[\\]^_{|}~0123456789";
const bars = "▁▂▃▄▅▆▇█";
const heat = [WHITE, YELLOW, ORANGE, RED];

function clamp(v) {
    return v < 0 ? 0 : v > 1 ? 1 : v;
}
// Progress of a window starting at `start` and `span` long.
function ramp(p, start, span) {
    return clamp((p - start) / span);
}
function out(t) {
    return 1 - Math.pow(1 - t, 3);
}
function inOut(t) {
    return t < 0.5 ? 4 * t * t * t : 1 - Math.pow(2 - 2 * t, 3) / 2;
}
function bounce(t) {
    const n = 7.5625, d = 2.75;
    if (t < 1 / d)
        return n * t * t;
    if (t < 2 / d)
        return n * (t -= 1.5 / d) * t + 0.75;
    if (t < 2.5 / d)
        return n * (t -= 2.25 / d) * t + 0.9375;
    return n * (t -= 2.625 / d) * t + 0.984375;
}
function pick(pool, r) {
    return pool[Math.min(pool.length - 1, Math.floor(r * pool.length))];
}
function mix(a, b, k) {
    return a + (b - a) * k;
}
// A character that changes a few times a second.
function flicker(s, pool, i, rate) {
    return pick(pool, s.rnd(i, 50 + Math.floor(s.p * (rate || 40))));
}
function rest(s, c, color) {
    s.put(c.x, c.y, c.ch, color === undefined ? c.g : color);
}
// A cell on its way from (fx, fy), k of the way there.
function fly(s, c, fx, fy, k, ch, color) {
    s.put(mix(fx, c.x, k), mix(fy, c.y, k), ch || c.ch, color === undefined ? c.g : color);
}
// Just arrived: bright for a moment.
function land(s, c, since) {
    rest(s, c, since < 0.04 ? WHITE : c.g);
}
function cx(s) {
    return s.box.left + s.box.width / 2;
}
function cy(s) {
    return s.box.top + s.box.height / 2;
}

// Cells leave a place and settle: `from(s, c)` gives where from.
function travel(s, spread, span, from, easing, glyph, color) {
    for (const c of s.cells) {
        const start = s.rnd(c.i, 1) * spread;
        const t = ramp(s.p, start, span);
        if (s.p < start)
            continue;
        if (t >= 1) {
            land(s, c, s.p - start - span);
            continue;
        }
        const f = from(s, c);
        fly(s, c, f[0], f[1], (easing || out)(t), glyph ? glyph(s, c) : null, color === undefined ? c.g : color);
    }
}

const effects = {
    beams: {
        seconds: 6,
        draw: s => {
            const lit = new Map();
            const beam = (id, start, length, at) => {
                const head = Math.floor(ramp(s.p, start, 0.2) * (length + 4)) - 1;
                if (s.p < start)
                    return -1;
                if (head < length + 3) {
                    "█▓▒░".split("").forEach((ch, k) => {
                        if (head - k >= 0 && head - k < length)
                            at(head - k, ch, k ? CYAN : WHITE);
                    });
                }
                return head - 3;
            };
            const wipe = ramp(s.p, 0.65, 0.3) * 1.1;
            const rowHead = [], colHead = [];
            for (let r = 0; r < s.box.height; r++) {
                const back = r % 2;
                rowHead[r] = beam(r, s.rnd(r, 2) * 0.4, s.box.width, (k, ch, color) => lit.set((s.box.top + r) * s.cols + s.box.left + (back ? s.box.width - 1 - k : k), [ch, color]));
            }
            for (let q = 0; q < s.box.width; q += 3) {
                colHead[q] = beam(q, s.rnd(q, 3) * 0.4, s.box.height, (k, ch, color) => lit.set((s.box.top + k) * s.cols + s.box.left + q, [ch, color]));
            }
            for (const c of s.cells) {
                const dx = c.x - s.box.left, dy = c.y - s.box.top;
                const d = (c.nx + c.ny) / 2;
                const rowPassed = rowHead[dy] >= (dy % 2 ? s.box.width - 1 - dx : dx);
                const colPassed = dx % 3 === 0 && colHead[dx] >= dy;
                if (d < wipe)
                    rest(s, c, wipe - d < 0.06 ? WHITE : c.g);
                else if (rowPassed || colPassed)
                    rest(s, c, DIM);
            }
            lit.forEach((v, key) => s.put(key % s.cols, Math.floor(key / s.cols), v[0], v[1]));
        }
    },

    binarypath: {
        seconds: 7,
        draw: s => {
            for (const c of s.cells) {
                const start = s.rnd(c.i, 1) * 0.55;
                const t = (s.p - start) / 0.3;
                if (t < 0)
                    continue;
                if (t >= 1) {
                    rest(s, c, s.p > 0.88 + c.nx * 0.08 ? c.g : DEEP);
                    continue;
                }
                // In from a side, then up or down to its place.
                const fx = s.rnd(c.i, 2) < 0.5 ? 0 : s.cols - 1;
                const fy = Math.floor(s.rnd(c.i, 3) * s.rows);
                for (let bit = 0; bit < 2; bit++) {
                    const u = clamp(t * 1.1 - bit * 0.08);
                    const x = u < 0.5 ? mix(fx, c.x, u * 2) : c.x;
                    const y = u < 0.5 ? fy : mix(fy, c.y, u * 2 - 1);
                    s.put(x, y, (c.i + bit) % 2 ? "1" : "0", bit ? DEEP : GREEN);
                }
            }
        }
    },

    blackhole: {
        seconds: 8,
        draw: s => {
            const mx = s.cols / 2, my = s.rows / 2, radius = s.rows * 0.28;
            const ring = (r, spin) => {
                for (let k = 0; k < 40; k++) {
                    const a = k / 40 * 2 * Math.PI + spin;
                    s.put(mx + Math.cos(a) * r * 2, my + Math.sin(a) * r, "*", WHITE);
                }
            };
            for (const c of s.cells) {
                const sx = s.rnd(c.i, 1) * s.cols, sy = s.rnd(c.i, 2) * s.rows;
                if (s.p < 0.55) {
                    // Stars, pulled in one after another along a spiral.
                    const t = ramp(s.p, 0.18 + s.rnd(c.i, 3) * 0.2, 0.17);
                    if (t >= 1 || (s.p < s.rnd(c.i, 4) * 0.12))
                        continue;
                    const dx = (sx - mx) / 2, dy = sy - my;
                    const a = Math.atan2(dy, dx) + t * 3;
                    const r = Math.hypot(dx, dy) * (1 - t * t);
                    s.put(mx + Math.cos(a) * r * 2, my + Math.sin(a) * r, pick("*.·+", s.rnd(c.i, 5)), t > 0.5 ? ORANGE : DIM);
                } else if (s.p >= 0.66) {
                    const t = ramp(s.p, 0.66 + s.rnd(c.i, 6) * 0.08, 0.24);
                    if (t >= 1) {
                        rest(s, c);
                        continue;
                    }
                    const a = s.rnd(c.i, 7) * 2 * Math.PI, far = 4 + s.rnd(c.i, 8) * s.rows * 0.5;
                    const bx = mx + Math.cos(a) * far * 2, by = my + Math.sin(a) * far;
                    if (t < 0.4)
                        s.put(mix(mx, bx, out(t / 0.4)), mix(my, by, out(t / 0.4)), flicker(s, "*+·", c.i), heat[1 + c.i % 3]);
                    else
                        fly(s, c, bx, by, inOut((t - 0.4) / 0.6), null, t < 0.75 ? ORANGE : c.g);
                }
            }
            if (s.p < 0.55)
                ring(radius * ramp(s.p, 0.05, 0.15), s.p * 12);
            else if (s.p < 0.66)
                ring(radius * (1 - ramp(s.p, 0.55, 0.11)), s.p * 25);
        }
    },

    bouncyballs: {
        seconds: 6,
        draw: s => {
            for (const c of s.cells) {
                const start = (1 - c.ny) * 0.35 + s.rnd(c.i, 1) * 0.3;
                const t = ramp(s.p, start, 0.35);
                if (s.p < start)
                    continue;
                if (t >= 1)
                    land(s, c, s.p - start - 0.35);
                else
                    fly(s, c, c.x, 0, bounce(t), t < 0.85 ? pick("●o*O0", s.rnd(c.i, 2)) : null, t < 0.85 ? [YELLOW, ORANGE, CYAN, GREEN][c.i % 4] : c.g);
            }
        }
    },

    bubbles: {
        seconds: 7,
        draw: s => {
            const size = 36;
            for (const c of s.cells) {
                const group = Math.floor(c.i / size);
                const born = s.rnd(group, 11) * 0.45;
                const pop = born + 0.32;
                if (s.p < born)
                    continue;
                const bx = 8 + s.rnd(group, 12) * (s.cols - 16);
                const by = u => mix(-6, 5 + s.rnd(group, 13) * (s.rows - 10), u);
                const a = (c.i % size) / size * 2 * Math.PI;
                const at = u => [bx + Math.sin(u * 7 + group) * 3 + Math.cos(a) * 9, by(u) + Math.sin(a) * 4.5];
                const color = [CYAN, YELLOW, GREEN, ORANGE][group % 4];
                if (s.p < pop) {
                    const w = at(ramp(s.p, born, 0.32));
                    s.put(w[0], w[1], c.ch, color);
                } else {
                    const w = at(1), t = ramp(s.p, pop, 0.2);
                    if (t >= 1)
                        land(s, c, s.p - pop - 0.2);
                    else
                        fly(s, c, w[0], w[1], out(t), t < 0.3 ? "*" : null, t < 0.5 ? color : c.g);
                }
            }
        }
    },

    burn: {
        seconds: 6,
        draw: s => {
            for (const c of s.cells) {
                const lit = 0.06 + (1 - c.ny) * 0.5 + s.rnd(c.i, 1) * 0.18;
                const t = (s.p - lit) / 0.18;
                if (t < 0) {
                    rest(s, c, DIM);
                    continue;
                }
                if (t >= 1) {
                    rest(s, c);
                    continue;
                }
                const flame = t < 0.7 ? bars[Math.floor((1 - Math.abs(t / 0.35 - 1)) * 7)] : c.ch;
                rest(s, c, heat[Math.min(3, Math.floor(t * 4))]);
                s.put(c.x, c.y, flame, heat[Math.min(3, Math.floor(t * 4))]);
                if (c.i % 9 === 0)
                    s.put(c.x + Math.sin(t * 6 + c.i), c.y - 1 - t * 7, pick(".·'", s.rnd(c.i, 2)), DIM);
            }
        }
    },

    colorshift: {
        seconds: 5,
        draw: s => {
            const band = [0, 1, 2, 3, 4, 5, 4, 3, 2, 1];
            for (const c of s.cells) {
                if (s.p < s.rnd(c.i, 1) * 0.1)
                    continue;
                const shifting = band[Math.floor((c.nx * 1.5 + c.ny * 0.5 + 8 - s.p * 5) * band.length) % band.length];
                rest(s, c, s.p > 0.75 + c.nx * 0.2 ? c.g : shifting);
            }
        }
    },

    crumble: {
        seconds: 8,
        draw: s => {
            const floor = s.rows - 1;
            for (const c of s.cells) {
                const r = s.rnd(c.i, 1);
                const fall = ramp(s.p, 0.16 + r * 0.2, 0.18);
                const lift = ramp(s.p, 0.58 + s.rnd(c.i, 2) * 0.1, 0.1);
                const back = ramp(s.p, 0.76 + s.rnd(c.i, 3) * 0.1, 0.13);
                if (back >= 1)
                    land(s, c, s.p - 0.89 - s.rnd(c.i, 3) * 0.1);
                else if (back > 0)
                    fly(s, c, c.x, 0, out(back), null, DIM);
                else if (lift > 0) {
                    if (lift < 1)
                        s.put(mix(c.x, s.cols / 2, lift), mix(floor, 0, lift * lift), pick(".,'`", s.rnd(c.i, 4)), DIM);
                } else if (fall > 0)
                    s.put(c.x, mix(c.y, floor, fall * fall), fall < 0.3 ? c.ch : pick(".,'`", s.rnd(c.i, 4)), DIM);
                else if (s.p > r * 0.04)
                    rest(s, c, s.p > 0.08 + r * 0.14 ? DIM : c.g);
            }
        }
    },

    decrypt: {
        seconds: 6,
        draw: s => {
            for (const c of s.cells) {
                const typed = (c.ny * 0.8 + c.nx * 0.2) * 0.35;
                const solved = 0.45 + s.rnd(c.i, 1) * s.rnd(c.i, 2) * 0.45;
                if (s.p < typed)
                    continue;
                if (s.p < typed + 0.05)
                    s.put(c.x, c.y, "▓", WHITE);
                else if (s.p < solved)
                    s.put(c.x, c.y, flicker(s, symbols + noise, c.i, 30), c.i % 3 ? DEEP : GREEN);
                else
                    land(s, c, s.p - solved);
            }
        }
    },

    errorcorrect: {
        seconds: 6,
        draw: s => {
            const half = Math.floor(s.cells.length / 2);
            for (const c of s.cells) {
                const pair = c.i % half;
                const wrong = s.rnd(pair, 1) < 0.22 && c.i < half * 2;
                if (s.p < c.nx * 0.1)
                    continue;
                if (!wrong) {
                    rest(s, c);
                    continue;
                }
                const other = s.cells[c.i < half ? c.i + half : c.i - half];
                const fix = 0.2 + s.rnd(pair, 2) * 0.55;
                const t = (s.p - fix) / 0.16;
                if (t < 0)
                    s.put(other.x, other.y, c.ch, s.p > fix - 0.06 ? RED : c.g);
                else if (t < 1)
                    fly(s, c, other.x, other.y, inOut(t), null, WHITE);
                else
                    rest(s, c, t < 1.4 ? GREEN : c.g);
            }
        }
    },

    expand: {
        seconds: 3,
        draw: s => travel(s, 0.2, 0.6, s => [cx(s), cy(s)])
    },

    fireworks: {
        seconds: 8,
        draw: s => {
            const size = 90;
            for (const c of s.cells) {
                const group = Math.floor(s.rnd(c.i, 1) * Math.ceil(s.cells.length / size));
                const launch = s.rnd(group, 11) * 0.5;
                const burst = launch + 0.12;
                if (s.p < launch)
                    continue;
                const bx = 6 + s.rnd(group, 12) * (s.cols - 12);
                const by = 3 + s.rnd(group, 13) * s.rows * 0.4;
                const color = [YELLOW, ORANGE, RED, CYAN, GREEN, WHITE][group % 6];
                if (s.p < burst) {
                    const y = mix(s.rows - 1, by, out(ramp(s.p, launch, 0.12)));
                    s.put(bx, y, "█", color);
                    s.put(bx, y + 1, "|", DIM);
                    continue;
                }
                const a = s.rnd(c.i, 2) * 2 * Math.PI;
                const far = (0.4 + 0.6 * s.rnd(c.i, 3)) * 9;
                const ex = bx + Math.cos(a) * far * 2, ey = by + Math.sin(a) * far;
                const grow = ramp(s.p, burst, 0.12);
                const fall = ramp(s.p, burst + 0.16, 0.18);
                if (fall >= 1)
                    land(s, c, s.p - burst - 0.34);
                else if (fall > 0)
                    fly(s, c, ex, ey + 1.5, inOut(fall), null, fall < 0.6 ? color : c.g);
                else
                    s.put(mix(bx, ex, out(grow)), mix(by, ey, out(grow)) + ramp(s.p, burst + 0.08, 0.08) * 1.5, flicker(s, "*+.", c.i, 50), color);
            }
        }
    },

    highlight: {
        seconds: 3.5,
        draw: s => {
            const band = ramp(s.p, 0.25, 0.65) * 1.4 - 0.2;
            for (const c of s.cells) {
                if (s.p < c.ny * 0.15)
                    continue;
                const d = Math.abs((c.nx * 0.75 + c.ny * 0.25) - band);
                rest(s, c, s.p < 0.9 && d < 0.04 ? WHITE : s.p < 0.9 && d < 0.1 ? 5 : c.g);
            }
        }
    },

    laseretch: {
        seconds: 7,
        draw: s => {
            // Column by column, down then up.
            const order = c => ((c.x - s.box.left) + (((c.x - s.box.left) % 2 ? s.box.height - 1 - (c.y - s.box.top) : c.y - s.box.top) / s.box.height)) / s.box.width;
            const at = s.p / 0.88;
            let head = null, headOrder = -1;
            for (const c of s.cells) {
                const o = order(c);
                if (o > at)
                    continue;
                if (o > headOrder) {
                    head = c;
                    headOrder = o;
                }
                const age = at - o;
                rest(s, c, age < 0.02 ? WHITE : age < 0.05 ? YELLOW : age < 0.09 ? ORANGE : c.g);
            }
            if (!head || at >= 1)
                return;
            for (let k = 1; k <= head.y; k++)
                s.put(head.x + k, head.y - k, "╱", k < 3 ? WHITE : RED);
            for (let k = 0; k < 14; k++) {
                const t = (s.p * 9 + s.rnd(k, 3)) % 1;
                s.put(head.x + (s.rnd(k, 4) - 0.5) * 16 * t, head.y + t * t * 8, pick(".,*'", s.rnd(k, 5)), t < 0.4 ? YELLOW : ORANGE);
            }
        }
    },

    matrix: {
        seconds: 8,
        draw: s => {
            const pool = symbols + "ZXKMOHAT";
            // Rain over the whole screen, thinning out at the end.
            for (let x = 0; x < s.cols; x++) {
                const speed = 1.2 + s.rnd(x, 1) * 1.8;
                const head = ((s.p * 8 * speed + s.rnd(x, 2) * 3) % 2.2) * s.rows - 2;
                const length = 5 + Math.floor(s.rnd(x, 3) * 12);
                if (s.p > 0.62 + s.rnd(x, 4) * 0.22)
                    continue;
                for (let k = 0; k < length; k++)
                    s.put(x, head - k, flicker(s, pool, x * 97 + k, 25), k === 0 ? WHITE : k < length / 2 ? GREEN : DEEP);
            }
            for (const c of s.cells) {
                const caught = 0.45 + s.rnd(c.i, 5) * 0.35;
                if (s.p < caught)
                    continue;
                if (s.p < caught + 0.1)
                    s.put(c.x, c.y, flicker(s, pool, c.i, 30), GREEN);
                else
                    land(s, c, s.p - caught - 0.1);
            }
        }
    },

    middleout: {
        seconds: 4,
        draw: s => {
            for (const c of s.cells) {
                const row = Math.round(cy(s));
                if (s.p < 0.4)
                    s.put(mix(cx(s), c.x, out(ramp(s.p, 0, 0.38))), row, c.ch, DIM);
                else
                    s.put(c.x, mix(row, c.y, inOut(ramp(s.p, 0.45, 0.45))), c.ch, s.p < 0.9 ? WHITE : c.g);
            }
        }
    },

    orbittingvolley: {
        seconds: 7,
        draw: s => {
            // Four launchers go round the edge and fire the nearest cells,
            // ring after ring from the middle.
            const w = s.cols - 1, h = s.rows - 1, around = 2 * (w + h);
            const point = u => {
                let d = ((u % 1) + 1) % 1 * around;
                if (d < w)
                    return [d, 0];
                d -= w;
                if (d < h)
                    return [w, d];
                d -= h;
                return d < w ? [w - d, h] : [0, h - (d - w)];
            };
            const turn = s.p * 3;
            for (const c of s.cells) {
                const fire = Math.hypot(c.nx - 0.5, c.ny - 0.5) / 0.71 * 0.65 + s.rnd(c.i, 1) * 0.05;
                if (s.p < fire)
                    continue;
                const from = point(Math.floor(s.rnd(c.i, 2) * 4) / 4 + fire * 3);
                const t = ramp(s.p, fire, 0.22);
                if (t >= 1)
                    land(s, c, s.p - fire - 0.22);
                else
                    fly(s, c, from[0], from[1], out(t), null, c.g);
            }
            if (s.p < 0.75)
                for (let k = 0; k < 4; k++) {
                    const at = point(k / 4 + turn);
                    s.put(at[0], at[1], "█", WHITE);
                }
        }
    },

    overflow: {
        seconds: 6,
        draw: s => {
            // Rows scroll up in a random order; the last screenful is in order.
            const h = s.box.height, loose = h * 3;
            const lines = [];
            for (const c of s.cells)
                (lines[c.y - s.box.top] || (lines[c.y - s.box.top] = [])).push(c);
            const start = -(s.rows - s.box.top), end = loose;
            const offset = Math.floor(mix(start, end, out(clamp(s.p / 0.92))));
            for (let j = 0; j < loose + h; j++) {
                const y = s.box.top + j - offset;
                if (y < 0 || y >= s.rows)
                    continue;
                const line = lines[j < loose ? Math.floor(s.rnd(j, 1) * h) : j - loose];
                for (const c of line || [])
                    s.put(c.x, y, c.ch, j < loose ? DIM : c.g);
            }
        }
    },

    pour: {
        seconds: 6,
        draw: s => {
            const levels = s.box.height;
            for (const c of s.cells) {
                const dy = c.y - s.box.top;
                const along = dy % 2 ? c.nx : 1 - c.nx;
                const start = (levels - 1 - dy) / levels * 0.78 + along * 0.08;
                const t = ramp(s.p, start, 0.13);
                if (s.p < start)
                    continue;
                if (t >= 1)
                    land(s, c, s.p - start - 0.13);
                else
                    fly(s, c, c.x, 0, t * t, null, WHITE);
            }
        }
    },

    print: {
        seconds: 7,
        draw: s => {
            const head = s.p / 0.96 * s.box.height;
            const line = Math.floor(head);
            const column = s.box.left + (head - line) * (s.box.width + 4);
            for (const c of s.cells) {
                const dy = c.y - s.box.top;
                if (dy < line)
                    rest(s, c);
                else if (dy === line && c.x < column)
                    rest(s, c, column - c.x < 3 ? WHITE : c.g);
            }
            if (line < s.box.height)
                s.put(column, s.box.top + line, "█", WHITE);
        }
    },

    rain: {
        seconds: 5,
        draw: s => travel(s, 0.6, 0.32, (s, c) => [c.x, 0], t => t * t, (s, c) => pick("o.,*|'", s.rnd(c.i, 2)), CYAN)
    },

    randomsequence: {
        seconds: 4,
        draw: s => {
            for (const c of s.cells) {
                const at = s.rnd(c.i, 1) * 0.92;
                if (s.p >= at)
                    land(s, c, s.p - at);
            }
        }
    },

    rings: {
        seconds: 8,
        draw: s => {
            const rings = 5;
            for (const c of s.cells) {
                const ring = c.i % rings;
                const r = s.rows * (0.1 + ring * 0.085);
                const a = s.rnd(c.i, 1) * 2 * Math.PI + (ring % 2 ? -1 : 1) * s.p * 9;
                const x = s.cols / 2 + Math.cos(a) * r * 2, y = s.rows / 2 + Math.sin(a) * r;
                const join = ramp(s.p, 0.04 + s.rnd(c.i, 2) * 0.1, 0.18);
                const leave = ramp(s.p, 0.68 + s.rnd(c.i, 3) * 0.08, 0.2);
                if (leave >= 1)
                    land(s, c, s.p - 0.88 - s.rnd(c.i, 3) * 0.08);
                else if (leave > 0)
                    fly(s, c, x, y, inOut(leave), null, c.g);
                else
                    s.put(mix(c.x, x, out(join)), mix(c.y, y, out(join)), c.ch, join < 0.2 ? DIM : (ring % 6));
            }
        }
    },

    scattered: {
        seconds: 4,
        draw: s => travel(s, 0.35, 0.5, (s, c) => [s.rnd(c.i, 2) * s.cols, s.rnd(c.i, 3) * s.rows], inOut)
    },

    slice: {
        seconds: 3.5,
        draw: s => {
            const k = out(ramp(s.p, 0, 0.9));
            for (const c of s.cells)
                s.put(c.x, c.y + (c.nx < 0.5 ? -1 : 1) * Math.round((1 - k) * s.rows), c.ch, c.g);
        }
    },

    slide: {
        seconds: 4,
        draw: s => {
            for (const c of s.cells) {
                const start = c.ny * 0.5;
                if (s.p < start)
                    continue;
                const t = ramp(s.p, start, 0.45);
                const from = (c.y - s.box.top) % 2 ? c.x + s.cols - s.box.left : c.x - s.box.left - s.box.width;
                s.put(mix(from, c.x, out(t)), c.y, c.ch, t < 1 ? DIM : c.g);
            }
        }
    },

    smoke: {
        seconds: 5,
        draw: s => {
            const ox = s.box.left + s.rnd(1, 1) * s.box.width, oy = s.box.top + s.rnd(2, 1) * s.box.height;
            const dist = (x, y) => Math.hypot((x - ox) / 2, y - oy);
            const far = Math.hypot(s.cols / 2, s.rows) + 8;
            const front = s.p * far * 1.15;
            for (let k = 0; k < 600; k++) {
                const a = s.rnd(k, 2) * 2 * Math.PI;
                const r = front - s.rnd(k, 3) * 8;
                if (r > 0 && s.p < 0.9)
                    s.put(ox + Math.cos(a) * r * 2, oy + Math.sin(a) * r, flicker(s, "░░▒", k, 20), DIM);
            }
            for (const c of s.cells) {
                const behind = front - dist(c.x, c.y);
                if (behind > 5)
                    rest(s, c);
                else if (behind > 0)
                    s.put(c.x, c.y, behind < 2 ? "▓" : "▒", behind < 2 ? DIM : WHITE);
            }
        }
    },

    spotlights: {
        seconds: 8,
        draw: s => {
            const gather = inOut(ramp(s.p, 0.6, 0.15));
            const grow = ramp(s.p, 0.75, 0.22);
            const lights = [0, 1, 2].map(k => [
                    mix(cx(s) + Math.sin(s.p * (9 + k * 4) + k * 2) * s.box.width * 0.55, cx(s), gather),
                    mix(cy(s) + Math.cos(s.p * (13 - k * 3) + k) * s.box.height * 0.55, cy(s), gather)]);
            const radius = 6 + grow * grow * s.box.width;
            for (const c of s.cells) {
                let near = 1e9;
                for (const l of lights)
                    near = Math.min(near, Math.hypot((c.x - l[0]) / 2, c.y - l[1]));
                if (near < radius)
                    rest(s, c, near > radius - 1.5 && grow < 1 ? WHITE : c.g);
                else if (s.p > s.rnd(c.i, 1) * 0.1)
                    rest(s, c, DIM);
            }
        }
    },

    spray: {
        seconds: 4,
        draw: s => travel(s, 0.65, 0.28, s => [s.cols - 1, s.rows / 2], out)
    },

    swarm: {
        seconds: 8,
        draw: s => {
            const size = 120;
            for (const c of s.cells) {
                const group = Math.floor(c.i / size);
                const born = group * 0.5 / Math.ceil(s.cells.length / size);
                if (s.p < born)
                    continue;
                const way = k => [6 + s.rnd(group * 7 + k, 11) * (s.cols - 12), 4 + s.rnd(group * 7 + k, 12) * (s.rows - 8)];
                const jx = (s.rnd(c.i, 1) - 0.5) * 14 + Math.sin(s.p * 40 + c.i) * 1.5;
                const jy = (s.rnd(c.i, 2) - 0.5) * 6 + Math.cos(s.p * 37 + c.i) * 0.8;
                const t = (s.p - born) / 0.34 * 2;
                if (t < 2) {
                    const leg = Math.floor(t), from = way(leg), to = way(leg + 1), k = inOut(t - leg);
                    s.put(mix(from[0], to[0], k) + jx, mix(from[1], to[1], k) + jy, c.ch, [YELLOW, CYAN, ORANGE, GREEN][group % 4]);
                } else {
                    const from = way(2), u = ramp(s.p, born + 0.34 + s.rnd(c.i, 3) * 0.04, 0.12);
                    if (u >= 1)
                        land(s, c, s.p - born - 0.46 - s.rnd(c.i, 3) * 0.04);
                    else
                        fly(s, c, from[0] + jx, from[1] + jy, inOut(u), null, c.g);
                }
            }
        }
    },

    sweep: {
        seconds: 4,
        draw: s => {
            const first = ramp(s.p, 0, 0.42) * 1.15, second = ramp(s.p, 0.5, 0.42) * 1.15;
            for (const c of s.cells) {
                const behind = first - c.nx, back = second - (1 - c.nx);
                if (back > 0.08)
                    rest(s, c);
                else if (back > 0)
                    s.put(c.x, c.y, flicker(s, "█▓▒░", c.i), WHITE);
                else if (behind > 0.08)
                    rest(s, c, DIM);
                else if (behind > 0)
                    s.put(c.x, c.y, flicker(s, "█▓▒░", c.i), DIM);
            }
        }
    },

    synthgrid: {
        seconds: 7,
        draw: s => {
            const left = s.box.left - 2, top = s.box.top - 1;
            const right = s.box.left + s.box.width + 1, bottom = s.box.top + s.box.height;
            const stepX = 11, stepY = 5;
            for (const c of s.cells) {
                const block = Math.floor((c.x - left) / stepX) * 31 + Math.floor((c.y - top) / stepY);
                const fill = 0.2 + s.rnd(block, 1) * 0.35;
                const done = fill + 0.1 + s.rnd(c.i, 2) * 0.2;
                if (s.p >= done)
                    land(s, c, s.p - done);
                else if (s.p >= fill)
                    s.put(c.x, c.y, flicker(s, "░▒▓", c.i, 25), (block + c.i) % 2 ? CYAN : DIM);
            }
            const grow = ramp(s.p, 0, 0.18) * (1 - ramp(s.p, 0.84, 0.14));
            if (grow <= 0)
                return;
            const across = (right - left) * grow, down = (bottom - top) * grow;
            const rowsAt = [], colsAt = [];
            for (let y = top; y < bottom; y += stepY)
                rowsAt.push(y);
            for (let x = left; x < right; x += stepX)
                colsAt.push(x);
            rowsAt.push(bottom);
            colsAt.push(right);
            for (const y of rowsAt)
                for (let x = left; x <= left + across; x++)
                    s.put(x, y, "─", DEEP);
            for (const x of colsAt)
                for (let y = top; y <= top + down; y++)
                    s.put(x, y, rowsAt.includes(y) ? "┼" : "│", DEEP);
        }
    },

    thunderstorm: {
        seconds: 8,
        draw: s => {
            const strike = [0.22, 0.43, 0.6, 0.78].find(at => s.p >= at && s.p < at + 0.06);
            const clearing = ramp(s.p, 0.82, 0.13);
            for (let k = 0; k < 130; k++) {
                if (s.rnd(k, 1) < clearing)
                    continue;
                const t = (s.p * (7 + s.rnd(k, 2) * 5) + s.rnd(k, 3)) % 1;
                s.put(s.rnd(k, 4) * s.cols + t * 8, t * s.rows, "\\", DIM);
            }
            for (const c of s.cells) {
                if (s.p < c.ny * 0.1)
                    continue;
                rest(s, c, strike !== undefined && s.p < strike + 0.025 ? WHITE : c.nx < clearing * 1.1 ? c.g : DIM);
            }
            if (strike !== undefined) {
                let x = Math.floor(s.rnd(Math.floor(strike * 100), 5) * s.cols);
                for (let y = 0; y < s.rows * ramp(s.p, strike, 0.02); y++) {
                    const step = Math.floor(s.rnd(y, Math.floor(strike * 100)) * 3) - 1;
                    s.put(x, y, step < 0 ? "╱" : step > 0 ? "╲" : "│", y % 7 ? YELLOW : WHITE);
                    x += step;
                }
            }
        }
    },

    unstable: {
        seconds: 7,
        draw: s => {
            const n = s.cells.length;
            for (const c of s.cells) {
                // Jumbled: each one in somebody else's place.
                const other = s.cells[(c.i * 7 + 13) % n];
                const edge = s.rnd(c.i, 1);
                const ex = edge < 0.5 ? s.rnd(c.i, 2) * (s.cols - 1) : edge < 0.75 ? 0 : s.cols - 1;
                const ey = edge < 0.25 ? 0 : edge < 0.5 ? s.rows - 1 : s.rnd(c.i, 3) * (s.rows - 1);
                const blow = ramp(s.p, 0.4, 0.14);
                const back = ramp(s.p, 0.64 + s.rnd(c.i, 4) * 0.08, 0.22);
                if (back >= 1)
                    land(s, c, s.p - 0.86 - s.rnd(c.i, 4) * 0.08);
                else if (back > 0)
                    fly(s, c, ex, ey, inOut(back), null, back < 0.5 ? ORANGE : c.g);
                else if (blow > 0)
                    s.put(mix(other.x, ex, out(blow)), mix(other.y, ey, out(blow)), c.ch, RED);
                else if (s.p > s.rnd(c.i, 5) * 0.08) {
                    const shake = ramp(s.p, 0.14, 0.26);
                    const t = Math.floor(s.p * 90);
                    const dx = s.rnd(c.i, 60 + t) < shake * 0.6 ? (s.rnd(c.i, 160 + t) < 0.5 ? -1 : 1) : 0;
                    s.put(other.x + dx, other.y, c.ch, s.rnd(c.i, 6) < shake ? RED : c.g);
                }
            }
        }
    },

    vhstape: {
        seconds: 6,
        draw: s => {
            const step = Math.floor(s.p * 24);
            const snow = s.p > 0.62 && s.p < 0.78;
            for (const c of s.cells) {
                const row = c.y - s.box.top;
                if (s.p < s.rnd(row, 1) * 0.12)
                    continue;
                const glitch = s.p < 0.9 && s.rnd(row + step * 37, 2) < 0.14;
                const shift = glitch ? Math.round((s.rnd(row + step * 37, 3) - 0.5) * 14) : 0;
                if (snow)
                    s.put(c.x, c.y, flicker(s, "░▒▓ ", c.i, 60), c.i % 2 ? DIM : WHITE);
                else if (glitch) {
                    s.put(c.x + shift + 1, c.y, c.ch, c.i % 2 ? RED : CYAN);
                    s.put(c.x + shift, c.y, c.ch, c.i % 3 ? WHITE : CYAN);
                } else
                    rest(s, c);
            }
        }
    },

    waves: {
        seconds: 5,
        draw: s => {
            for (const c of s.cells) {
                // Three crests pass, then the character stays.
                const t = (s.p * 1.25 - c.nx * 0.45) / 0.65;
                if (t < 0)
                    continue;
                if (t >= 1) {
                    rest(s, c);
                    continue;
                }
                const crest = Math.abs(Math.sin(t * Math.PI * 3));
                s.put(c.x, c.y, bars[Math.floor(crest * 7)], Math.floor(crest * 5));
            }
        }
    },

    wipe: {
        seconds: 3,
        draw: s => {
            const front = ramp(s.p, 0, 0.92) * 1.08;
            for (const c of s.cells) {
                const behind = front - (c.nx + c.ny) / 2;
                if (behind >= 0)
                    rest(s, c, behind < 0.05 ? WHITE : c.g);
            }
        }
    }
};
