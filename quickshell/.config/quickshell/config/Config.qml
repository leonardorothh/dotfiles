pragma Singleton

import QtQuick
import Quickshell

// User-tunable behavior (not visuals: those live in Appearance).
Singleton {
    id: root

    // Weather from Open-Meteo (free, no API key). Fixed coordinates, no IP
    // geolocation. Chapeco, SC, Brazil (confirmed with the geocoding API).
    readonly property QtObject weather: QtObject {
        readonly property real latitude: -27.09639
        readonly property real longitude: -52.61833
        readonly property string timezone: "America/Sao_Paulo"
        readonly property int refreshMinutes: 15
        readonly property int retrySeconds: 60
        // Temperature bands (Celsius) for the weather icon shape and color.
        readonly property real coldBelow: 15
        readonly property real hotAbove: 27
    }

    // Dynamic island behavior.
    readonly property QtObject island: QtObject {
        // How long a temporary event stays expanded before going back to the pill.
        readonly property int mediaTimeout: 4000
        readonly property int osdTimeout: 1500
        // Notifications: at most this long (or the app's own shorter timeout).
        readonly property int notificationTimeout: 5000
        readonly property int criticalTimeout: 10000
        // Ignore volume/brightness changes this long after startup or a device
        // change, so the island does not pop up on login.
        readonly property int settleMs: 1500
    }

    // Brightness is polled from sysfs (inotify does not fire on backlight files).
    readonly property QtObject brightness: QtObject {
        readonly property int pollMs: 250
    }

    // Night light (hyprsunset) color temperature in Kelvin.
    readonly property QtObject nightLight: QtObject {
        readonly property int temperature: 4000
    }

    // Wallpaper gallery (control center Wallpaper tab).
    readonly property QtObject wallpaper: QtObject {
        readonly property string directory: Quickshell.env("HOME") + "/Pictures/Wallpapers"
        // matugen needs an explicit index without a terminal; 0 is the most
        // dominant source color.
        readonly property int sourceColorIndex: 0
        // Small JPEG copies for the gallery (made with ImageMagick).
        readonly property string thumbDirectory: Quickshell.env("HOME") + "/.cache/rice/wallpapers"
        readonly property int thumbWidth: 320
    }

    // UI text locale (English, 12-hour clock, as the bar brief asks).
    readonly property var locale: Qt.locale("en_US")
}
