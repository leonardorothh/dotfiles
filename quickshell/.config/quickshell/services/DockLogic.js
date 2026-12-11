.pragma library

// Rules behind the dock (services/DockApps.qml, services/DockSettings.qml
// and modules/dock/), free of QML so they can be tested.

// The draft's keys. Their defaults (and so their types) are in
// ~/.config/atol/defaults/dock.json: the functions below take that object.
const keys = ["enabled", "mode", "position", "iconSize", "magnification", "appsButton", "edgeGap", "fullWidth", "customOpacity", "opacity"];

// Numeric keys: [min, max, whole number].
const ranges = {
    iconSize: [28, 56, true],
    edgeGap: [0, 120, true],
    opacity: [0.3, 1, false],
    magnification: [1, 2, false]
};

const choices = {
    mode: ["fixed", "dynamic"],
    position: ["bottom", "left", "right"]
};

// A value as the shell may use it: numbers are clamped, a wrong type or an
// unknown choice (hand edited file) gives the default. `defaults`: the
// domain's defaults file.
function sanitize(key, value, defaults) {
    const d = defaults[key];
    // No defaults file (atol package not stowed): nothing to check against.
    if (d === undefined)
        return value;
    if (typeof value !== typeof d)
        return d;
    if (choices[key])
        return choices[key].includes(value) ? value : d;
    const range = ranges[key];
    if (!range)
        return value;
    if (!Number.isFinite(value))
        return d;
    const v = Math.max(range[0], Math.min(range[1], value));
    return range[2] ? Math.round(v) : v;
}

// An IPC argument (always a string) as a value of the key's type.
function parse(key, text, defaults) {
    const d = defaults[key];
    if (typeof d === "boolean")
        return sanitize(key, text === "true" ? true : (text === "false" ? false : text), defaults);
    if (typeof d === "string")
        return sanitize(key, String(text), defaults);
    return sanitize(key, String(text).trim() === "" ? NaN : Number(text), defaults);
}

// The pinned list from the file: unique non-empty strings, in order. It may
// arrive as a QML list, which is not an Array to Array.isArray.
function cleanPinned(value) {
    if (typeof value !== "object" || value === null || typeof value.length !== "number")
        return [];
    const out = [];
    for (let i = 0; i < value.length; i++) {
        const id = value[i];
        if (typeof id === "string" && id !== "" && !out.includes(id))
            out.push(id);
    }
    return out;
}

// The group a window class belongs to: its desktop id, or the class itself
// when no entry matches.
function windowKey(appId, resolve) {
    return resolve(appId) || "class:" + appId;
}

// Group keys of the open windows, in the order they appear.
function windowKeys(windows, resolve) {
    const keys = [];
    for (const w of windows) {
        const key = windowKey(w.appId, resolve);
        if (!keys.includes(key))
            keys.push(key);
    }
    return keys;
}

// Dock items: pinned apps (missing entries skipped), then the running apps
// that are not pinned, in `order`.
function buildItems(pinned, windows, resolve, exists, order) {
    const groups = {};
    for (const w of windows) {
        const key = windowKey(w.appId, resolve);
        if (!groups[key])
            groups[key] = { key: key, id: resolve(w.appId), pinned: false, windows: [] };
        groups[key].windows.push(w.ref);
    }
    const items = cleanPinned(pinned).filter(id => exists(id)).map(id => ({
        key: id,
        id: id,
        pinned: true,
        windows: groups[id] ? groups[id].windows : []
    }));
    const running = mergeOrder(order, windowKeys(windows, resolve));
    for (const key of running)
        if (!items.some(i => i.key === key))
            items.push(groups[key]);
    return items;
}

// `previous` without the keys that left, followed by the new ones.
function mergeOrder(previous, present) {
    const kept = previous.filter(k => present.includes(k));
    return kept.concat(present.filter(k => !kept.includes(k)));
}

// The window a click goes to: the one after the focused window, or the last
// used one when none of the app's windows has the focus.
function nextWindow(refs, focused, last) {
    if (refs.length === 0)
        return null;
    const i = refs.indexOf(focused);
    if (i >= 0)
        return refs[(i + 1) % refs.length];
    return refs.includes(last) ? last : refs[0];
}

function unpin(pinned, id) {
    return pinned.filter(p => p !== id);
}

// Pins `id` at `index`, or moves it there when already pinned.
function pinAt(pinned, id, index) {
    const out = unpin(pinned, id);
    out.splice(Math.max(0, Math.min(out.length, index)), 0, id);
    return out;
}

// pinAt with an index among the pins that are on screen: ids without an
// entry stay in the file and are not counted.
function pinVisible(pinned, id, index, exists) {
    const rest = unpin(pinned, id);
    const shown = rest.filter(p => exists(p));
    const at = Math.max(0, index);
    return pinAt(rest, id, at < shown.length ? rest.indexOf(shown[at]) : rest.length);
}

// Icon sizes under the pointer: a cosine falloff over 2.5 slots on each
// side. `centers` are the resting centers along the edge.
function magnify(centers, pointer, size, slot, strength) {
    const radius = 2.5 * slot;
    return centers.map(c => {
        const d = pointer === null ? radius : Math.abs(pointer - c);
        if (d >= radius)
            return size;
        return size * (1 + (strength - 1) * (Math.cos(Math.PI * d / radius) + 1) / 2);
    });
}

// The icon size that makes `count` icons fit in `available`.
function fitSize(size, count, available, spacing, padding) {
    if (count <= 0)
        return size;
    const room = Math.floor((available - 2 * padding - (count - 1) * spacing) / count);
    return Math.max(16, Math.min(size, room));
}

// Start of each slot along the edge. `rest` are the resting widths from
// `start`, `now` the magnified ones. The point under the pointer stays where
// it is, so the hovered icon does not slide away while the dock grows.
function place(rest, now, spacing, start, pointer) {
    let from = start;
    if (pointer !== null && rest.length > 0) {
        const total = w => w.reduce((a, b) => a + b, 0) + spacing * (w.length - 1);
        const at = Math.max(0, Math.min(total(rest), pointer - start));
        let before = 0, grown = 0, i = 0;
        while (i < rest.length - 1 && at > before + rest[i] + spacing) {
            before += rest[i] + spacing;
            grown += now[i] + spacing;
            i++;
        }
        const inside = at - before;
        // Within the slot proportionally, within the gap after it as is.
        const moved = inside <= rest[i] ? inside / rest[i] * now[i] : now[i] + inside - rest[i];
        from = start + at - grown - moved;
    }
    const out = [];
    for (const w of now) {
        out.push(from);
        from += w + spacing;
    }
    return out;
}

// Where a dragged icon lands among the other pins (`centers`, along the
// edge), or -1 outside the pinned group [from, to].
function dropIndex(centers, along, from, to) {
    if (along < from || along > to)
        return -1;
    return centers.filter(c => c < along).length;
}
