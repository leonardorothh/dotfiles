.pragma library

// Rules behind services/Capture.qml and the capture overlay, free of QML so
// they can be tested. Rects are {x, y, w, h} in logical pixels.

const minSize = 8;

function _clip(x1, y1, x2, y2, boundW, boundH) {
    const ax = Math.max(0, x1), ay = Math.max(0, y1);
    const bx = Math.min(boundW, x2), by = Math.min(boundH, y2);
    return { x: ax, y: ay, w: bx - ax, h: by - ay };
}

// The selection between two drag points, or null when it is too small to be
// one (a click).
function dragRect(ax, ay, bx, by, boundW, boundH) {
    const r = _clip(Math.round(Math.min(ax, bx)), Math.round(Math.min(ay, by)),
        Math.round(Math.max(ax, bx)), Math.round(Math.max(ay, by)), boundW, boundH);
    return r.w >= minSize && r.h >= minSize ? r : null;
}

function toPixels(rect, scale) {
    return { x: Math.round(rect.x * scale), y: Math.round(rect.y * scale), w: Math.round(rect.w * scale), h: Math.round(rect.h * scale) };
}

// Windows seen on a monitor, relative to it, topmost first. `clients` and
// `monitor` as `hyprctl -j` prints them.
function visibleWindows(clients, monitor) {
    const turned = monitor.transform % 2 === 1;
    const width = Math.round((turned ? monitor.height : monitor.width) / monitor.scale);
    const height = Math.round((turned ? monitor.width : monitor.height) / monitor.scale);
    // Special workspaces are told apart by name (they carry no id).
    const special = monitor.specialWorkspace?.name ?? "";
    const inSpecial = c => special !== "" && c.workspace.name === special;
    // `visible` is false for a window behind a fullscreen one.
    const shown = clients.filter(c => c.mapped && !c.hidden && c.visible !== false && c.monitor === monitor.id
        && (c.workspace.id === monitor.activeWorkspace.id || inSpecial(c)));
    // A shown special workspace covers the others; floating covers tiled.
    const layer = c => (inSpecial(c) ? 2 : 0) + (c.floating ? 1 : 0);
    shown.sort((a, b) => layer(b) - layer(a) || a.focusHistoryID - b.focusHistoryID);
    return shown.map(c => _clip(c.at[0] - monitor.x, c.at[1] - monitor.y,
        c.at[0] - monitor.x + c.size[0], c.at[1] - monitor.y + c.size[1], width, height))
        .filter(r => r.w > 0 && r.h > 0);
}

function windowAt(rects, x, y) {
    return rects.find(r => x >= r.x && x < r.x + r.w && y >= r.y && y < r.y + r.h) ?? null;
}

// Recording frame rate: the monitor's, at most `max`.
function fps(refresh, max) {
    const r = Math.round(refresh);
    return r >= 1 ? Math.min(r, max) : max;
}

const qualities = ["normal", "high", "max"];

function quality(value) {
    return qualities.includes(value) ? value : "high";
}

// Constant bitrate in kbps for the "max" quality: follows the recorded pixels
// and frame rate.
function bitrate(w, h, rate) {
    return Math.max(8000, Math.min(80000, Math.round(w * h * rate * 0.19 / 1000000) * 1000));
}

// gpu-screen-recorder arguments. `target` is an output name or "region";
// `region` is in global coordinates.
function recorderArgs(o) {
    const args = ["-w", o.target];
    if (o.target === "region")
        args.push("-region", o.region.w + "x" + o.region.h + "+" + o.region.x + "+" + o.region.y);
    args.push("-f", String(o.fps), "-k", "h264", "-fallback-cpu-encoding", "yes", "-cursor", "yes",
        // No periodic fps lines: the last log line is the failure reason.
        "-v", "no");
    // "normal" keeps the recorder's own defaults; `size` is in pixels.
    if (o.quality === "high")
        args.push("-q", "ultra", "-cr", "full");
    else if (o.quality === "max")
        args.push("-bm", "cbr", "-q", String(bitrate(o.size.w, o.size.h, o.fps)), "-cr", "full");
    const audio = [];
    if (o.system)
        audio.push("default_output");
    if (o.mic)
        audio.push("default_input");
    if (audio.length > 0)
        args.push("-a", audio.join("|"));
    args.push("-o", o.output);
    return args;
}

function _two(n) {
    return String(n).padStart(2, "0");
}

function fileName(date, ext) {
    return date.getFullYear() + "-" + _two(date.getMonth() + 1) + "-" + _two(date.getDate()) + "_"
        + _two(date.getHours()) + "-" + _two(date.getMinutes()) + "-" + _two(date.getSeconds()) + "." + ext;
}

// Recorded seconds. state: {started, pausedAt (0 when running), pausedTotal}.
function elapsed(state, now) {
    const end = state.pausedAt > 0 ? state.pausedAt : now;
    return Math.max(0, Math.floor(end - state.started - state.pausedTotal));
}

function formatElapsed(seconds) {
    const h = Math.floor(seconds / 3600), m = Math.floor(seconds % 3600 / 60), s = seconds % 60;
    return h > 0 ? h + ":" + _two(m) + ":" + _two(s) : m + ":" + _two(s);
}
