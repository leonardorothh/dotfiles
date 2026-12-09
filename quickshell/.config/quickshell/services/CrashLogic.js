.pragma library

// Which journal entries are worth a notification (services/CrashWatch.qml):
// a program of this user that crashed, or was killed for lack of memory.

// systemd-coredump, systemd-oomd, and systemd noting a kernel OOM kill.
const coredumpId = "fc2e22bc6ee647b6b90729ab34a250b1";
const oomdKillId = "d989611b15e44c9dbf31e3c81256e4ed";
const oomKillId = "fe6faa94e7774663a0da52717891d8ef";

// One program is announced once per minute; a crash this close after an
// out-of-memory kill is that kill.
const repeatMs = 60000;
const oomGraceMs = 15000;

// "app-flatpak-org.mozilla.firefox-123.scope" -> "firefox". "" for units that
// do not name a program (slices, the session).
function unitName(unit) {
    const u = String(unit ?? "").replace(/\\x([0-9a-f]{2})/gi, (m, h) => String.fromCharCode(parseInt(h, 16)));
    const m = u.match(/^app-(.*?)(?:@[^.]*)?\.(scope|service)$/);
    if (!m)
        return u.endsWith(".service") ? u.replace(/(@[^.]*)?\.service$/, "") : "";
    const id = m[1].replace(/-\d+$/, "").replace(/^(flatpak|Hyprland|hyprland|gnome|dbus)-/, "");
    const parts = id.split(".");
    return parts.length > 2 ? parts[parts.length - 1] : id;
}

// { type: "crash" | "oom", name } for a line of `journalctl -o json`, or null.
function parse(line, uid) {
    let e;
    try {
        e = JSON.parse(line);
    } catch (error) {
        return null;
    }
    const text = v => typeof v === "string" ? v : "";
    if (e.MESSAGE_ID === coredumpId) {
        if (text(e.COREDUMP_UID || e._UID) !== String(uid))
            return null;
        const exe = text(e.COREDUMP_EXE);
        const name = exe.startsWith("/") ? exe.slice(exe.lastIndexOf("/") + 1) : text(e.COREDUMP_COMM);
        return name ? { type: "crash", name: name } : null;
    }
    if (e.MESSAGE_ID === oomdKillId || e.MESSAGE_ID === oomKillId) {
        const unit = text(e.USER_UNIT);
        // Only units of the user's own manager (apps), not system services.
        if (!unit || text(e._UID) !== String(uid) || unit.endsWith(".slice"))
            return null;
        return { type: "oom", name: unitName(unit) };
    }
    return null;
}

// Whether to announce `event` now. `seen` ({ key: ms, oomAt: ms }) is updated.
function accept(seen, event, now) {
    if (event.type === "oom")
        seen.oomAt = now;
    else if (seen.oomAt !== undefined && now - seen.oomAt < oomGraceMs)
        return false;
    const key = event.type + ":" + event.name;
    if (seen[key] !== undefined && now - seen[key] < repeatMs)
        return false;
    seen[key] = now;
    return true;
}
