pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "DateTimeLogic.js" as Logic

// Clocks of other places (Settings > Date & Time, shown in the dashboard).
// The QML engine knows no time zones: `date` gives each zone's offset from
// UTC, read again every hour for daylight saving changes.
Singleton {
    id: root

    readonly property var zones: Settings.datetime.worldClocks ?? []
    property var _offsets: ({})

    // [{zone, city, time, day}] in the order of the list.
    readonly property var entries: {
        const now = Time.now;
        const format = Settings.datetime.clock24h ? "HH:mm" : "h:mm AP";
        return zones.filter(z => _offsets[z] !== undefined).map(z => {
            const there = Logic.shifted(now, _offsets[z]);
            const day = Logic.dayShift(now, there);
            return {
                zone: z,
                city: Logic.cityName(z),
                time: Qt.formatTime(there, format),
                day: day
            };
        });
    }

    function add(zone) {
        if (zone && !zones.includes(zone))
            Settings.datetime.worldClocks = zones.concat([zone]);
    }
    function remove(zone) {
        Settings.datetime.worldClocks = zones.filter(z => z !== zone);
    }

    function read() {
        if (zones.length > 0 && !reader.running)
            reader.running = true;
    }
    onZonesChanged: read()

    Timer {
        interval: 3600000
        running: root.zones.length > 0
        repeat: true
        onTriggered: root.read()
    }

    Process {
        id: reader
        command: ["sh", "-c", 'for z in "$@"; do [ -f "/usr/share/zoneinfo/$z" ] && printf "%s %s\\n" "$z" "$(TZ="$z" date +%z)"; done', "sh"].concat(root.zones)
        stdout: StdioCollector {
            onStreamFinished: {
                const offsets = {};
                for (const line of text.split("\n")) {
                    const [zone, offset] = line.split(" ");
                    const minutes = Logic.offsetMinutes(offset);
                    if (zone && minutes !== null)
                        offsets[zone] = minutes;
                }
                root._offsets = offsets;
            }
        }
        // A zone added while it ran.
        onExited: if (root.zones.some(z => root._offsets[z] === undefined))
            again.restart()
    }
    Timer {
        id: again
        interval: 200
        onTriggered: root.read()
    }
}
