pragma Singleton

import QtQuick
import Quickshell
import qs.config

// Current time and the formatted strings the shell shows.
Singleton {
    id: root

    readonly property date now: clock.date

    function format(fmt) {
        return now.toLocaleString(Config.locale, fmt);
    }

    readonly property string time: format("hh:mm AP")          // 05:57 PM
    readonly property string timeShort: format("h:mm")         // 5:57
    readonly property string ampm: format("AP")                // PM
    readonly property string dateShort: format("ddd d")        // Tue 24
    readonly property string dateLong: format("dddd, MMMM d")  // Tuesday, November 24

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
}
