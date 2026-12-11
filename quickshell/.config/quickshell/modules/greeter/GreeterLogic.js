.pragma library

// Pure parts of the greeter: users, sessions, language-independent.

// Accounts a person logs in with, from /etc/passwd text.
function parseUsers(passwd) {
    const users = [];
    for (const line of passwd.split("\n")) {
        const f = line.split(":");
        if (f.length < 7)
            continue;
        const uid = Number(f[2]);
        if (uid < 1000 || uid >= 60000 || /\/(nologin|false)$/.test(f[6]))
            continue;
        users.push({
            name: f[0],
            fullName: f[4].split(",")[0],
            shell: f[6] || "/bin/sh"
        });
    }
    return users;
}

// Lines of "id\tName\tExec\tDesktopNames" (scripts/greeter-sessions.sh).
function parseSessions(text) {
    const sessions = [];
    for (const line of text.split("\n")) {
        const f = line.split("\t");
        if (f.length < 3 || !f[0] || !f[2])
            continue;
        sessions.push({
            id: f[0],
            name: f[1] || f[0],
            exec: f[2],
            desktop: (f[3] || "").split(";").filter(s => s).join(":")
        });
    }
    return sessions;
}

// The remembered entry when it still exists, else the preferred one, else
// the first.
function pick(list, key, wanted, preferred) {
    return list.find(e => e[key] === wanted) || list.find(e => e[key] === preferred) || list[0] || null;
}

// The next entry after `current`, wrapping around.
function next(list, current, step) {
    if (list.length === 0)
        return null;
    const i = list.indexOf(current);
    return list[((i < 0 ? 0 : i + step) % list.length + list.length) % list.length];
}

// One word of a POSIX sh command line.
function quote(word) {
    return "'" + word.replace(/'/g, "'\\''") + "'";
}

// Through the user's login shell, so the session gets the same environment
// as one started by hand on a TTY. greetd joins these words with spaces and
// runs the line with sh, so the command for -c needs its own quotes.
// The same sh applies the redirection, which keeps the compositor's startup
// messages off the console; they stay readable in the log file.
function launchCommand(user, session) {
    return [user.shell, "-l", "-c", quote("exec " + session.exec),
        ">\"${XDG_RUNTIME_DIR:-/tmp}/atol-session.log\"", "2>&1"];
}

function launchEnvironment(session) {
    const env = ["XDG_SESSION_TYPE=wayland", "XDG_SESSION_DESKTOP=" + session.id];
    if (session.desktop)
        env.push("XDG_CURRENT_DESKTOP=" + session.desktop);
    return env;
}

function parseState(text) {
    try {
        const v = JSON.parse(text);
        if (v && typeof v === "object")
            return {
                user: String(v.user || ""),
                session: String(v.session || "")
            };
    } catch (e) {}
    return {
        user: "",
        session: ""
    };
}
