pragma Singleton

import QtQuick
import Quickshell
import qs.config
import "BarLogic.js" as Logic
import "DateTimeLogic.js" as DT

// Current time and the formatted strings the shell shows.
Singleton {
    id: root

    readonly property date now: clock.date

    // SystemClock only ticks on the minute, and a Date made from its value keeps
    // the old time zone's offset after a change (a Date made by `new Date()`
    // does not). So the strings come from a fresh Date and re-read it whenever
    // Settings re-reads the system state (zone change, time set by hand, NTP).
    // A fresh Date up to a second before the tick is the tick itself; further
    // back it is a clock set backwards, and the fresh one wins.
    function _instant() {
        void DateTime.revision;
        const fresh = new Date();
        return now.getTime() - fresh.getTime() > 0 && now.getTime() - fresh.getTime() < 1000 ? new Date(now.getTime()) : fresh;
    }

    function format(fmt) {
        return _instant().toLocaleString(I18n.locale, fmt);
    }

    // 12 or 24 hours, as set in Settings > Date & Time, for the whole shell.
    readonly property var _formats: Logic.timeFormats(Settings.datetime.clock24h)
    readonly property string time: format(_formats.time)      // 05:57 PM | 17:57
    readonly property string timeShort: Logic.shortTime(_instant(), Settings.datetime.clock24h)
    readonly property string ampm: _formats.ampm ? format(_formats.ampm) : ""
    // The bar pill's date, in the preset chosen under Settings > Date & Time.
    readonly property string dateShort: format(DT.validShortDate(Settings.datetime.shortDate))  // Tue 24
    readonly property string dateLong: format(I18n.tr("dddd, MMMM d"))  // Tuesday, November 24

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
}
