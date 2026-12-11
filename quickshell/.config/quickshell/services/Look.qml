pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "SettingsLogic.js" as SettingsLogic

// Look of the shell and the desktop, with a live preview.
//
// Settings.appearance holds the saved values. This service holds a draft:
// `Appearance` (the design tokens) and the desktop (Hyprland blur and
// shadows, cursor, app font, icon theme, accent source) follow the draft at
// once, so every change is visible before it is confirmed. save() writes the draft to
// Settings.appearance; revert() goes back to it. Closing the settings window
// with unsaved changes reverts them.
Singleton {
    id: root

    // Keys of Settings.appearance mirrored by the draft.
    readonly property var keys: ["accentFromWallpaper", "opacity", "blur", "shadows", "radius", "fontText", "fontDisplay", "fontSize", "fontWeight", "iconTheme", "folderColorDark", "folderColorLight", "cursorTheme", "cursorSize", "animations", "animationSpeed", "scale"]

    // Draft, filled from Settings.appearance once created (revert()).
    property bool accentFromWallpaper
    property real opacity
    property int blur
    property bool shadows
    property int radius
    property string fontText
    property string fontDisplay
    property int fontSize
    property string fontWeight
    property string iconTheme
    property string folderColorDark
    property string folderColorLight
    property string cursorTheme
    property int cursorSize
    property bool animations
    property real animationSpeed
    property real scale

    readonly property bool dirty: keys.some(k => !_same(root[k], Settings.appearance[k]))

    // Installed choices (scanned at start and when Settings > Appearance
    // opens).
    property var fonts: []        // font family names
    property var iconThemes: []   // families ("Papirus", "breeze", ...)
    property var cursorThemes: []
    property var _cursorDirs: [] // every cursor theme directory name
    property var _iconDirs: []    // every icon theme directory name

    function _same(a, b) {
        return typeof a === "number" ? Math.abs(a - b) < 0.001 : a === b;
    }

    function set(key, value) {
        if (!keys.includes(key)) {
            console.warn("Look: unknown key", key);
            return;
        }
        root[key] = value;
    }

    function save() {
        for (const k of keys)
            if (!_same(root[k], Settings.appearance[k]))
                Settings.appearance[k] = root[k];
    }

    function revert() {
        for (const k of keys)
            root[k] = Settings.appearance[k];
        _remember();
    }

    // What was saved when the draft last looked (SettingsLogic.follow).
    property var _seen: ({})
    function _remember() {
        const seen = {};
        for (const k of keys)
            seen[k] = Settings.appearance[k];
        _seen = seen;
    }
    // A saved value changed while the window is open (a theme switched by a
    // keybind, a hand edit): take it where the draft was not edited.
    function _follow() {
        for (const k of keys) {
            const v = SettingsLogic.follow(_seen[k], root[k], Settings.appearance[k]);
            if (v !== undefined && v !== root[k])
                root[k] = v;
        }
        _remember();
    }

    // Defaults file (~/.config/rice/defaults/appearance.json), for
    // "Reset to defaults".
    function resetDefaults() {
        const d = Settings.appearance.defaults;
        for (const k of keys)
            if (d[k] !== undefined)
                root[k] = d[k];
    }

    // Icon theme directory for a mode: Papirus uses the per-mode folder
    // color themes (Papirus-Atol-Dark/-Light, scripts/papirus-folders-user.sh)
    // once built; any other family "<family>-Dark" when it exists.
    function iconThemeFor(mode) {
        const suffix = mode === "light" ? "-Light" : "-Dark";
        if (iconTheme === "Papirus" && _folderThemesReady)
            return "Papirus-Atol" + suffix;
        const variant = iconTheme + suffix;
        return _iconDirs.includes(variant) ? variant : iconTheme;
    }

    // Cursor families that follow the mode: [dark suffix, light suffix,
    // suffix of the family name]. Same list in lua/lib/settings.lua.
    // "Atol" = Atol-Dark/-Light, "Bibata-Modern" = Bibata-Modern-Classic/-Ice,
    // "Bibata-Modern-Right" = Bibata-Modern-Classic-Right/-Ice-Right.
    readonly property var _cursorPairs: [["-Dark", "-Light", ""], ["-Classic", "-Ice", ""], ["-Classic-Right", "-Ice-Right", "-Right"]]

    // [dark, light] themes of a family name, or null.
    function _cursorFamily(name) {
        for (const [dark, light, suffix] of _cursorPairs) {
            if (suffix && !name.endsWith(suffix))
                continue;
            const base = name.slice(0, name.length - suffix.length);
            if (_cursorDirs.includes(base + dark) && _cursorDirs.includes(base + light))
                return [base + dark, base + light];
        }
        return null;
    }

    // Cursor theme directory for a mode: a family follows the mode.
    function cursorThemeFor(mode) {
        const f = _cursorFamily(cursorTheme);
        return f ? f[mode === "light" ? 1 : 0] : cursorTheme;
    }
    readonly property string activeCursorTheme: cursorThemeFor(Theme.mode)

    function rescan() {
        fontScan.running = true;
        themeScan.running = true;
    }

    // Saved values changed (load, save, hand edit): take them when the draft
    // has nothing pending.
    Connections {
        target: Settings.appearance
        function onAccentFromWallpaperChanged() {
            root._sync();
        }
        function onOpacityChanged() {
            root._sync();
        }
        function onBlurChanged() {
            root._sync();
        }
        function onShadowsChanged() {
            root._sync();
        }
        function onRadiusChanged() {
            root._sync();
        }
        function onFontTextChanged() {
            root._sync();
        }
        function onFontDisplayChanged() {
            root._sync();
        }
        function onFontSizeChanged() {
            root._sync();
        }
        function onFontWeightChanged() {
            root._sync();
        }
        function onIconThemeChanged() {
            root._sync();
        }
        function onFolderColorDarkChanged() {
            root._sync();
        }
        function onFolderColorLightChanged() {
            root._sync();
        }
        function onCursorThemeChanged() {
            root._sync();
        }
        function onCursorSizeChanged() {
            root._sync();
        }
        function onAnimationsChanged() {
            root._sync();
        }
        function onAnimationSpeedChanged() {
            root._sync();
        }
        function onScaleChanged() {
            root._sync();
        }
    }

    // Pending edits are kept while the settings window is open; when it is
    // closed (or never opened), the saved values win.
    function _sync() {
        if (!ShellState.settingsOpen)
            revert();
        else
            _follow();
    }

    Connections {
        target: ShellState
        function onSettingsOpenChanged() {
            if (!ShellState.settingsOpen && root.dirty)
                root.revert();
        }
    }

    Component.onCompleted: {
        revert();
        rescan();
        if (Settings.loaded)
            _applySavedFont();
    }

    // ---- Desktop side effects of the draft (debounced) ----

    // Hyprland blur + shadows, live through `hyprctl eval` into hypr
    // lua/lib/settings.lua (the same mapping Hyprland uses at start). Also
    // re-applied after each matugen run: its post_hook reloads Hyprland,
    // which reads the saved values back.
    readonly property string _hyprState: blur + "/" + shadows + "/" + GameMode.enabled
    on_HyprStateChanged: hyprTimer.restart()
    function reapplyHyprland() {
        hyprTimer.restart();
    }

    Timer {
        id: hyprTimer
        interval: 150
        onTriggered: {
            // Game mode keeps both off whatever the draft says.
            const blur = GameMode.enabled ? 0 : Number(root.blur);
            const shadows = !GameMode.enabled && !!root.shadows;
            const lua = 'require("lib.settings").preview("appearance", { blur = ' + blur + ", shadows = " + shadows + " })";
            hyprEval.command = ["hyprctl", "eval", lua];
            hyprEval.running = true;
        }
    }

    Process {
        id: hyprEval
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() !== "ok")
                console.warn("Look: hyprctl eval:", text.trim())
        }
    }

    Connections {
        target: Wallpaper
        function onBusyChanged() {
            if (!Wallpaper.busy)
                root.reapplyHyprland();
        }
    }

    // Cursor: Hyprland now, GTK/gsettings for apps (scripts/apply-cursor.sh).
    // For programs the shell starts.
    readonly property var cursorEnvironment: activeCursorTheme === "" ? ({}) : ({
            XCURSOR_THEME: activeCursorTheme,
            XCURSOR_SIZE: String(cursorSize),
            HYPRCURSOR_THEME: activeCursorTheme,
            HYPRCURSOR_SIZE: String(cursorSize)
        })

    readonly property string _cursorState: activeCursorTheme + "/" + cursorSize
    on_CursorStateChanged: cursorTimer.restart()

    Timer {
        id: cursorTimer
        interval: 300
        onTriggered: {
            if (cursorProc.running) {
                restart();
                return;
            }
            cursorProc.command = [Quickshell.shellDir + "/scripts/apply-cursor.sh", root.activeCursorTheme, String(root.cursorSize)];
            cursorProc.running = true;
        }
    }

    Process {
        id: cursorProc
        stderr: StdioCollector {
            onStreamFinished: if (text.trim())
                console.warn("Look: apply-cursor:", text.trim())
        }
    }

    // App font: GTK and Qt follow the body font and size
    // (scripts/apply-fonts.sh).
    readonly property string _fontState: fontText + "/" + fontSize
    on_FontStateChanged: fontTimer.restart()

    // At start the saved values may equal the defaults, which emits no change,
    // and a reload with the settings window open keeps the draft on the
    // defaults: take the saved values and apply them once.
    function _applySavedFont() {
        revert();
        fontTimer.restart();
    }

    Connections {
        target: Settings
        function onLoadedChanged() {
            if (Settings.loaded)
                root._applySavedFont();
        }
    }

    Timer {
        id: fontTimer
        interval: 300
        onTriggered: {
            // Before the settings are read the draft only holds defaults.
            if (!Settings.loaded)
                return;
            if (fontProc.running) {
                restart();
                return;
            }
            fontProc.command = [Quickshell.shellDir + "/scripts/apply-fonts.sh", root.fontText, String(root.fontSize)];
            fontProc.running = true;
        }
    }

    Process {
        id: fontProc
        stderr: StdioCollector {
            onStreamFinished: if (text.trim())
                console.warn("Look: apply-fonts:", text.trim())
        }
    }

    // Icon theme: Theme's apply-mode run reads iconThemeFor().
    onIconThemeChanged: Theme.applyAppMode()

    // Accent source: re-render the wallpaper's templates.
    onAccentFromWallpaperChanged: accentTimer.restart()

    Timer {
        id: accentTimer
        interval: 300
        onTriggered: Wallpaper.rerender()
    }

    // qs ipc call look set <key> <value> | save | revert | get <key> | dirty
    IpcHandler {
        target: "look"
        function set(key: string, value: string): string {
            if (!root.keys.includes(key))
                return "unknown key " + key + " (" + root.keys.join(", ") + ")";
            const cur = root[key];
            root.set(key, typeof cur === "boolean" ? value === "true" : (typeof cur === "number" ? Number(value) : value));
            return String(root[key]);
        }
        function get(key: string): string {
            return String(root[key]);
        }
        function save(): void {
            root.save();
        }
        function revert(): void {
            root.revert();
        }
        function dirty(): bool {
            return root.dirty;
        }
    }

    // ---- Papirus folder colors, one per mode ----
    // scripts/papirus-folders-user.sh builds Papirus-Atol-Dark and
    // Papirus-Atol-Light in ~/.local/share/icons (links to Papirus' colored
    // folders, no root); iconThemeFor() picks them for Papirus. Rebuilt live
    // from the draft, like the other appearance previews.

    // Colors with a folder icon in Papirus.
    readonly property var folderColors: ["adwaita", "black", "blue", "bluegrey", "breeze", "brown", "carmine", "cyan", "darkcyan", "deeporange", "green", "grey", "indigo", "magenta", "nordic", "orange", "palebrown", "paleorange", "pink", "red", "teal", "violet", "white", "yaru", "yellow"]
    readonly property string papirusDir: "/usr/share/icons/Papirus"
    property bool _folderThemesReady: false

    function folderIcon(color) {
        return "file://" + papirusDir + "/48x48/places/folder-" + color + ".svg";
    }

    readonly property string _folderState: folderColorDark && folderColorLight ? folderColorDark + "/" + folderColorLight : ""
    on_FolderStateChanged: if (_folderState)
        folderTimer.restart()

    Timer {
        id: folderTimer
        interval: 300
        onTriggered: {
            if (folderProc.running) {
                restart();
                return;
            }
            folderProc.command = [Quickshell.shellDir + "/scripts/papirus-folders-user.sh", root.folderColorDark, root.folderColorLight];
            folderProc.running = true;
        }
    }

    Process {
        id: folderProc
        stderr: StdioCollector {
            id: folderErr
        }
        onExited: code => {
            if (code !== 0) {
                console.warn("Look: papirus-folders-user exited with", code, "-", folderErr.text.trim());
                return;
            }
            root._folderThemesReady = true;
            // Apps pick up the folders with the icon theme of the mode.
            Theme.applyAppMode();
        }
    }

    // ---- Scans ----

    Process {
        id: fontScan
        // First name of each family, without style-only duplicates.
        command: ["sh", "-c", "fc-list : family | cut -d, -f1 | sort -u"]
        stdout: StdioCollector {
            onStreamFinished: root.fonts = text.split("\n").filter(f => f && !f.startsWith("."))
        }
    }

    Process {
        id: themeScan
        // "icons <dir>" for icon themes, "cursor <dir>" for cursor themes.
        command: ["sh", "-c", 'for base in /usr/share/icons "$HOME/.local/share/icons" "$HOME/.icons"; do for d in "$base"/*/; do d=${d%/}; n=${d##*/}; [ -d "$d/cursors" ] && echo "cursor $n"; [ -f "$d/index.theme" ] && grep -q "^Directories" "$d/index.theme" && echo "icons $n"; done; done 2>/dev/null | sort -u']
        stdout: StdioCollector {
            onStreamFinished: {
                const dirs = [], cursors = [];
                for (const line of text.split("\n")) {
                    const sp = line.indexOf(" ");
                    if (sp < 0)
                        continue;
                    const kind = line.slice(0, sp), name = line.slice(sp + 1);
                    if (kind === "cursor")
                        cursors.push(name);
                    else if (name !== "hicolor")
                        dirs.push(name);
                }
                root._iconDirs = dirs;
                // Families: "Papirus-Dark" folds into "Papirus" when it exists.
                // Not a choice: Papirus-Atol-* (the folder color themes) and
                // AdwaitaLegacy (Adwaita's fallback for old icon names).
                root.iconThemes = dirs.filter(n => {
                    const m = n.match(/^(.*)-(Dark|Light|dark|light)$/);
                    return !(m && dirs.includes(m[1])) && !n.startsWith("Papirus-Atol") && n !== "AdwaitaLegacy";
                });
                root._cursorDirs = cursors;
                // A family's two themes show once, by the family name
                // ("Atol", "Bibata-Modern").
                const family = n => {
                    for (const [dark, light, suffix] of root._cursorPairs)
                        for (const end of [dark, light])
                            if (n.endsWith(end)) {
                                const base = n.slice(0, n.length - end.length);
                                if (cursors.includes(base + dark) && cursors.includes(base + light))
                                    return base + suffix;
                            }
                    return "";
                };
                const names = cursors.map(n => family(n) || n);
                root.cursorThemes = names.filter((n, i) => names.indexOf(n) === i);
            }
        }
    }
}
