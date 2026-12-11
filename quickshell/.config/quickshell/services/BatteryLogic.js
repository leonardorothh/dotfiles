.pragma library

// The battery history UPower keeps (Settings > Power & Battery).

// Points {t, level, charging}, oldest first, from
// `busctl --json=short ... GetHistory suu charge <seconds> <points>`:
// {"type":"a(udu)","data":[[[time, percent, state], ...]]}, newest first.
// State 0 with level 0 is UPower marking a gap (shutdown, resume), not a
// reading. State 1 is charging.
function parse(text) {
    let rows;
    try {
        rows = JSON.parse(text).data[0];
    } catch (e) {
        return [];
    }
    return (rows ?? []).filter(r => !(r[2] === 0 && r[1] === 0)).map(r => ({
                t: r[0],
                level: r[1],
                charging: r[2] === 1
            })).sort((a, b) => a.t - b.t);
}

// Line segments to draw: a hole longer than `gap` seconds (the machine was
// off) is not joined.
function segments(points, gap) {
    const out = [];
    let current = [];
    for (const p of points) {
        if (current.length && p.t - current[current.length - 1].t > gap) {
            out.push(current);
            current = [];
        }
        current.push(p);
    }
    if (current.length)
        out.push(current);
    return out;
}
