pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "UserLogic.js" as UserLogic

// User preferences edited from the Settings window, one JSON file per
// domain. Every domain has two layers:
//   ~/.config/rice/defaults/<domain>.json  versioned defaults (stow package rice)
//   ~/.config/rice/settings/<domain>.json  the user's changes, sparse
//                                          (outside the repo)
// The keys below are typed but hold no values: see services/SettingsDomain.qml.
// Edits to either file apply live; QML that assigns a property (e.g.
// `Settings.idle.lockMinutes = 10`) writes only what differs from the
// default. Hyprland merges the same layers through hypr lua/lib/settings.lua.
//
// Before the files load, the old single ~/.config/rice/settings.json is
// split into the folder and renamed to settings.json.migrated
// (scripts/migrate-settings.py), then the pending migrations of
// ~/.config/rice/migrations run (scripts/run-migrations.sh).
//
// Static behavior and design tokens stay in `config/Config.qml` and
// `config/Appearance.qml`: put a value here only if the user should be able
// to change it from the UI.
Singleton {
    id: root

    readonly property string dir: Quickshell.env("HOME") + "/.config/rice/settings"
    readonly property string legacyPath: Quickshell.env("HOME") + "/.config/rice/settings.json"

    readonly property alias profile: profileFile
    readonly property alias weather: weatherFile
    readonly property alias idle: idleFile
    readonly property alias theme: themeFile
    readonly property alias appearance: appearanceFile
    readonly property alias wallpaper: wallpaperFile
    readonly property alias power: powerFile
    readonly property alias network: networkFile
    readonly property alias shortcuts: shortcutsFile
    readonly property alias notifications: notificationsFile
    readonly property alias bar: barFile
    readonly property alias dock: dockFile
    readonly property alias displays: displaysFile
    readonly property alias datetime: datetimeFile
    readonly property alias language: languageFile
    readonly property alias apps: appsFile

    // Keyboard, pointer and touchpad (Settings > Keyboard & Mouse), sparse:
    // only keys the user changed; a missing key keeps
    // ~/.config/rice/defaults/input.json. Keys: layouts [{layout, variant}],
    // switchKeys, capsLock, repeatDelay, repeatRate, numlock, sensitivity,
    // accelProfile, scrollFactor, naturalScroll, leftHanded, followMouse,
    // touchpad {naturalScroll, tapToClick, disableWhileTyping, clickMethod,
    // swipeWorkspaces}. Edited through services/Input.qml, applied by
    // Hyprland at start (hypr lua/lib/input.lua). Plain JSON (no adapter):
    // the file holds just this object.
    property var input: ({})

    // Windows (Settings > Windows), sparse like `input`: Hyprland's own
    // option tree (general, decoration, dwindle, master, scrolling, misc,
    // cursor, animations) over ~/.config/rice/defaults/hyprland.json, plus
    // animations.speed. Edited through services/WindowSettings.qml, applied
    // by Hyprland at start (hypr lua/lib/settings.lua).
    property var hyprland: ({})
    onHyprlandChanged: hyprlandFile.write(hyprland)

    // Capture tool (screenshots and recording), sparse over
    // ~/.config/rice/defaults/capture.json. Read through services/Capture.qml.
    property var capture: ({})
    onCaptureChanged: captureFile.write(capture)

    // Display name and avatar shown on the lockscreen, with fallbacks.
    readonly property string userName: Quickshell.env("USER") ?? ""
    // The system real name (/etc/passwd) unless the shell has its own.
    readonly property string displayName: profile.name || _realName || userName
    property string _realName: ""
    // An empty avatar falls back to ~/.face (the freedesktop convention),
    // then to "" (the Avatar component shows the Atol mark).
    readonly property string avatarPath: profile.avatar || (_hasFace ? faceFile.path : "")
    property bool _hasFace: false

    // True once every domain file has been read (or created with the
    // defaults).
    readonly property bool loaded: _dir !== "" && profileFile.done && weatherFile.done && idleFile.done && themeFile.done && appearanceFile.done && wallpaperFile.done && powerFile.done && networkFile.done && shortcutsFile.done && notificationsFile.done && barFile.done && dockFile.done && displaysFile.done && datetimeFile.done && languageFile.done && appsFile.done && _inputDone && hyprlandFile.done && captureFile.done

    // Set once the migration ran and the folder exists: the files only
    // start loading then, so they never race the split.
    property string _dir: ""

    Process {
        running: true
        // `&&`: when the split fails the folder is not made, so nothing is
        // written over it and the next start tries again (settings.json kept).
        // A failed migration does not stop the load: it runs again next time.
        command: ["sh", "-c", 'python3 -I "$0" --rename "$1" "$2" && mkdir -p "$2" && { "$3" || true; }', Quickshell.shellDir + "/scripts/migrate-settings.py", root.legacyPath, root.dir, Quickshell.shellDir + "/scripts/run-migrations.sh"]
        stderr: StdioCollector {
            onStreamFinished: if (text.trim() !== "")
                console.warn("Settings: migration:", text.trim())
        }
        onExited: root._dir = root.dir
    }

    // ---- input.json (plain JSON) ----
    property bool _inputDone: false
    // Last text read from or written to input.json: a change that only
    // echoes the file is not written again.
    property string _inputText: ""

    onInputChanged: {
        if (!_inputDone)
            return;
        const t = JSON.stringify(input ?? {}, null, 4) + "\n";
        if (t === _inputText)
            return;
        _inputText = t;
        inputFile.setText(t);
    }

    FileView {
        id: inputFile
        path: root._dir === "" ? "" : root._dir + "/input.json"
        watchChanges: true
        atomicWrites: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            let v = {};
            try {
                v = JSON.parse(text() || "{}");
            } catch (e) {
                console.warn("Settings: bad input.json:", e);
                root._inputDone = true;
                return;
            }
            if (typeof v !== "object" || v === null || Array.isArray(v))
                v = {};
            root._inputText = JSON.stringify(v, null, 4) + "\n";
            root.input = v;
            root._inputDone = true;
        }
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound)
                console.warn("Settings: cannot read input.json -", FileViewError.toString(error));
            root._inputDone = true;
        }
    }

    SparseSettingsFile {
        id: hyprlandFile
        domain: "hyprland"
        dir: root._dir
        onRead: v => root.hyprland = v
    }

    SparseSettingsFile {
        id: captureFile
        domain: "capture"
        dir: root._dir
        onRead: v => root.capture = v
    }

    FileView {
        path: "/etc/passwd"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root._realName = UserLogic.realName(text(), root.userName)
    }

    // Only probes whether ~/.face exists (no warning when it does not).
    FileView {
        id: faceFile
        path: Quickshell.env("HOME") + "/.face"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root._hasFace = true
        onLoadFailed: root._hasFace = false
    }

    SettingsDomain {
        id: profileFile
        domain: "profile"
        dir: root._dir
        // Empty name: use the login name.
        property string name
        // Absolute path to an image. Empty: ~/.face, then an icon.
        property string avatar
    }

    SettingsDomain {
        id: languageFile
        domain: "language"
        dir: root._dir
        // Interface language code (I18nLogic.languages). Empty: follow $LANG.
        property string code
    }

    SettingsDomain {
        id: appsFile
        domain: "apps"
        dir: root._dir
        // Default apps, run by the Hyprland binds (SUPER+T / E / B) and by
        // the update terminal. Commands, or a binary name. The viewers, player
        // and editor are the file-type defaults set by the default-apps migration.
        property string terminal
        property string fileManager
        property string browser
        property string imageViewer
        property string pdfViewer
        property string videoPlayer
        property string textEditor
    }

    SettingsDomain {
        id: datetimeFile
        domain: "datetime"
        dir: root._dir
        // Settings > Date & Time. The time zone, NTP and region are system
        // state (services/DateTime.qml), not stored here.
        property bool clock24h
        // Qt format of the date in the bar pill (DateTimeLogic.shortDates).
        property string shortDate
        // Time zones of the world clock (services/WorldClock.qml).
        property var worldClocks
    }

    SettingsDomain {
        id: weatherFile
        domain: "weather"
        dir: root._dir
        // Open-Meteo location (no API key, no IP geolocation).
        property string city
        property real latitude
        property real longitude
        property string timezone
    }

    SettingsDomain {
        id: idleFile
        domain: "idle"
        dir: root._dir
        // Idle actions, in minutes after the last input. 0 disables one.
        // Apps that inhibit idle (video players, browsers playing video)
        // pause these timers. Locking before suspend is handled by
        // hypridle, not by these timers.
        property real screensaverMinutes
        property int lockMinutes
        property int screenOffMinutes
        property int suspendMinutes
    }

    SettingsDomain {
        id: themeFile
        domain: "theme"
        dir: root._dir
        // Active theme: ~/.config/rice/themes/<name>/<variant>.json.
        // `mode` mirrors the variant file's mode (dark | light).
        // Change it through the Theme service (it re-renders matugen);
        // a hand edit here only applies on the next wallpaper change.
        property string name
        property string variant
        property string mode
    }

    SettingsDomain {
        id: appearanceFile
        domain: "appearance"
        dir: root._dir
        // Look of the shell and the desktop (Settings > Appearance).
        // Edited through the Look service, which previews a draft live
        // and writes here on Save. Hyprland reads blur, shadows and the
        // cursor from this file at start (hypr lua/config/settings.lua).
        // false: accents come from the theme file, not the wallpaper.
        property bool accentFromWallpaper
        // Fill opacity of the island and panels (Hyprland blur shows
        // through; keep above the layer rule's ignore_alpha 0.2).
        property real opacity
        // Hyprland blur size (0 disables blur) and window shadows.
        property int blur
        property bool shadows
        // Base corner radius in px; the other radii scale from it.
        property int radius
        property string fontText
        property string fontDisplay
        // Body text size in px; the size scale derives from it.
        property int fontSize
        // regular | medium | semibold
        property string fontWeight
        // Icon theme family; "<name>-Dark" / "<name>-Light" are used
        // per mode when they exist (Papirus -> Papirus-Dark).
        property string iconTheme
        // Papirus folder color in dark and in light mode (a Papirus color
        // name: grey, orange, ...; see Look.folderColors).
        property string folderColorDark
        property string folderColorLight
        property string cursorTheme
        property int cursorSize
        property bool animations
        // Animation speed multiplier (2 = twice as fast).
        property real animationSpeed
        // Scale of the shell's sizes and fonts.
        property real scale
    }

    SettingsDomain {
        id: powerFile
        domain: "power"
        dir: root._dir
        // Lid close and power button: none | lock | screenoff |
        // suspend | poweroff. The shell holds the logind inhibitor
        // for both keys and runs these (services/PowerButtons.qml).
        property string lidBattery
        property string lidAc
        property string powerButton
        // Ambient light sensor machines only.
        property bool autoBrightness
        // Dim after N idle minutes (0 = off) to dimPercent.
        property int dimMinutes
        property int dimPercent
    }

    SettingsDomain {
        id: barFile
        domain: "bar"
        dir: root._dir
        // The bar (Settings > Bar & Dock). Edited through the BarSettings
        // service; defaults and ranges in services/BarLogic.js.
        // Attached to the top edge instead of floating.
        property bool notch
        property bool showWeather
        property bool showDate
        property bool showTime
        // Laptops only.
        property bool showBattery
        // Space above the floating island, pill height and side padding.
        property int topGap
        property int height
        property int padding
        // false: the bar follows the Appearance panel opacity.
        property bool customOpacity
        property real opacity
        property bool pillWorkspaces
        property int workspaceMin
        // Equalizer in the bar while music plays (runs cava).
        property bool visualizer
        property bool showTailscale
        // Pill groups, left to right.
        property var order
    }

    SettingsDomain {
        id: dockFile
        domain: "dock"
        dir: root._dir
        // The dock (Settings > Bar & Dock). Edited through the DockSettings
        // service, except `pinned`, which services/DockApps.qml writes at
        // once; defaults and ranges in services/DockLogic.js.
        property bool enabled
        // fixed (reserves space) | dynamic (appears at the screen edge).
        property string mode
        // bottom | left | right.
        property string position
        property int iconSize
        // Hover zoom; 1.0 is off.
        property real magnification
        property bool appsButton
        // Space between the dock and its screen edge.
        property int edgeGap
        // The dock's background spans the whole edge.
        property bool fullWidth
        // false: the dock follows the Appearance panel opacity.
        property bool customOpacity
        property real opacity
        // Desktop ids, in dock order.
        property var pinned
    }

    SettingsDomain {
        id: notificationsFile
        domain: "notifications"
        dir: root._dir
        // System alerts (services/Alerts.qml).
        property bool chargerAlerts
        property bool crashAlerts
        // Battery percentages that raise an alert while discharging
        // (0 = off).
        property int batteryLow
        property int batteryCritical
        // Countdown before the automatic lock and screen off (0 = off).
        property int idleWarningSeconds

        // Popups (services/Notifs.qml, rules in services/NotifPolicy.js).
        property bool enabled
        property bool animations
        property bool hideInGames
        // Extra window classes treated as games, besides Steam's.
        property var gameClasses
        property bool showOverFullscreen
        // The island's popup when a player starts a new track.
        property bool trackPopups
        // Do Not Disturb set by hand; with a schedule it holds until
        // `dndUntil` (epoch ms).
        property bool dnd
        property real dndUntil
        property bool scheduleEnabled
        property string scheduleStart
        property string scheduleEnd
        // Weekdays the window starts on (0 = Sunday).
        property var scheduleDays
        // App name -> { mode: "allow" | "history" | "block", priority, icon }.
        property var apps
    }

    SettingsDomain {
        id: wallpaperFile
        domain: "wallpaper"
        dir: root._dir
        // true: one wallpaper on every output; false: per output.
        property bool mirror
        // Output whose wallpaper drives the matugen accents
        // ("" = the first output).
        property string colorSource
        // awww resize mode: crop | fit | stretch | no
        property string resize
        property string cropGravity
        // Padding color (hex, no #) used by fit / no.
        property string fillColor
        // Nearest | Bilinear | CatmullRom | Mitchell | Lanczos3
        property string filter
        // awww transition type, duration (s) and frame rate.
        property string transitionType
        property real transitionDuration
        property int transitionFps
        // JSON text of {output: path}, used when mirror is off.
        property string perOutput
        // Shipped wallpaper shown on a fresh install, before the user picks
        // one: <name>-<mode>.jpg in ~/.config/rice/wallpapers ("" = none).
        property string defaultImage
    }

    SettingsDomain {
        id: networkFile
        domain: "network"
        dir: root._dir
        // System proxy, applied by services/Proxy.qml and restored
        // by Hyprland at start (hypr lua/config/settings.lua).
        property QtObject proxy: QtObject {
            // none | manual | auto
            property string mode
            // "host:port" or "" (unset).
            property string http
            property string https
            property string socks
            property var ignore
            property string pacUrl
        }
        // Last 5 speed tests: [{time, pingMs, jitterMs, downMbps,
        // upMbps, colo}], newest last (services/SpeedTest.qml).
        property var speedHistory
        // Firewall exceptions imported from ufw profile files:
        // [{id, name, title, description, specs}] (services/Firewall.qml).
        property var firewallExceptions
    }

    SettingsDomain {
        id: shortcutsFile
        domain: "shortcuts"
        dir: root._dir
        // [{id, keys} | {id, disabled: true}] over the binds of hypr
        // lua/config/binds.lua (ids from ~/.cache/rice/binds.json).
        property var overrides
        // [{id, name, keys, action, disabled?}], action {type: "exec", command}
        // | {type: "shell", target, fn, args} | {type: "window",
        // action, arg}.
        property var custom
    }

    SettingsDomain {
        id: displaysFile
        domain: "displays"
        dir: root._dir
        // Display profiles (Settings > Displays), owned by
        // services/Displays.qml; hypr lua/lib/displays.lua re-applies the
        // active one at load. Rules in services/DisplayLogic.js.
        // { <set key>: { primary, lastUsed, outputs: { <identity>:
        // { enabled, mode, x, y, scale, transform, mirror, vrr, hdr } } } }
        property var profiles
        // Key of the last applied profile.
        property string active
        // Open the projection popup for a set of screens never seen.
        property bool popupOnUnknown
        // Night light (hyprsunset) color temperature in Kelvin.
        property int nightLightKelvin
        // Every screen has its own workspaces 1-10 (lua/lib/workspaces.lua).
        property bool perMonitorWorkspaces
        // { <identity>: 0..100 }: DDC brightness of external screens.
        property var brightness
    }
}
