.pragma library

// Rules of the keyboard shortcuts screen (modules/keys/KeysWindow.qml): which
// binds to list, folded how, under which heading.

const ORDER = ["Shell", "Apps", "Windows", "Focus", "Workspaces", "Monitors", "Screenshot", "Media", "Mouse", "System", "Custom"];

const ARROWS = { left: "←", right: "→", up: "↑", down: "↓" };

// Four binds that differ only in the direction are one line.
const DIRECTIONAL = {
    "focus": "Move focus",
    "window.move": "Move window",
    "window.resize": "Resize window",
    "window.monitor": "Move window to monitor",
    "workspace.monitor": "Move workspace to monitor"
};

function _split(keys) {
    const parts = String(keys).split("+").map(p => p.trim()).filter(p => p);
    return { mods: parts.slice(0, -1).join(" + "), key: parts[parts.length - 1] ?? "" };
}

// [{id, name, category, combos: [keys]}] from the shortcut list of
// services/Input.qml (base binds with the user's changes, then custom ones).
function rows(list) {
    const live = (list ?? []).filter(e => e && e.keys && !e.disabled);
    const folded = {};
    for (const e of live) {
        const m = String(e.id).match(/^(.*)\.(left|right|up|down)$/);
        if (!m || !DIRECTIONAL[m[1]])
            continue;
        const k = _split(e.keys);
        // Remapped to something else than its arrow: it stays on its own.
        if (k.key !== m[2])
            continue;
        const group = m[1] + "|" + k.mods;
        (folded[group] = folded[group] ?? []).push({ entry: e, direction: m[2] });
    }
    const out = [], used = {}, byName = {};
    for (const e of live) {
        const m = String(e.id).match(/^(.*)\.(left|right|up|down)$/);
        let row = { id: e.id, name: e.name, category: e.category, combos: [e.keys] };
        if (m && DIRECTIONAL[m[1]]) {
            const group = m[1] + "|" + _split(e.keys).mods;
            const set = folded[group];
            if (set && set.length > 1 && set.some(x => x.entry === e)) {
                if (used[group])
                    continue;
                used[group] = true;
                const arrows = ["left", "right", "up", "down"].filter(d => set.some(x => x.direction === d)).map(d => ARROWS[d]).join(" ");
                const mods = _split(e.keys).mods;
                row = { id: m[1], name: DIRECTIONAL[m[1]], category: e.category, combos: [mods ? mods + " + " + arrows : arrows] };
            }
        }
        // The same action on two keys is one line with both.
        const same = row.category + "|" + row.name;
        if (byName[same]) {
            byName[same].combos = byName[same].combos.concat(row.combos);
            continue;
        }
        byName[same] = row;
        out.push(row);
    }
    return out;
}

// [{category, rows}] in reading order; unknown categories last.
function groups(list) {
    const by = {};
    for (const r of list)
        (by[r.category] = by[r.category] ?? []).push(r);
    const rank = c => {
        const i = ORDER.indexOf(c);
        return i < 0 ? ORDER.length : i;
    };
    return Object.keys(by).sort((a, b) => rank(a) - rank(b) || a.localeCompare(b)).map(c => ({ category: c, rows: by[c] }));
}

// Splits the groups into `count` columns of similar height, keeping order. A
// heading counts as two rows.
function columns(list, count) {
    const weight = g => g.rows.length + 2;
    let left = list.reduce((sum, g) => sum + weight(g), 0);
    const out = [];
    let i = 0;
    for (let c = 0; c < count && i < list.length; c++) {
        const target = left / (count - c);
        const column = [];
        let height = 0;
        while (i < list.length && (column.length === 0 || c === count - 1 || height + weight(list[i]) / 2 <= target)) {
            column.push(list[i]);
            height += weight(list[i]);
            i++;
        }
        left -= height;
        out.push(column);
    }
    return out;
}
