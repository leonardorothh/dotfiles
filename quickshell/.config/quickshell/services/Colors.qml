pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Single source of colors for the whole shell.
//
// Two layers (see the rice skill, "Theming pipeline"):
//   - base theme: surfaces, text and semantic colors are fixed;
//   - matugen: only the three accents follow the wallpaper.
// Matugen renders the base + accents into `generatedPath`. If that file is
// missing or broken (e.g. matugen never ran), the static base file is used.
//
// Components must bind to the properties below and never use hex literals,
// so a wallpaper change re-themes everything live.
Singleton {
    id: root

    // Paths live only here: the base file is temporary and will move.
    readonly property string generatedPath: Quickshell.env("HOME") + "/.cache/matugen/colors.json"
    readonly property string basePath: Quickshell.env("HOME") + "/dotfiles/colors.json"

    // Which file the current palette came from: "generated", "base" or "none".
    readonly property string source: _generated !== null ? "generated" : (_base !== null ? "base" : "none")

    property var _generated: null
    property var _base: null
    readonly property var _palette: _generated !== null ? _generated : (_base !== null ? _base : ({}))

    function _pick(group, key) {
        const g = _palette[group];
        return g && g[key] ? g[key] : "transparent";
    }

    function _parse(view) {
        try {
            const data = JSON.parse(view.text());
            return data && data.surfaces && data.text && data.accents ? data : null;
        } catch (e) {
            console.warn("Colors: invalid JSON in", view.path, "-", e);
            return null;
        }
    }

    // Same color with a different alpha, for overlays, hovers and shadows.
    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    // Surfaces (base theme)
    readonly property color background: _pick("surfaces", "background")
    readonly property color surface: _pick("surfaces", "surface")
    readonly property color surfaceContainer: _pick("surfaces", "surface_container")
    readonly property color border: _pick("surfaces", "border_inactive")

    // Text (base theme)
    readonly property color foreground: _pick("text", "foreground")
    readonly property color foregroundMuted: _pick("text", "foreground_muted")
    readonly property color onAccent: _pick("text", "on_accent")

    // Accents (matugen, follow the wallpaper)
    readonly property color primary: _pick("accents", "primary")
    readonly property color secondary: _pick("accents", "secondary")
    readonly property color tertiary: _pick("accents", "tertiary")

    // Semantic (base theme): status, errors, warnings, success
    readonly property color black: _pick("semantic_ansi", "black")
    readonly property color red: _pick("semantic_ansi", "red")
    readonly property color green: _pick("semantic_ansi", "green")
    readonly property color yellow: _pick("semantic_ansi", "yellow")
    readonly property color blue: _pick("semantic_ansi", "blue")
    readonly property color magenta: _pick("semantic_ansi", "magenta")
    readonly property color cyan: _pick("semantic_ansi", "cyan")
    readonly property color white: _pick("semantic_ansi", "white")
    readonly property color brightBlack: _pick("semantic_ansi", "bright_black")
    readonly property color brightRed: _pick("semantic_ansi", "bright_red")
    readonly property color brightGreen: _pick("semantic_ansi", "bright_green")
    readonly property color brightYellow: _pick("semantic_ansi", "bright_yellow")
    readonly property color brightBlue: _pick("semantic_ansi", "bright_blue")
    readonly property color brightMagenta: _pick("semantic_ansi", "bright_magenta")
    readonly property color brightCyan: _pick("semantic_ansi", "bright_cyan")
    readonly property color brightWhite: _pick("semantic_ansi", "bright_white")

    // Files load asynchronously: only report once both have been attempted,
    // and after bindings settle (Qt.callLater), so the log shows real values.
    property bool _generatedTried: false
    property bool _baseTried: false

    function _report() {
        if (!_generatedTried || !_baseTried)
            return;
        if (source === "none")
            console.warn("Colors: no palette loaded from", generatedPath, "or", basePath);
        else
            console.info("Colors: palette from", source, "file, primary", primary);
    }

    FileView {
        id: generatedFile
        path: root.generatedPath
        watchChanges: true
        // Matugen rewrites the file on every wallpaper change.
        onFileChanged: reload()
        onLoaded: {
            root._generated = root._parse(generatedFile);
            root._generatedTried = true;
            Qt.callLater(root._report);
        }
        onLoadFailed: {
            root._generated = null;
            root._generatedTried = true;
            Qt.callLater(root._report);
        }
    }

    FileView {
        id: baseFile
        path: root.basePath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            root._base = root._parse(baseFile);
            root._baseTried = true;
            Qt.callLater(root._report);
        }
        onLoadFailed: {
            root._base = null;
            root._baseTried = true;
            Qt.callLater(root._report);
        }
    }
}
