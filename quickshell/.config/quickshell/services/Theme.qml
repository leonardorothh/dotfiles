pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Theme switcher.
//
// A theme is a folder with one file per variant:
//   ~/.config/rice/themes/<name>/<variant>.json
// e.g. catppuccin/mocha.json, catppuccin/latte.json, default/dark.json.
// Each file says its own `mode` (dark | light) and its `pair` (the variant
// toggleMode jumps to), and defines surfaces, text and semantic colors (plus
// fallback accents). The real accents always come from the wallpaper:
// matugen renders every template with the theme file imported
// (`--import-json`) and its primary/secondary/tertiary generated in the
// variant's mode (`--mode`).
//
// This service only holds the choice (persisted in Settings.theme) and builds
// the matugen command. Wallpaper owns the matugen process and re-renders when
// `switched` fires.
Singleton {
    id: root

    readonly property string directory: Quickshell.env("HOME") + "/.config/rice/themes"

    readonly property string name: Settings.theme.name || "default"
    readonly property string variant: Settings.theme.variant || "dark"
    readonly property string mode: Settings.theme.mode === "light" ? "light" : "dark"
    readonly property bool dark: mode === "dark"
    // File of the active theme; also the fallback palette for Colors.
    readonly property string path: directory + "/" + name + "/" + variant + ".json"
    // Display name of the active variant ("Catppuccin Mocha").
    readonly property string label: info(name, variant)?.label ?? name + " " + variant

    // From the last scan, sorted by theme folder:
    // [{ name, family, variants: [{ variant, label, mode, pair, palette }] }]
    // `palette` = the file's { surfaces, text, accents, semantic_ansi }.
    property var available: []

    // Emitted after an explicit change (IPC or UI), not when settings load.
    signal switched

    // Target of the last set() until Settings reports it back. Settings
    // writes its keys one by one and re-reads the file, so name/variant/mode
    // can pass through mixed states right after a switch.
    property var _target: null

    function _settle() {
        if (_target && path === _target.path && mode === _target.mode)
            _target = null;
    }
    onPathChanged: _settle()
    onModeChanged: {
        _settle();
        _appMode.restart();
    }

    // matugen invocation for a wallpaper with the active theme.
    // With Look.accentFromWallpaper off, the accents are the theme file's
    // own: `matugen json` takes them as the scheme as-is, and the wallpaper
    // is set with awww directly (only when it changes: `setWallpaper`).
    // `matugen json` panics on the [config.wallpaper] block (no image), so it
    // runs with a copy of the config without it.
    function matugenCommand(wallpaper, setWallpaper) {
        const file = _target ? _target.path : path;
        const m = _target ? _target.mode : mode;
        if (Look.accentFromWallpaper)
            return ["matugen", "image", wallpaper, "--source-color-index", String(Config.wallpaper.sourceColorIndex), "--mode", m, "--import-json", file];
        const run = Quickshell.env("XDG_RUNTIME_DIR") || "/tmp";
        return ["sh", "-c", 'set -e; theme=$1 run=$2 mode=$3 wall=$4 setwall=$5\n' + 'if [ "$setwall" = 1 ]; then awww img "$wall" --transition-type grow --transition-fps 60 --transition-duration 1; fi\n' + 'jq \'{colors: (.accents | with_entries(.value = {default: {color: .value}, dark: {color: .value}, light: {color: .value}}))}\' "$theme" > "$run/rice-theme-accents.json"\n' + '{ echo "[config]"; sed "/^\\[config.wallpaper\\]/,/^$/d" "${XDG_CONFIG_HOME:-$HOME/.config}/matugen/config.toml"; } > "$run/rice-matugen-json.toml"\n' + 'matugen -c "$run/rice-matugen-json.toml" json "$run/rice-theme-accents.json" --mode "$mode" --import-json "$theme"', "sh", file, run, m, wallpaper, setWallpaper ? "1" : "0"];
    }

    // Re-run apply-mode (GTK theme, icons) soon, e.g. after an icon change.
    function applyAppMode() {
        _appMode.restart();
    }

    function variantsOf(theme) {
        return available.find(t => t.name === theme)?.variants ?? [];
    }

    function info(theme, v) {
        return variantsOf(theme).find(x => x.variant === v) ?? null;
    }

    // Switch theme and/or variant. An empty variant keeps the current mode
    // when the theme has a variant in it (the first one, in file order of
    // the scan), otherwise takes the theme's first variant.
    function set(theme, v) {
        const variants = variantsOf(theme);
        if (variants.length === 0) {
            console.warn("Theme: unknown theme", theme, "in", directory);
            rescan();
            return false;
        }
        let pick = v ? variants.find(x => x.variant === v) : (variants.find(x => x.variant === variant) ?? _main(variants, mode) ?? variants[0]);
        if (!pick) {
            console.warn("Theme:", theme, "has no variant", v);
            return false;
        }
        if (theme === name && pick.variant === variant)
            return true;
        _target = {
            path: directory + "/" + theme + "/" + pick.variant + ".json",
            mode: pick.mode
        };
        Settings.theme.name = theme;
        Settings.theme.variant = pick.variant;
        Settings.theme.mode = pick.mode;
        switched();
        return true;
    }

    // A theme's main variant in a mode: the one the other mode pairs with
    // (Latte pairs with Mocha), else the first one in that mode.
    function _main(variants, m) {
        const inMode = variants.filter(x => x.mode === m);
        return inMode.find(c => variants.some(o => o.mode !== m && o.pair === c.variant)) ?? inMode[0];
    }

    // Same theme, other mode: the variant's pair, else the main variant in
    // the requested mode.
    function setMode(newMode) {
        if (newMode === mode)
            return true;
        const pair = info(name, variant)?.pair;
        const target = variantsOf(name).find(x => x.variant === pair && x.mode === newMode) ?? _main(variantsOf(name), newMode);
        if (!target) {
            console.warn("Theme:", name, "has no", newMode, "variant");
            return false;
        }
        return set(name, target.variant);
    }

    function toggleMode() {
        return setMode(dark ? "light" : "dark");
    }

    function rescan() {
        if (!_scan.running)
            _scan.running = true;
    }

    // qs ipc call theme set <name> [variant] | setMode <dark|light> | toggleMode | list | current
    IpcHandler {
        target: "theme"
        // `qs ipc call` needs every argument: pass "" to keep the mode.
        function set(theme: string, variant: string): bool {
            return root.set(theme, variant);
        }
        function setMode(mode: string): bool {
            return root.setMode(mode);
        }
        function toggleMode(): bool {
            return root.toggleMode();
        }
        function list(): string {
            root.rescan();
            return root.available.map(t => t.name + ": " + t.variants.map(v => v.variant + (v.mode === "light" ? " (light)" : "")).join(", ")).join("\n");
        }
        function current(): string {
            return root.name + " " + root.variant + " (" + root.mode + ")";
        }
    }

    // One JSON line per file: path, family, variant label, mode, pair and
    // the palette (for previews in the settings theme picker).
    // -L: the themes folder is a stow symlink.
    Process {
        id: _scan
        running: true
        command: ["sh", "-c", 'find -L "$1" -mindepth 2 -maxdepth 2 -name "*.json" -print0 | sort -z | xargs -0 -r jq -c \'{file: input_filename, family: (.family // ""), label: (.name // ""), mode: (.mode // "dark"), pair: (.pair // ""), palette: {surfaces, text, accents, semantic_ansi}}\'', "sh", root.directory]
        stdout: StdioCollector {
            onStreamFinished: {
                const byName = {};
                const list = [];
                for (const line of text.split("\n")) {
                    let entry;
                    try {
                        entry = JSON.parse(line);
                    } catch (e) {
                        continue;
                    }
                    const {
                        file,
                        family,
                        label,
                        mode,
                        pair,
                        palette
                    } = entry;
                    const m = file?.match(/\/([^\/]+)\/([^\/]+)\.json$/);
                    if (!m)
                        continue;
                    if (!byName[m[1]]) {
                        byName[m[1]] = {
                            name: m[1],
                            family: family || m[1],
                            variants: []
                        };
                        list.push(byName[m[1]]);
                    }
                    byName[m[1]].variants.push({
                        variant: m[2],
                        label: label || m[2],
                        mode: mode === "light" ? "light" : "dark",
                        pair: pair,
                        palette: palette
                    });
                }
                root.available = list;
            }
        }
    }

    // Apps follow the mode: color-scheme, GTK theme and icons
    // (scripts/apply-mode.sh, idempotent). Runs on start too, so apps catch
    // up with a mode changed while the shell was down. The timer lets
    // Settings settle (it passes through mixed states while loading or
    // writing), and a change during a run queues one more run.
    Component.onCompleted: _appMode.restart()

    Timer {
        id: _appMode
        interval: 300
        onTriggered: {
            if (_applyMode.running) {
                _applyMode.pending = true;
                return;
            }
            _applyMode.command = [Quickshell.shellDir + "/scripts/apply-mode.sh", root.mode, Config.appTheme.gtk[root.mode], Look.iconThemeFor(root.mode)];
            _applyMode.running = true;
        }
    }

    Process {
        id: _applyMode
        property bool pending: false
        stderr: StdioCollector {
            onStreamFinished: if (text.trim())
                console.warn("Theme: apply-mode:", text.trim())
        }
        onExited: if (pending) {
            pending = false;
            _appMode.restart();
        }
    }
}
