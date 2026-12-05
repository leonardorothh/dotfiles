.pragma library

// Decisions behind services/Notifs.qml, free of QML so they can be tested:
// the Do Not Disturb schedule, game detection, per-app rules and what
// happens to an incoming notification.

// "H:MM" or "HH:MM" to minutes since midnight, -1 if invalid.
function parseTime(text) {
    const m = /^(\d{1,2}):(\d{2})$/.exec(String(text ?? "").trim());
    if (!m)
        return -1;
    const h = Number(m[1]), min = Number(m[2]);
    return h < 24 && min < 60 ? h * 60 + min : -1;
}

// The schedule window that starts on the day `offset` days from `date`, or
// null: that weekday is off, or the times are invalid or equal. An end
// before the start falls on the following day.
function _window(sched, date, offset) {
    const start = parseTime(sched.start), end = parseTime(sched.end);
    if (start < 0 || end < 0 || start === end)
        return null;
    const at = (day, minutes) => new Date(date.getFullYear(), date.getMonth(), date.getDate() + day, Math.floor(minutes / 60), minutes % 60);
    const from = at(offset, start);
    if (!Array.from(sched.days ?? []).includes(from.getDay()))
        return null;
    return {
        from: from.getTime(),
        to: at(end < start ? offset + 1 : offset, end).getTime()
    };
}

function inSchedule(sched, date) {
    if (!sched || !sched.enabled)
        return false;
    const t = date.getTime();
    return [-1, 0].some(offset => {
        const w = _window(sched, date, offset);
        return w !== null && t >= w.from && t < w.to;
    });
}

// Epoch ms of the next scheduled start or end after `date`, 0 if none.
function nextBoundary(sched, date) {
    if (!sched || !sched.enabled)
        return 0;
    const t = date.getTime();
    let next = 0;
    for (let offset = -1; offset <= 8; offset++) {
        const w = _window(sched, date, offset);
        if (!w)
            continue;
        for (const b of [w.from, w.to])
            if (b > t && (next === 0 || b < next))
                next = b;
    }
    return next;
}

// How long a manual choice made at `date` holds: epoch ms of the next
// scheduled start or end, -1 if the schedule has no window to end it (no
// weekday, equal or invalid times), 0 without a schedule.
function overrideUntil(sched, date) {
    if (!sched || !sched.enabled)
        return 0;
    return nextBoundary(sched, date) || -1;
}

// With a schedule, a manual choice holds until `until` (overrideUntil).
function effectiveDnd(manual, until, sched, date) {
    if (!sched || !sched.enabled || date.getTime() < until || (until === -1 && nextBoundary(sched, date) === 0))
        return !!manual;
    return inSchedule(sched, date);
}

// Steam games, plus the window classes the user added.
function isGame(appId, classes) {
    const id = String(appId ?? "").toLowerCase();
    if (!id)
        return false;
    return /^steam_app_\d+$/.test(id) || Array.from(classes ?? []).some(c => String(c).trim().toLowerCase() === id);
}

// The stored rule of an app, tolerant of hand-edited entries.
function appRule(apps, name) {
    const r = apps?.[name];
    return {
        mode: r?.mode === "history" || r?.mode === "block" ? r.mode : "allow",
        priority: r?.priority === true
    };
}

// The island's new-track popup (media players, not a notification).
// s = { trackPopups, hideInGames }, st = { dnd, gaming }
function showTrackPopup(s, st) {
    return !!s.trackPopups && !st.dnd && !(st.gaming && s.hideInGames);
}

// n = { app, critical, announced }
// s = { enabled, apps, hideInGames, showOverFullscreen }
// st = { dnd, gaming }
// Returns { action: "popup" | "history" | "drop", overFullscreen }.
function decide(n, s, st) {
    const result = (action, overFullscreen) => ({
            action: action,
            overFullscreen: !!overFullscreen
        });
    // Already shown by services/Alerts.qml.
    if (n.announced)
        return result("history");
    const rule = appRule(s.apps, n.app);
    if (rule.mode === "block")
        return result("drop");
    if (!s.enabled || rule.mode === "history")
        return result("history");
    if (n.critical || rule.priority)
        return result("popup", true);
    if (st.dnd || (st.gaming && s.hideInGames))
        return result("history");
    return result("popup", s.showOverFullscreen);
}
