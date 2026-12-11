pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "AppsLogic.js" as Logic

// Desktop applications for the launcher: fuzzy search weighted by how often
// each app was launched. Usage counts live in Config.launcher.usageFile.
Singleton {
    id: root

    // Visible desktop entries, alphabetical.
    readonly property var entries: DesktopEntries.applications.values.filter(e => !e.noDisplay).sort((a, b) => a.name.localeCompare(b.name))

    // { "<desktop id>": launches }
    property var usage: ({})

    function launch(entry) {
        const u = Object.assign({}, usage);
        u[entry.id] = (u[entry.id] ?? 0) + 1;
        usage = u;
        usageFile.setText(JSON.stringify(u));
        // Not entry.execute(): the shell's own environment keeps the cursor it
        // started with, so a later change has to be passed on. execute() would
        // also ignore Terminal=true.
        Quickshell.execDetached({
            command: Logic.launchCommand(entry.command, entry.runInTerminal, Settings.apps.terminal),
            workingDirectory: entry.workingDirectory,
            environment: Look.cursorEnvironment
        });
    }

    // Match score of `query` (lowercase) in `text`, or -1 when it does not
    // match. Exact > prefix > word prefix > substring > in-order letters.
    function matchScore(query, text) {
        if (!text)
            return -1;
        const s = text.toLowerCase();
        if (s === query)
            return 1000;
        if (s.startsWith(query))
            return 800;
        const idx = s.indexOf(query);
        if (idx > 0 && /[\s\-_.]/.test(s[idx - 1]))
            return 600;
        if (idx >= 0)
            return 400 - Math.min(idx, 100);
        // Subsequence: every letter in order; fewer gaps score higher.
        let j = 0, gaps = 0, last = -1;
        for (let i = 0; i < s.length && j < query.length; i++) {
            if (s[i] === query[j]) {
                if (last >= 0)
                    gaps += i - last - 1;
                last = i;
                j++;
            }
        }
        return j === query.length ? Math.max(1, 200 - gaps * 5) : -1;
    }

    function usageBonus(entry) {
        return Math.min(usage[entry.id] ?? 0, 50) * 4;
    }

    function query(text) {
        const q = text.trim().toLowerCase();
        if (q === "")
            return entries.slice().sort((a, b) => usageBonus(b) - usageBonus(a) || a.name.localeCompare(b.name));
        const scored = [];
        for (const e of entries) {
            const name = matchScore(q, e.name);
            // Secondary fields count for less than the name.
            const extra = Math.max(matchScore(q, e.genericName), matchScore(q, e.comment), ...(e.keywords ?? []).map(k => matchScore(q, k))) * 0.5;
            const best = Math.max(name, extra);
            if (best > 0)
                scored.push({
                    e,
                    s: best + usageBonus(e)
                });
        }
        return scored.sort((a, b) => b.s - a.s || a.e.name.localeCompare(b.e.name)).map(x => x.e);
    }

    FileView {
        id: usageFile
        path: Config.launcher.usageFile
        printErrors: false
        onLoaded: {
            try {
                root.usage = JSON.parse(text());
            } catch (e) {
                root.usage = {};
            }
        }
    }
}
