pragma Singleton

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import qs.config

// Wallpaper gallery and switcher.
// Lists the images in Config.wallpaper.directory, sets the image with awww
// (resize, transition and outputs from Settings.wallpaper) and, when the
// output that drives the colors changed, renders the matugen templates
// (Colors reloads the generated file live). The matugen command comes from
// Theme (active theme file + mode); a theme switch re-renders the current
// wallpaper.
Singleton {
    id: root

    readonly property alias model: folder
    readonly property int count: folder.count

    // Path awww is showing on the color source output ("" until the first
    // query returns).
    property string current: ""
    // Path being applied right now ("" when idle).
    property string applying: ""
    readonly property bool busy: applying !== ""
    // Counts finished thumbnail runs.
    property int thumbRun: 0

    // Outputs known to awww: [{name, width, height, image}].
    property var outputs: []
    // Copy image files into the wallpaper folder (existing names are kept);
    // the folder model picks them up and thumbnails follow.
    function addImages(paths) {
        if (paths.length === 0)
            return;
        copier.command = ["cp", "-n", "--"].concat(paths, [Config.wallpaper.directory + "/"]);
        copier.running = true;
    }

    // Output whose wallpaper drives the accents: the saved one when it still
    // exists, else the first output.
    readonly property string colorSource: {
        const want = Settings.wallpaper.colorSource;
        if (outputs.some(o => o.name === want))
            return want;
        return outputs.length > 0 ? outputs[0].name : "";
    }

    // Set `path` on `output` ("" = every output when mirrored, otherwise the
    // color source). Skipped when the target already shows it.
    function apply(path, output = "") {
        if (busy || !path)
            return;
        const targets = _targets(output);
        if (targets.length === 0 ? path === current : targets.every(n => _imageOf(n) === path))
            return;
        _start(path, targets, false);
    }

    // Give a screen that just appeared its image (its saved one, or the
    // current one), without touching the colors (services/Displays.qml).
    function fillOutput(name) {
        if (!current || !name)
            return;
        let map = {};
        try {
            map = JSON.parse(Settings.wallpaper.perOutput);
        } catch (e) {}
        const image = Settings.wallpaper.mirror ? current : (map[name] || current);
        filler.command = awwwCommand(image, [name]);
        filler.running = true;
    }

    Process {
        id: filler
        onExited: root.refreshCurrent()
    }

    // Apply the current image again (resize mode or filter changed).
    function reapply() {
        if (busy || !current)
            return;
        _start(current, [], false);
    }

    // Show `path` with the current transition on every output, without
    // touching the colors (the "Test" button).
    // awww skips the transition when the screen already shows the image, so
    // the screen goes black first (instantly), then the image comes in.
    function preview(path) {
        if (busy || !path)
            return;
        applying = path;
        blank.running = true;
    }

    // Render the templates again for the current wallpaper (theme switch).
    // Deferred while another render runs, so the last choice always wins.
    function rerender() {
        if (busy) {
            _rerenderPending = true;
            return;
        }
        if (Quickshell.env("ATOL_GREETER") === "1")
            return;
        if (!current) {
            console.warn("Wallpaper: no current wallpaper, theme applies on the next change");
            return;
        }
        applying = current;
        _runMatugen(current);
    }

    property bool _rerenderPending: false

    // The matugen outputs are not versioned: on a fresh install none exists,
    // so render once when the shell starts and any of them is missing.
    property bool _queried: false
    // The login screen draws its own copy: never seed or render there.
    readonly property bool _readyToCheck: _queried && Settings.loaded && Quickshell.env("ATOL_GREETER") !== "1"
    on_ReadyToCheckChanged: if (_readyToCheck) {
        if (!current && Settings.wallpaper.defaultImage)
            seeder.running = true;
        else
            outputsCheck.running = true;
    }

    // Fresh install (awww shows no image yet): copy the shipped wallpapers
    // into the gallery, keeping files already there, then apply the default
    // one for the theme's mode. Applying renders the theme files too.
    Process {
        id: seeder
        command: ["sh", "-c", 'mkdir -p "$2" && cp -n -- "$1"/*.jpg "$2"/', "sh", Config.wallpaper.shippedDirectory, Config.wallpaper.directory]
        onExited: code => {
            if (code !== 0)
                console.warn("Wallpaper: copying the shipped wallpapers exited with", code);
            root.makeThumbnails();
            const name = Settings.wallpaper.defaultImage + "-" + Theme.mode + ".jpg";
            const copied = Config.wallpaper.directory + "/" + name;
            root.apply(code === 0 ? copied : Config.wallpaper.shippedDirectory + "/" + name);
        }
    }

    Process {
        id: outputsCheck
        command: ["sh", "-c", 'sed -n \'s|^output_path = "~/\\(.*\\)"$|\\1|p\' "$HOME/.config/matugen/config.toml" | while read -r f; do [ -s "$HOME/$f" ] || exit 1; done']
        onExited: code => {
            if (code === 0 || root.busy)
                return;
            console.info("Wallpaper: generated theme files missing, rendering");
            root.applying = root.current || Theme.path;
            root._path = root.current;
            root._runMatugen(root.current);
        }
    }
    property string _path: ""
    property bool _colors: false

    function _imageOf(name) {
        return outputs.find(o => o.name === name)?.image ?? "";
    }

    // Output names to target; [] means every output.
    function _targets(output) {
        if (Settings.wallpaper.mirror)
            return [];
        return [output || colorSource];
    }

    // awww command line. Argument list, never a shell string: paths may hold
    // spaces or quotes.
    function awwwCommand(path, targets) {
        const w = Settings.wallpaper;
        const cmd = ["awww", "img", path, "--resize", w.resize, "--fill-color", w.fillColor + "ff", "--filter", w.filter, "--transition-type", w.transitionType, "--transition-duration", String(w.transitionDuration), "--transition-fps", String(w.transitionFps)];
        if (w.resize === "crop")
            cmd.push("--crop-gravity", w.cropGravity);
        if (targets.length > 0)
            cmd.push("--outputs", targets.join(","));
        return cmd;
    }

    function _start(path, targets, testOnly) {
        // The user's own hooks (~/.config/atol/hooks).
        if (!testOnly)
            Quickshell.execDetached(["bash", Quickshell.shellDir + "/scripts/hook.sh", "wallpaper-set", path]);
        applying = path;
        _path = path;
        _colors = !testOnly && (targets.length === 0 || targets.includes(colorSource));
        if (!Settings.wallpaper.mirror && !testOnly) {
            let map = {};
            try {
                map = JSON.parse(Settings.wallpaper.perOutput);
            } catch (e) {}
            for (const n of targets)
                map[n] = path;
            Settings.wallpaper.perOutput = JSON.stringify(map);
        }
        setter.command = awwwCommand(path, targets);
        setter.running = true;
    }

    function _runMatugen(path) {
        matugen.command = Theme.matugenCommand(path);
        matugen.running = true;
    }

    function _finish(ok) {
        if (ok)
            current = _path;
        applying = "";
        refreshCurrent();
        if (_rerenderPending) {
            _rerenderPending = false;
            rerender();
        }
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

    // qs ipc call wallpaper random | set <path> | current | outputs | reapply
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
        function preview(): void {
            root.preview(root.current);
        }
        function reapply(): void {
            root.reapply();
        }
        function outputs(): string {
            return JSON.stringify(root.outputs);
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

    // `awww query` prints one line per output:
    // "<output>: <WxH>, scale: N, currently displaying: image: <path>".
    Process {
        id: query
        command: ["awww", "query"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const list = [];
                for (const line of text.split("\n")) {
                    const m = line.match(/^:?\s*([^:\s]+): (\d+)x(\d+).*displaying: (?:image: (.+)|color: (.+))$/);
                    if (m)
                        list.push({
                            name: m[1],
                            width: parseInt(m[2]),
                            height: parseInt(m[3]),
                            image: (m[4] ?? "").trim()
                        });
                }
                root.outputs = list;
                const img = root._imageOf(root.colorSource);
                if (img)
                    root.current = img;
                root._queried = true;
            }
        }
    }

    Process {
        id: blank
        command: ["awww", "img", "0x000000", "--transition-type", "none"]
        onExited: code => {
            if (code === 0) {
                root.applying = "";
                root._start(root.current, [], true);
            } else {
                console.warn("Wallpaper: awww exited with", code);
                root.applying = "";
            }
        }
    }

    Process {
        id: copier
        onExited: code => {
            if (code !== 0)
                console.warn("Wallpaper: cp exited with", code);
            root.makeThumbnails();
        }
    }

    // Sets the image; matugen follows when the color source changed.
    Process {
        id: setter
        stderr: StdioCollector {
            id: setterErr
        }
        onExited: code => {
            if (code !== 0) {
                console.warn("Wallpaper: awww exited with", code, "-", setterErr.text.trim());
                root._finish(false);
            } else if (root._colors) {
                root._runMatugen(root._path);
            } else {
                root._finish(true);
            }
        }
    }

    Process {
        id: matugen
        stderr: StdioCollector {
            id: matugenErr
        }
        onExited: exitCode => {
            if (exitCode !== 0)
                console.warn("Wallpaper: matugen exited with", exitCode, "-", matugenErr.text.trim());
            root._finish(exitCode === 0);
        }
    }
}
