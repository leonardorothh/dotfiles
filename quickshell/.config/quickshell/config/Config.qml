pragma Singleton

import QtQuick
import Quickshell

// User-tunable behavior (not visuals: those live in Appearance).
Singleton {
    id: root

    // Weather from Open-Meteo (free, no API key). The location is a user
    // setting (`Settings.weather`); these are the fetch rules.
    readonly property QtObject weather: QtObject {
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
        // Notifications: the compact "Notification received" event.
        readonly property int notificationTimeout: 2500
        readonly property int criticalTimeout: 6000
        // Resuming a track announces it again only after a pause this long
        // (browsers pause for a moment on every seek or control).
        readonly property int resumeAnnounceMs: 3000
        // Ignore volume/brightness changes this long after startup or a device
        // change, so the island does not pop up on login.
        readonly property int settleMs: 1500
    }

    // System alerts (charger, battery) in the island.
    readonly property QtObject alerts: QtObject {
        // The power source must hold this long before it is announced, so a
        // loose connector does not flood the island.
        readonly property int plugDebounceMs: 1000
        readonly property int chargerMs: 3000
        readonly property int lowMs: 6000
        readonly property int criticalMs: 10000
    }

    // Brightness is polled from sysfs (inotify does not fire on backlight files).
    readonly property QtObject brightness: QtObject {
        readonly property int pollMs: 250
    }

    // Night light (hyprsunset): range of the temperature slider in Kelvin.
    // The chosen value is a user setting (`Settings.displays.nightLightKelvin`).
    readonly property QtObject nightLight: QtObject {
        readonly property int minKelvin: 2500
        readonly property int maxKelvin: 6000
        readonly property int stepKelvin: 250
    }

    // Wallpapers (Wallpaper service and Settings > Wallpaper).
    readonly property QtObject wallpaper: QtObject {
        readonly property string directory: Quickshell.env("HOME") + "/Pictures/Wallpapers"
        // Wallpapers shipped with the rice package (tools/gen-wallpaper.py).
        readonly property string shippedDirectory: Quickshell.env("HOME") + "/.config/rice/wallpapers"
        // matugen needs an explicit index without a terminal; 0 is the most
        // dominant source color.
        readonly property int sourceColorIndex: 0
        // Small JPEG copies for the gallery (made with ImageMagick).
        readonly property string thumbDirectory: Quickshell.env("HOME") + "/.cache/rice/wallpapers"
        readonly property int thumbWidth: 320
    }

    // GTK theme apps use in each mode (scripts/apply-mode.sh). The icon
    // theme is a user setting (Settings.appearance.iconTheme, Look).
    readonly property QtObject appTheme: QtObject {
        readonly property var gtk: ({
                dark: "adw-gtk3-dark",
                light: "adw-gtk3"
            })
    }

    // Focus timer (control center Focus tab).
    readonly property QtObject focus: QtObject {
        // Countdown chips, in minutes.
        readonly property var presets: [15, 25, 50]
        readonly property int defaultMinutes: 25
        readonly property int stepMinutes: 5
        readonly property int maxMinutes: 180
        // Pomodoro: focus / short break / long break (minutes) and the number
        // of focus rounds before the long break.
        readonly property int pomodoroFocus: 25
        readonly property int pomodoroBreak: 5
        readonly property int pomodoroLongBreak: 15
        readonly property int pomodoroRounds: 4
    }

    // Settings > System > Updates: terminal the update runs in, and how long a
    // check may take before it counts as failed.
    readonly property QtObject updates: QtObject {
        readonly property string terminal: "kitty"
        readonly property int timeoutS: 60
    }

    // Power tab: seconds a confirmation stays armed before it cancels.
    readonly property QtObject power: QtObject {
        readonly property int confirmSeconds: 5
    }

    // Launcher (island mode, SUPER+R).
    readonly property QtObject launcher: QtObject {
        // App launch counts, used to rank the Apps tab.
        readonly property string usageFile: Quickshell.env("HOME") + "/.cache/rice/launcher-usage.json"
        // Emoji names and order (package `unicode-emoji`).
        readonly property string emojiFile: "/usr/share/unicode/emoji/emoji-test.txt"
        // Decoded clipboard images for thumbnails.
        readonly property string clipboardCache: Quickshell.env("HOME") + "/.cache/rice/clipboard"
        readonly property int emojiColumns: 10
    }

    // Password prompts (polkit agent + sudo askpass) in the island.
    readonly property QtObject auth: QtObject {
        // After a sudo password is sent, keep the prompt this long: sudo asks
        // again within it when the password was wrong.
        readonly property int retryWindowMs: 600
    }

    // UI text locale (English, 12-hour clock, as the bar brief asks).
    readonly property var locale: Qt.locale("en_US")
}
