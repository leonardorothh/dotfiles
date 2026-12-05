pragma Singleton

import QtQuick
import Quickshell
import qs.config
import "BarLogic.js" as Logic

// Current time and the formatted strings the shell shows.
Singleton {
    id: root

    readonly property date now: clock.date

    function format(fmt) {
        return now.toLocaleString(Config.locale, fmt);
    }

    // 12 or 24 hours, as set in Settings > Bar & Dock, for the whole shell.
    readonly property var _formats: Logic.timeFormats(BarSettings.clock24h)
    readonly property string time: format(_formats.time)      // 05:57 PM | 17:57
    readonly property string timeShort: Logic.shortTime(now, BarSettings.clock24h)
    readonly property string ampm: _formats.ampm ? format(_formats.ampm) : ""
    readonly property string dateShort: format("ddd d")        // Tue 24
    readonly property string dateLong: format("dddd, MMMM d")  // Tuesday, November 24

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
}
