pragma Singleton

import QtQuick
import Quickshell
import qs.services

// Shell-wide design tokens: fonts, sizes, radius, spacing and motion.
// Every component reads these instead of hardcoding values, so the whole
// shell can be retuned from one place.
Singleton {
    id: root

    // Scaled size: every px token goes through this (Look.scale, the
    // "Interface scale" setting). Literal sizes inside components do not.
    function s(px) {
        return Math.round(px * Look.scale);
    }

    // Typography. Inter for UI text (Inter Display for large text), a
    // separate font for icons (Inter has no icon glyphs). If a family is missing, fontconfig falls back
    // to the closest installed font, so the shell still renders. Families,
    // body size and weight are user settings (Look).
    readonly property QtObject font: QtObject {
        readonly property string text: Look.fontText          // body and small text
        readonly property string display: Look.fontDisplay    // large text, titles
        readonly property string mono: "JetBrainsMono Nerd Font Mono"
        // Propo: advance = glyph width, so wide glyphs (wifi) center. The
        // plain variant keeps a 600 advance and draws them off to the right.
        readonly property string icon: "JetBrainsMono Nerd Font Propo"

        // Scale derived from the body size (13 by default).
        readonly property QtObject size: QtObject {
            readonly property int small: root.s(Look.fontSize - 2)
            readonly property int normal: root.s(Look.fontSize)
            readonly property int large: root.s(Look.fontSize + 2)
            readonly property int title: root.s(Look.fontSize + 7)
            readonly property int icon: root.s(Look.fontSize + 3)
        }

        readonly property QtObject weight: QtObject {
            readonly property int regular: Font.Normal
            readonly property int medium: Font.Medium
            readonly property int semibold: Font.DemiBold
            readonly property int bold: Font.Bold
            // Default weight of body text (StyledText).
            readonly property int body: ({
                    regular: Font.Normal,
                    medium: Font.Medium,
                    semibold: Font.DemiBold
                })[Look.fontWeight] ?? Font.Medium
        }
    }

    // Corner radius scale, from the base radius setting (10 by default).
    readonly property QtObject rounding: QtObject {
        readonly property int small: root.s(Look.radius * 0.6)
        readonly property int normal: root.s(Look.radius)
        readonly property int large: root.s(Look.radius * 1.6)
        readonly property int full: 999
    }

    // Spacing scale, used for padding, margins and gaps.
    readonly property QtObject spacing: QtObject {
        readonly property int xs: root.s(4)
        readonly property int sm: root.s(8)
        readonly property int md: root.s(12)
        readonly property int lg: root.s(16)
        readonly property int xl: root.s(24)
    }

    // Motion. Animate state changes with these durations and curve.
    // Durations divide by the speed setting; animations off or game mode makes
    // them 0.
    readonly property real _animFactor: Look.animations && !GameMode.enabled ? 1 / Math.max(0.1, Look.animationSpeed) : 0
    readonly property QtObject anim: QtObject {
        readonly property int fast: Math.round(150 * root._animFactor)
        readonly property int normal: Math.round(250 * root._animFactor)
        readonly property int slow: Math.round(400 * root._animFactor)
        readonly property int curve: Easing.OutCubic
        // Shape morphs (the island) overshoot a little, like a spring.
        readonly property int morphCurve: Easing.OutBack
        readonly property real morphOvershoot: 0.9
    }

    // Dynamic island (bar) geometry. Must fit a 1366x768 screen.
    readonly property QtObject island: QtObject {
        // Space above the island; none for a notch.
        readonly property int gap: BarSettings.notch ? 0 : root.s(BarSettings.topGap)
        readonly property int earSize: root.s(12)         // notch top corners
        // Fill opacity of the bar shapes. Without its own value a notch is
        // opaque and the pill follows the panels. Game mode turns blur off,
        // so the notch goes opaque with it.
        readonly property real barOpacity: BarSettings.notch && GameMode.enabled ? 1
            : BarSettings.customOpacity ? BarSettings.opacity : (BarSettings.notch ? 1 : Look.opacity)
        readonly property int pillHeight: root.s(BarSettings.height)
        readonly property int pillPadding: root.s(BarSettings.padding) // horizontal padding of the pill
        readonly property real digitPop: 1.3              // clock digit that just changed
        readonly property int eventHeight: Math.max(root.s(40), pillHeight) // media / OSD events
        readonly property int mediaWidth: root.s(340)
        readonly property int osdWidth: root.s(280)
        readonly property int expandedWidth: root.s(460)   // control center width (General tab)
        readonly property int overviewWidth: root.s(620)   // Overview tab is wider: notifications + calendar
        readonly property int maxWidth: root.s(620)        // widest state, sizes the window
        readonly property int notificationWidth: root.s(230)
        readonly property int notificationHeight: Math.max(root.s(36), pillHeight)
        readonly property int countdownWidth: root.s(80)   // bar of an idle countdown alert
        // Picture beside the real name on the Overview tab; follows the text.
        readonly property int profileSize: root.font.size.normal * 2
        // Tallest control center tab, sizes the window.
        readonly property int maxHeight: root.s(440) + profileSize + root.spacing.sm
        readonly property int headerHeight: root.s(44)     // control center tab icons
        readonly property int footerHeight: root.s(30)     // workspace dots
        readonly property int overviewHeight: root.s(112)  // top strip: clock, weather, media
        readonly property int overviewListHeight: root.s(220) // notifications + calendar below it
        readonly property int trayHeight: root.s(32)      // tray row under the calendar (only with items)
        readonly property int trayIcon: root.s(22)
        // Veil (foreground alpha) behind the tray icons: faint on dark themes,
        // dark on light ones, so the light-colored icons read on both.
        readonly property real trayCapsule: Theme.dark ? 0.07 : 0.75
        readonly property int trayMenuWidth: root.s(220)
        readonly property int trayMenuRow: root.s(30)
        readonly property int systemRing: root.s(76)      // System tab usage rings
        readonly property int systemRingWidth: root.s(6)
        readonly property int expandedRadius: root.s(Look.radius * 2.8)
        // Island fill opacity. Below 1 the Hyprland blur behind the layer
        // shows through (layer rule `rice-bar`: blur + ignore_alpha 0.2, so
        // keep this above 0.2).
        readonly property real backgroundOpacity: Look.opacity
        readonly property int coverSize: root.s(40)
        readonly property int clockSize: root.s(36)       // big clock in the expanded view
    }

    // Dock (modules/dock/). The icon size and the zoom are user settings
    // (DockSettings).
    readonly property QtObject dock: QtObject {
        // Fill opacity of the dock's background (label and menu follow the
        // panel opacity, so they stay readable).
        readonly property real opacity: DockSettings.customOpacity ? DockSettings.opacity : Look.opacity
        readonly property int margin: root.s(6)           // icons and menu from the window ends
        readonly property int padding: root.s(8)          // around the icons; holds the dots
        readonly property int spacing: root.s(8)
        readonly property int dot: root.s(4)
        readonly property int labelHeight: root.s(26)
        readonly property int labelWidth: root.s(220)     // longest app name
        readonly property int menuWidth: root.s(180)
        readonly property int menuRow: root.s(30)
        readonly property int headroom: root.s(130)       // room above the zoomed icons for the menu
        readonly property int revealStrip: 2              // hot edge of the hidden dock
        readonly property int revealDelayMs: 120
        readonly property int hideDelayMs: 400
    }

    // Lockscreen: big clock top center, user at the bottom (macOS-like).
    readonly property QtObject lock: QtObject {
        readonly property int clockSize: root.s(112)
        readonly property int dateSize: root.s(22)
        readonly property int clockTop: root.s(72)        // date baseline area from the top
        readonly property int avatarSize: root.s(52)
        readonly property int nameSize: root.s(15)
        readonly property int bottomMargin: root.s(64)    // hint baseline from the bottom
        readonly property int fieldWidth: root.s(220)
        readonly property int fieldHeight: root.s(32)
        readonly property int mediaWidth: root.s(320)
        readonly property int mediaHeight: root.s(64)
        // Media card after a click: big cover, album, seek bar with times.
        readonly property int mediaExpandedWidth: root.s(440)
        readonly property int mediaExpandedCover: root.s(128)
        // Island at the top: gap above it, picture in the pill, password card.
        readonly property int islandTop: root.s(6)
        readonly property int pillAvatar: root.s(22)
        readonly property int pillWidth: root.s(300)     // narrowest the island gets
        readonly property int cardWidth: root.s(420)
        readonly property int cardAvatar: root.s(64)
        readonly property int cardPad: root.s(16)
        readonly property int edgeMargin: root.s(24)      // power buttons
        readonly property int powerButton: root.s(44)
        readonly property int powerIcon: root.s(20)
        readonly property real blur: 1.0          // MultiEffect blur amount (0..1)
        readonly property int blurMax: 64
        readonly property real dim: 0.28          // black overlay on the wallpaper
        readonly property real lightCard: 0.82    // card and button fill in light themes
        readonly property int hideFieldMs: 15000  // an empty field closes the password card
        readonly property int backgroundWaitMs: 1500  // longest the fade-in waits for the wallpaper
        readonly property int shakeDistance: root.s(10)
    }

    // Settings > User: sizes follow the settings rows and the text.
    readonly property QtObject user: QtObject {
        readonly property int pictureSize: root.settings.rowHeight * 2
        readonly property real fieldShare: 0.34   // text field width / row width
    }

    // Password prompt (an island mode).
    readonly property QtObject auth: QtObject {
        readonly property int width: root.s(420)
        readonly property int iconSize: root.s(36)
        readonly property int fieldHeight: root.s(36)
        readonly property int shakeDistance: root.s(10)
    }

    // Projection popup and display confirm (island modes).
    readonly property QtObject displays: QtObject {
        readonly property int tile: root.s(96)
        readonly property int tileIcon: root.s(30)
        // Size of the screen name shown by Identify.
        readonly property int identifySize: root.s(72)
    }

    // Settings window (a floating window; the Hyprland window rule
    // `atol-settings` floats and centers it at this size).
    readonly property QtObject settings: QtObject {
        readonly property int width: 900
        readonly property int height: 600
        readonly property int sidebarWidth: root.s(220)
        readonly property int sidebarRow: root.s(36)
        readonly property int headerHeight: root.s(52)
        readonly property int contentMaxWidth: root.s(620) // cards stay readable on wide windows
        readonly property int rowHeight: root.s(44)
        readonly property int cardRadius: root.s(Look.radius + 2)
        // Window fill opacity; the Hyprland blur behind it shows through.
        readonly property real backgroundOpacity: Math.min(1, Look.opacity + 0.1)
        readonly property int themeColumns: 3
        readonly property int themeCardHeight: root.s(92)
        readonly property int previewHeight: root.s(168)
    }

    // Launcher (an island mode). Height stays fixed across tabs so the
    // island does not jump while typing or switching tabs.
    readonly property QtObject launcher: QtObject {
        readonly property int width: root.s(560)
        readonly property int searchHeight: root.s(52)
        readonly property int tabsHeight: root.s(36)
        readonly property int listHeight: root.s(316)
        readonly property int rowHeight: root.s(50)
        readonly property int iconSize: root.s(32)
        readonly property int emojiCell: root.s(52)
        readonly property int emojiSize: root.s(28)
        readonly property string emojiFont: "Noto Color Emoji"
    }

    // Theme and wallpaper switcher (modules/switcher). The width is the
    // island's widest state, so the bar window does not grow.
    readonly property QtObject switcher: QtObject {
        readonly property int width: root.island.maxWidth
        readonly property int tabsHeight: root.s(32)
        readonly property int itemWidth: root.s(260)
        readonly property int itemHeight: root.s(160)
        readonly property real sideScale: 0.6             // items beside the selected one
        readonly property int captionHeight: root.s(22)
        readonly property int chipHeight: root.s(24)
        readonly property int hintHeight: root.s(18)
    }
}
