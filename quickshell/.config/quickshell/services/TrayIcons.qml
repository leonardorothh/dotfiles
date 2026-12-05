pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "TrayLogic.js" as Logic

// Light-colored versions of themed tray icons: the tray sits on a dark
// capsule in both modes, while the shell's own icon theme is whichever was
// set when it started. Icons are looked up once per name and icon theme;
// source() gives the app's own icon until (or unless) one is found.
Singleton {
    id: root

    // "theme/name" -> file URL, or "" when the theme has none.
    property var _found: ({})
    property var _queue: []

    function source(icon) {
        const name = Logic.iconName(icon);
        if (name === "")
            return icon;
        const key = Look.iconTheme + "/" + name;
        const hit = _found[key];
        if (hit === undefined)
            Qt.callLater(root._request, key, Look.iconTheme, name);
        return hit ? hit : icon;
    }

    function _request(key, theme, name) {
        if (_found[key] !== undefined || _queue.some(q => q.key === key))
            return;
        _queue = _queue.concat([{
                    key: key,
                    theme: theme,
                    name: name
                }]);
        _next();
    }

    function _next() {
        if (find.running || _queue.length === 0)
            return;
        const dirs = Logic.themeNames(_queue[0].theme).map(t => "/usr/share/icons/" + t);
        // First theme with the icon wins; the 22 px panel drawing first.
        find.command = ["sh", "-c", 'n=$1; shift; for d; do for s in 22x22 24x24 16x16 symbolic scalable; do for f in "$d/$s"/panel/"$n".svg "$d/$s"/status/"$n".svg; do [ -e "$f" ] && { printf %s "$f"; exit 0; }; done; done; done', "sh", _queue[0].name].concat(dirs);
        find.running = true;
    }

    Process {
        id: find
        stdout: StdioCollector {
            id: out
        }
        onExited: {
            const done = root._queue[0];
            const found = Object.assign({}, root._found);
            found[done.key] = out.text === "" ? "" : "file://" + out.text;
            root._found = found;
            root._queue = root._queue.slice(1);
            Qt.callLater(root._next);
        }
    }
}
