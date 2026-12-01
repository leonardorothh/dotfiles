pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Emoji list for the launcher, parsed from the Unicode emoji-test.txt file
// (package `unicode-emoji`). Only fully-qualified emoji without skin tone
// variants, in CLDR order.
Singleton {
    id: root

    // [{ char, name, group }]
    property var all: []

    function query(text) {
        const words = text.trim().toLowerCase().split(/\s+/).filter(w => w !== "");
        if (words.length === 0)
            return all;
        const hits = all.filter(e => words.every(w => e.name.includes(w)));
        // Names that start with the first word come first.
        return hits.filter(e => e.name.startsWith(words[0])).concat(hits.filter(e => !e.name.startsWith(words[0])));
    }

    FileView {
        path: Config.launcher.emojiFile
        onLoaded: {
            const out = [];
            let group = "";
            for (const line of text().split("\n")) {
                if (line.startsWith("# group: ")) {
                    group = line.slice(9);
                    continue;
                }
                const m = line.match(/; fully-qualified\s+# (\S+) E[\d.]+ (.+)$/);
                if (!m || m[2].includes("skin tone") || group === "Component")
                    continue;
                out.push({
                    char: m[1],
                    name: m[2],
                    group
                });
            }
            root.all = out;
        }
    }
}
