pragma Singleton

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import qs.config

// Wallpaper gallery and switcher.
// Lists the images in Config.wallpaper.directory and applies one through
// matugen, whose [config.wallpaper] command sets it with awww and whose
// templates re-theme the shell (Colors reloads the generated file live).
// The matugen command comes from Theme (active theme file + mode); a theme
// switch re-renders the current wallpaper.
Singleton {
    id: root

    readonly property alias model: folder
    readonly property int count: folder.count

    // Path awww is showing now ("" until the first query returns).
    property string current: ""
    // Path being applied right now ("" when idle).
    property string applying: ""
    readonly property bool busy: applying !== ""
    // Counts finished thumbnail runs.
    property int thumbRun: 0

    function apply(path) {
        if (busy || !path || path === current)
            return;
        _render(path);
    }

    // Render the templates again for the current wallpaper (theme switch).
    // Deferred while another render runs, so the last choice always wins.
    function rerender() {
        if (busy) {
            _rerenderPending = true;
            return;
        }
        if (!current) {
            console.warn("Wallpaper: no current wallpaper, theme applies on the next change");
            return;
        }
        _render(current);
    }

    property bool _rerenderPending: false

    function _render(path) {
        applying = path;
        matugen.command = Theme.matugenCommand(path, path !== current);
        matugen.running = true;
    }

    Connections {
        target: Theme
        function onSwitched() {
            root.rerender();
        }
    }

    // Apply a random wallpaper other than the current one.
    function random() {
        if (busy || folder.count < 2)
            return;
        let path = current;
        while (path === current)
            path = folder.get(Math.floor(Math.random() * folder.count), "filePath");
        apply(path);
    }

    // Gallery thumbnail for an image; the tab falls back to the original
    // while the thumbnail does not exist yet.
    function thumbnail(path) {
        return "file://" + Config.wallpaper.thumbDirectory + "/" + path.split("/").pop() + ".jpg";
    }

    // Create missing thumbnails (only files newer than their thumbnail).
    function makeThumbnails() {
        if (!thumbs.running)
            thumbs.running = true;
    }

    function refreshCurrent() {
        if (!query.running)
            query.running = true;
    }

    // qs ipc call wallpaper random | set <path> | current
    IpcHandler {
        target: "wallpaper"
        function random(): void {
            root.random();
        }
        function set(path: string): void {
            root.apply(path);
        }
        function current(): string {
            return root.current;
        }
    }

    FolderListModel {
        id: folder
        folder: "file://" + Config.wallpaper.directory
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.PNG", "*.JPG", "*.JPEG", "*.WEBP"]
        showDirs: false
        sortField: FolderListModel.Name
        caseSensitive: false
        onCountChanged: root.makeThumbnails()
    }

    Process {
        id: thumbs
        command: ["sh", "-c", 'src="$1"; dst="$2"; w="$3"; mkdir -p "$dst"; for f in "$src"/*; do [ -f "$f" ] || continue; t="$dst/$(basename "$f").jpg"; [ "$t" -nt "$f" ] || magick "$f[0]" -thumbnail "${w}x" -quality 85 "$t" 2>/dev/null; done', "sh", Config.wallpaper.directory, Config.wallpaper.thumbDirectory, String(Config.wallpaper.thumbWidth)]
        // Bump so cells showing the original retry their thumbnail.
        onExited: root.thumbRun++
    }

    // `awww query` prints "<output>: <WxH>, scale: N, currently displaying: image: <path>".
    Process {
        id: query
        command: ["awww", "query"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.match(/image: (.+)$/m);
                if (m)
                    root.current = m[1].trim();
            }
        }
    }

    Process {
        id: matugen
        stderr: StdioCollector {
            id: matugenErr
        }
        onExited: exitCode => {
            if (exitCode === 0)
                root.current = root.applying;
            else
                console.warn("Wallpaper: matugen exited with", exitCode, "-", matugenErr.text.trim());
            root.applying = "";
            root.refreshCurrent();
            if (root._rerenderPending) {
                root._rerenderPending = false;
                root.rerender();
            }
        }
    }
}
