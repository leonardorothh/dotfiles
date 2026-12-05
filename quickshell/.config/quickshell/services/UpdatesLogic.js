.pragma library

// Rules behind Settings > System > Updates (services/Updates.qml), free of
// QML so they can be tested.

// An error report on stderr. "error" alone is not enough: yay's warnings list
// package names, and some contain it (libgpg-error).
const yayError = /request failed|(^|\s)error:|^\s*(->\s*)?error\b(?!-)/im;

const labels = {
    system: "System",
    aur: "AUR",
    flatpak: "Flatpak"
};

// Outcome of one check: "pending", "none", "failed" or "skipped" (the tool
// is not installed). checkupdates exits 2 when there is nothing; yay exits 1
// both when there is nothing and when the AUR cannot be reached, and only
// stderr tells them apart.
function result(source, code, stdout, stderr) {
    if (code === 127)
        return "skipped";
    const empty = stdout.trim() === "";
    if (code === 0)
        return empty ? "none" : "pending";
    if (source === "system" && code === 2)
        return "none";
    if (source === "aur" && code === 1 && empty && !yayError.test(stderr))
        return "none";
    return "failed";
}

// The state of the card. Pending wins over a failure; a failure is never
// reported as up to date. `detail` names the sources behind the state.
function summary(results) {
    const names = wanted => Object.keys(labels).filter(s => results[s] === wanted).map(s => labels[s]).join(" · ");
    for (const state of ["pending", "failed"]) {
        const detail = names(state);
        if (detail !== "")
            return {
                state: state,
                detail: detail
            };
    }
    return {
        state: names("none") !== "" ? "none" : "failed",
        detail: ""
    };
}
