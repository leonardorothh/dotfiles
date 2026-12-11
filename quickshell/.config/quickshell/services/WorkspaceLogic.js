.pragma library

// Rules of per-monitor workspaces on the shell's side. Hyprland's half (and
// the owner of the state file) is hypr lua/lib/workspaces.lua: every monitor
// has a block of ten ids, shown as 1-10.

const SLOTS = 10;

// {connector: block} from the state file ("block\tconnector\tidentity").
function parseBlocks(text) {
    const out = {};
    for (const line of String(text ?? "").split("\n")) {
        const f = line.split("\t");
        if (f.length >= 3 && /^\d+$/.test(f[0]) && f[1] !== "")
            out[f[1]] = parseInt(f[0]);
    }
    return out;
}

// The dots of one screen: {base, count, active}. Dot n (from 1) is the
// workspace base + n. `block` < 0: global workspaces, as without the feature.
function dots(ids, activeId, minimum, block) {
    const base = block >= 0 ? block * SLOTS : 0;
    // A guest from another block has no dot of its own.
    const mine = block >= 0 ? ids.filter(id => id > base && id <= base + SLOTS) : ids;
    const active = activeId > base && (block < 0 || activeId <= base + SLOTS) ? activeId - base : 0;
    let count = Math.max(minimum, active, ...mine.map(id => id - base));
    if (block >= 0)
        count = Math.min(count, SLOTS);
    return { base: base, count: count, active: active };
}
