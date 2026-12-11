.pragma library

// Rules behind services/BarSettings.qml and the pill, free of QML so they
// can be tested.

// The draft's keys. Their defaults (and so their types) are in
// ~/.config/rice/defaults/bar.json: the functions below take that object.
const keys = ["notch", "showWeather", "showDate", "showTime", "showBattery", "topGap", "height", "padding", "customOpacity", "opacity", "pillWorkspaces", "workspaceMin", "visualizer", "showTailscale", "order"];

// Numeric keys: [min, max, whole number].
const ranges = {
    topGap: [0, 16, true],
    height: [24, 44, true],
    padding: [8, 32, true],
    opacity: [0.3, 1, false],
    workspaceMin: [1, 10, true]
};

// A value as the shell may use it: numbers are clamped, a wrong type (hand
// edited file) gives the default. `defaults`: the domain's defaults file.
function sanitize(key, value, defaults) {
    const d = defaults[key];
    // No defaults file (rice package not stowed): nothing to check against.
    if (d === undefined)
        return key === "order" ? cleanOrder(value) : value;
    if (key === "order")
        return cleanOrder(value);
    if (typeof value !== typeof d)
        return d;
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
    if (key === "order")
        return cleanOrder(String(text).split(",").map(n => n.trim()));
    const d = defaults[key];
    if (typeof d === "boolean")
        return sanitize(key, text === "true" ? true : (text === "false" ? false : text), defaults);
    return sanitize(key, String(text).trim() === "" ? NaN : Number(text), defaults);
}

// The groups of the pill the user can reorder, in their default order. The
// ones that come and go (recording, equalizer, focus timer) stay leftmost.
const orderItems = ["workspaces", "weather", "date", "clock", "battery", "tailscale"];

// A saved order as a clean list: known names only, no repeats, in the order
// given, with the missing ones after them in the default order. A wrong type
// (hand edited file) gives the default order. The value may be a QML list,
// which is not an Array to Array.isArray.
function cleanOrder(value) {
    const list = value !== null && typeof value === "object" && typeof value.length === "number" ? Array.from(value) : [];
    const known = list.filter((n, i) => orderItems.includes(n) && list.indexOf(n) === i);
    return known.concat(orderItems.filter(n => !known.includes(n)));
}

// The list with the item at `index` moved by `delta` places, kept in range.
function moveItem(list, index, delta) {
    const to = index + delta;
    if (index < 0 || index >= list.length || to < 0 || to >= list.length)
        return list.slice();
    const out = list.slice();
    out.splice(to, 0, out.splice(index, 1)[0]);
    return out;
}

// The options that put something in the resting pill. At least one stays on.
const contentKeys = ["pillWorkspaces", "showWeather", "showDate", "showTime", "showBattery"];

// The content options in effect. Battery needs a battery and the temperature
// a city (`hasWeather`, true when left out); when nothing is left (hand
// edited file, or only the temperature with no city), the time is.
function enabledContent(opts, hasBattery, hasWeather) {
    const on = contentKeys.filter(k => opts[k] && (k !== "showBattery" || hasBattery) && (k !== "showWeather" || hasWeather !== false));
    return on.length > 0 ? on : ["showTime"];
}

// False only for turning off the last content option.
function canSet(opts, key, value, hasBattery) {
    if (value || !contentKeys.includes(key))
        return true;
    return enabledContent(opts, hasBattery).some(k => k !== key);
}

// Groups of the pill, in order. The ones that come and go (recording,
// equalizer, focus timer) stay leftmost, whatever else is on; the rest follow
// `opts.order`.
function segments(opts, state) {
    const on = enabledContent(opts, state.hasBattery, state.hasWeather);
    const shown = {
        workspaces: on.includes("pillWorkspaces"),
        weather: on.includes("showWeather"),
        date: on.includes("showDate"),
        clock: on.includes("showTime"),
        battery: on.includes("showBattery"),
        // Only while it is connected: it cannot be the pill's only content.
        tailscale: opts.showTailscale === true && state.tailscale === true
    };
    return [
        ["recording", state.recording === true],
        ["equalizer", state.playing && opts.visualizer],
        ["focus", state.focus]
    ].filter(s => s[1]).map(s => s[0]).concat(cleanOrder(opts.order).filter(n => shown[n]));
}

// Whether a group draws a separator before itself: not the first one, and not
// the time right after the equalizer.
function separated(list, name) {
    const i = list.indexOf(name);
    return i > 0 && !(name === "clock" && list[i - 1] === "equalizer");
}

// Qt format strings for the clock.
function timeFormats(h24) {
    return h24 ? { time: "HH:mm", ampm: "" } : { time: "hh:mm AP", ampm: "AP" };
}

// Two-digit seconds, for the dashboard clock.
function seconds(date) {
    return String(date.getSeconds()).padStart(2, "0");
}

// Whether a character of the clock turned into another digit.
function digitChanged(prev, next) {
    const digit = /^[0-9]$/;
    return digit.test(prev) && digit.test(next) && prev !== next;
}

// Whether a popup may take the open control center's place for a moment:
// volume / brightness and critical notifications, and never under the
// pointer (the control center's own sliders raise the OSD too).
function coversDashboard(kind, critical, pointerOnIsland) {
    return !pointerOnIsland && (kind === "osd" || (kind === "notification" && critical));
}

// Hours and minutes without the AM/PM mark, for the big clocks. Qt's "h"
// only counts to 12 when the same format carries "AP", so this is by hand.
function shortTime(date, h24) {
    const two = n => String(n).padStart(2, "0");
    const h = date.getHours();
    return (h24 ? two(h) : String(h % 12 || 12)) + ":" + two(date.getMinutes());
}
