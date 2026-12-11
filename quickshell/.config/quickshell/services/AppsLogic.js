.pragma library

// argv that starts a desktop entry. `command` is the entry's parsed Exec line;
// entries with Terminal=true run inside `terminal`, the apps.terminal setting.
// "-e" is understood by kitty, foot, alacritty, ghostty, wezterm and konsole.
function launchCommand(command, runInTerminal, terminal) {
    const argv = Array.from(command);
    if (!runInTerminal)
        return argv;
    const term = (terminal ?? "").trim() || "kitty";
    return term.split(/\s+/).concat("-e", argv);
}
