pragma Singleton

import QtQuick
import Quickshell

// Shell-wide design tokens: fonts, sizes, radius, spacing and motion.
// Every component reads these instead of hardcoding values, so the whole
// shell can be retuned from one place.
Singleton {
    id: root

    // Typography. San Francisco for UI text, a separate font for icons
    // (SF has no icon glyphs). If a family is missing, fontconfig falls back
    // to the closest installed font, so the shell still renders.
    readonly property QtObject font: QtObject {
        readonly property string text: "SF Pro Text"      // body and small text
        readonly property string display: "SF Pro Display" // large text, titles
        readonly property string rounded: "SF Pro Rounded" // optional friendly accents
        readonly property string mono: "JetBrainsMono Nerd Font Mono"
        readonly property string icon: "JetBrainsMono Nerd Font"

        readonly property QtObject size: QtObject {
            readonly property int small: 11
            readonly property int normal: 13
            readonly property int large: 15
            readonly property int title: 20
            readonly property int icon: 16
        }

        readonly property QtObject weight: QtObject {
            readonly property int regular: Font.Normal
            readonly property int medium: Font.Medium
            readonly property int semibold: Font.DemiBold
            readonly property int bold: Font.Bold
        }
    }

    // Corner radius scale.
    readonly property QtObject rounding: QtObject {
        readonly property int small: 6
        readonly property int normal: 10
        readonly property int large: 16
        readonly property int full: 999
    }

    // Spacing scale, used for padding, margins and gaps.
    readonly property QtObject spacing: QtObject {
        readonly property int xs: 4
        readonly property int sm: 8
        readonly property int md: 12
        readonly property int lg: 16
        readonly property int xl: 24
    }

    // Motion. Animate state changes with these durations and curve.
    readonly property QtObject anim: QtObject {
        readonly property int fast: 150
        readonly property int normal: 250
        readonly property int slow: 400
        readonly property int curve: Easing.OutCubic
        // Shape morphs (the island) overshoot a little, like a spring.
        readonly property int morphCurve: Easing.OutBack
        readonly property real morphOvershoot: 0.9
    }

    // Dynamic island (bar) geometry. Must fit a 1366x768 screen.
    readonly property QtObject island: QtObject {
        readonly property int gap: 6              // space above the island
        readonly property int pillHeight: 30
        readonly property int pillPadding: 14     // horizontal padding of the pill
        readonly property int eventHeight: 40     // media / OSD events
        readonly property int mediaWidth: 340
        readonly property int osdWidth: 280
        readonly property int expandedWidth: 460   // control center width (General tab)
        readonly property int overviewWidth: 620   // Overview tab is wider: notifications + calendar
        readonly property int maxWidth: 620        // widest state, sizes the window
        readonly property int notificationWidth: 230
        readonly property int notificationHeight: 36
        readonly property int maxHeight: 440       // tallest control center tab, sizes the window
        readonly property int headerHeight: 44     // control center tab icons
        readonly property int footerHeight: 30     // workspace dots
        readonly property int overviewHeight: 112  // top strip: clock, weather, media
        readonly property int overviewListHeight: 220 // notifications + calendar below it
        readonly property int trayHeight: 32      // tray row under the calendar (only with items)
        readonly property int trayIcon: 22
        readonly property int trayMenuWidth: 220
        readonly property int trayMenuRow: 30
        readonly property int wallpaperColumns: 4
        readonly property int wallpaperGridHeight: 268 // about 3 rows of thumbnails, scrolls
        readonly property int expandedRadius: 28
        // Island fill opacity. Below 1 the Hyprland blur behind the layer
        // shows through (layer rule `rice-bar`: blur + ignore_alpha 0.2, so
        // keep this above 0.2).
        readonly property real backgroundOpacity: 0.72
        readonly property int coverSize: 40
        readonly property int clockSize: 36       // big clock in the expanded view
    }

    // Lockscreen: big clock top center, user at the bottom (macOS-like).
    readonly property QtObject lock: QtObject {
        readonly property int clockSize: 112
        readonly property int dateSize: 22
        readonly property int clockTop: 72        // date baseline area from the top
        readonly property int avatarSize: 52
        readonly property int nameSize: 15
        readonly property int bottomMargin: 64    // hint/field baseline from the bottom
        readonly property int fieldWidth: 220
        readonly property int fieldHeight: 32
        readonly property int mediaWidth: 320
        readonly property int mediaHeight: 64
        // Media card after a click: big cover, album, seek bar with times.
        readonly property int mediaExpandedWidth: 440
        readonly property int mediaExpandedCover: 128
        // Volume / brightness pill at the top while locked (island position).
        readonly property int osdTop: 6
        readonly property int edgeMargin: 24      // power buttons
        readonly property int powerButton: 44
        readonly property int powerIcon: 20
        readonly property real blur: 1.0          // MultiEffect blur amount (0..1)
        readonly property int blurMax: 64
        readonly property real dim: 0.28          // black overlay on the wallpaper
        readonly property int hideFieldMs: 15000  // empty field goes back to the hint
        readonly property int shakeDistance: 10
    }

    // Password prompt (an island mode).
    readonly property QtObject auth: QtObject {
        readonly property int width: 420
        readonly property int iconSize: 36
        readonly property int fieldHeight: 36
        readonly property int shakeDistance: 10
    }

    // Launcher (an island mode). Height stays fixed across tabs so the
    // island does not jump while typing or switching tabs.
    readonly property QtObject launcher: QtObject {
        readonly property int width: 560
        readonly property int searchHeight: 52
        readonly property int tabsHeight: 36
        readonly property int listHeight: 316
        readonly property int rowHeight: 50
        readonly property int iconSize: 32
        readonly property int emojiCell: 52
        readonly property int emojiSize: 28
        readonly property string emojiFont: "Noto Color Emoji"
    }
}
