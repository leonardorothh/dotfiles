pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Clipboard history from cliphist (the store runs from Hyprland autostart:
// `wl-paste --watch cliphist store`). Image entries are decoded once into
// Config.launcher.clipboardCache so the launcher can show thumbnails.
Singleton {
    id: root

    // [{ id, line, text, image, width, height, kind }], newest first.
    property var entries: []
    // Bumped after thumbnails are written, so delegates retry their images.
    property int thumbRun: 0

    function refresh() {
        if (!list.running)
            list.running = true;
    }

    function thumbnail(id) {
        return "file://" + Config.launcher.clipboardCache + "/" + id;
    }

    // Put an entry back on the clipboard (cliphist moves it to the top).
    function copy(entry) {
        Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", entry.id]);
    }

    function copyText(text) {
        Quickshell.execDetached(["wl-copy", "--", text]);
    }

    function remove(entry) {
        entries = entries.filter(e => e.id !== entry.id);
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\n" "$1" | cliphist delete', "sh", entry.line]);
    }

    function wipe() {
        entries = [];
        Quickshell.execDetached(["cliphist", "wipe"]);
    }

    function query(text) {
        const q = text.trim().toLowerCase();
        if (q === "")
            return entries;
        return entries.filter(e => !e.image && e.text.toLowerCase().includes(q));
    }

    Process {
        id: list
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                for (const line of text.split("\n")) {
                    const tab = line.indexOf("\t");
                    if (tab < 0)
                        continue;
                    const id = line.slice(0, tab);
                    const body = line.slice(tab + 1);
                    const m = body.match(/^\[\[ binary data .* (png|jpe?g|webp|bmp|gif) (\d+)x(\d+) \]\]$/);
                    out.push({
                        id,
                        line,
                        text: m ? "" : body,
                        image: !!m,
                        width: m ? Number(m[2]) : 0,
                        height: m ? Number(m[3]) : 0,
                        kind: m ? m[1] : "text"
                    });
                }
                root.entries = out;
                root.decodeImages();
            }
        }
    }

    // Decode image entries that have no cached file yet. A run already in
    // progress may predate new entries, so it runs again when it ends.
    property bool decodePending: false
    function decodeImages() {
        const ids = entries.filter(e => e.image).map(e => e.id);
        if (ids.length === 0)
            return;
        if (thumbs.running) {
            decodePending = true;
            return;
        }
        thumbs.command = ["sh", "-c", 'dir="$1"; shift; mkdir -p "$dir"; for id in "$@"; do [ -s "$dir/$id" ] || cliphist decode "$id" > "$dir/$id"; done', "sh", Config.launcher.clipboardCache].concat(ids);
        thumbs.running = true;
    }

    Process {
        id: thumbs
        onExited: {
            root.thumbRun++;
            if (root.decodePending) {
                root.decodePending = false;
                root.decodeImages();
            }
        }
    }
}
