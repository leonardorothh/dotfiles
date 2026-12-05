pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "UserLogic.js" as UserLogic

// User preferences edited from the Settings window, one JSON file per
// domain in ~/.config/rice/settings/ (outside the repo, so editing them
// never dirties the dotfiles): profile.json, weather.json, ... The
// defaults below are used when a file or a key is missing, and a missing
// file is created with them. Edits to the files apply live; QML that
// assigns a property (e.g. `Settings.idle.lockMinutes = 10`) is written
// back to its file.
//
// Domains Hyprland reads (input, hyprland) have their defaults in
// ~/.config/rice/defaults/<domain>.json (stow package rice) and their user
// file is sparse: only what the user changed. Hyprland merges both through
// hypr lua/lib/settings.lua.
//
// The old single ~/.config/rice/settings.json is split into the folder on
// the first start and renamed to settings.json.migrated
// (scripts/migrate-settings.py).
//
// Static behavior and design tokens stay in `config/Config.qml` and
// `config/Appearance.qml`: put a value here only if the user should be able
// to change it from the UI.
Singleton {
    id: root

    readonly property string dir: Quickshell.env("HOME") + "/.config/rice/settings"
    readonly property string legacyPath: Quickshell.env("HOME") + "/.config/rice/settings.json"

    readonly property alias profile: profileFile.adapter
    readonly property alias weather: weatherFile.adapter
    readonly property alias idle: idleFile.adapter
    readonly property alias theme: themeFile.adapter
    readonly property alias appearance: appearanceFile.adapter
    readonly property alias wallpaper: wallpaperFile.adapter
    readonly property alias power: powerFile.adapter
    readonly property alias network: networkFile.adapter
    readonly property alias shortcuts: shortcutsFile.adapter
    readonly property alias notifications: notificationsFile.adapter
    readonly property alias bar: barFile.adapter
    readonly property alias dock: dockFile.adapter
    readonly property alias displays: displaysFile.adapter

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
    // then to "" (the Avatar component shows an icon).
    readonly property string avatarPath: profile.avatar || (_hasFace ? faceFile.path : "")
    property bool _hasFace: false

    // True once every domain file has been read (or created with the
    // defaults).
    readonly property bool loaded: _dir !== "" && profileFile.done && weatherFile.done && idleFile.done && themeFile.done && appearanceFile.done && wallpaperFile.done && powerFile.done && networkFile.done && shortcutsFile.done && notificationsFile.done && barFile.done && dockFile.done && displaysFile.done && _inputDone && hyprlandFile.done && captureFile.done

    // Set once the migration ran and the folder exists: the files only
    // start loading then, so they never race the split.
    property string _dir: ""

    Process {
        running: true
        // `&&`: when the split fails the folder is not made, so nothing is
        // written over it and the next start tries again (settings.json kept).
        command: ["sh", "-c", 'python3 -I "$0" --rename "$1" "$2" && mkdir -p "$2"', Quickshell.shellDir + "/scripts/migrate-settings.py", root.legacyPath, root.dir]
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

    SettingsFile {
        id: profileFile
        domain: "profile"
        dir: root._dir
        JsonAdapter {
            // Empty name: use the login name.
            property string name: ""
            // Absolute path to an image. Empty: ~/.face, then an icon.
            property string avatar: ""
        }
    }

    SettingsFile {
        id: weatherFile
        domain: "weather"
        dir: root._dir
        // Open-Meteo location (no API key, no IP geolocation).
        JsonAdapter {
            property string city: "Chapecó"
            property real latitude: -27.09639
            property real longitude: -52.61833
            property string timezone: "America/Sao_Paulo"
        }
    }

    SettingsFile {
        id: idleFile
        domain: "idle"
        dir: root._dir
        // Idle actions, in minutes after the last input. 0 disables one.
        // Apps that inhibit idle (video players, browsers playing video)
        // pause these timers. Locking before suspend is handled by
        // hypridle, not by these timers.
        JsonAdapter {
            property int lockMinutes: 5
            property int screenOffMinutes: 7
            property int suspendMinutes: 0
        }
    }

    SettingsFile {
        id: themeFile
        domain: "theme"
        dir: root._dir
        // Active theme: ~/.config/rice/themes/<name>/<variant>.json.
        // `mode` mirrors the variant file's mode (dark | light).
        // Change it through the Theme service (it re-renders matugen);
        // a hand edit here only applies on the next wallpaper change.
        JsonAdapter {
            property string name: "default"
            property string variant: "dark"
            property string mode: "dark"
        }
    }

    SettingsFile {
        id: appearanceFile
        domain: "appearance"
        dir: root._dir
        // Look of the shell and the desktop (Settings > Appearance).
        // Edited through the Look service, which previews a draft live
        // and writes here on Save. Hyprland reads blur, shadows and the
        // cursor from this file at start (hypr lua/config/settings.lua).
        JsonAdapter {
            // false: accents come from the theme file, not the wallpaper.
            property bool accentFromWallpaper: true
            // Fill opacity of the island and panels (Hyprland blur shows
            // through; keep above the layer rule's ignore_alpha 0.2).
            property real opacity: 0.72
            // Hyprland blur size (0 disables blur) and window shadows.
            property int blur: 6
            property bool shadows: true
            // Base corner radius in px; the other radii scale from it.
            property int radius: 10
            property string fontText: "SF Pro Text"
            property string fontDisplay: "SF Pro Display"
            // Body text size in px; the size scale derives from it.
            property int fontSize: 13
            // regular | medium | semibold
            property string fontWeight: "medium"
            // Icon theme family; "<name>-Dark" / "<name>-Light" are used
            // per mode when they exist (Papirus -> Papirus-Dark).
            property string iconTheme: "Papirus"
            // Papirus folder color (papirus-folders -C). Empty: not
            // managed, keep whatever the system has.
            property string folderColor: ""
            property string cursorTheme: "Adwaita"
            property int cursorSize: 24
            property bool animations: true
            // Animation speed multiplier (2 = twice as fast).
            property real animationSpeed: 1.0
            // Scale of the shell's sizes and fonts.
            property real scale: 1.0
        }
    }

    SettingsFile {
        id: powerFile
        domain: "power"
        dir: root._dir
        JsonAdapter {
            // Lid close and power button: none | lock | screenoff |
            // suspend | poweroff. The shell holds the logind inhibitor
            // for both keys and runs these (services/PowerButtons.qml).
            property string lidBattery: "suspend"
            property string lidAc: "suspend"
            property string powerButton: "suspend"
            // Ambient light sensor machines only.
            property bool autoBrightness: false
            // Dim after N idle minutes (0 = off) to dimPercent.
            property int dimMinutes: 0
            property int dimPercent: 20
        }
    }

    SettingsFile {
        id: barFile
        domain: "bar"
        dir: root._dir
        // The bar (Settings > Bar & Dock). Edited through the BarSettings
        // service; defaults and ranges in services/BarLogic.js.
        JsonAdapter {
            // Attached to the top edge instead of floating.
            property bool notch: false
            property bool showWeather: false
            property bool showDate: false
            property bool showTime: true
            property bool clock24h: false
            // Laptops only.
            property bool showBattery: false
            // Space above the floating island, pill height and side padding.
            property int topGap: 6
            property int height: 30
            property int padding: 14
            // false: the bar follows the Appearance panel opacity.
            property bool customOpacity: false
            property real opacity: 0.72
            property bool pillWorkspaces: false
            property int workspaceMin: 5
            // Equalizer in the bar while music plays (runs cava).
            property bool visualizer: true
        }
    }

    SettingsFile {
        id: dockFile
        domain: "dock"
        dir: root._dir
        // The dock (Settings > Bar & Dock). Edited through the DockSettings
        // service, except `pinned`, which services/DockApps.qml writes at
        // once; defaults and ranges in services/DockLogic.js.
        JsonAdapter {
            property bool enabled: true
            // fixed (reserves space) | dynamic (appears at the screen edge).
            property string mode: "dynamic"
            // bottom | left | right.
            property string position: "bottom"
            property int iconSize: 40
            // Hover zoom; 1.0 is off.
            property real magnification: 1.5
            property bool appsButton: true
            // Space between the dock and its screen edge.
            property int edgeGap: 6
            // The dock's background spans the whole edge.
            property bool fullWidth: false
            // false: the dock follows the Appearance panel opacity.
            property bool customOpacity: false
            property real opacity: 0.72
            // Desktop ids, in dock order.
            property var pinned: []
        }
    }

    SettingsFile {
        id: notificationsFile
        domain: "notifications"
        dir: root._dir
        JsonAdapter {
            // System alerts (services/Alerts.qml).
            property bool chargerAlerts: true
            // Battery percentages that raise an alert while discharging
            // (0 = off).
            property int batteryLow: 20
            property int batteryCritical: 5
            // Countdown before the automatic lock and screen off (0 = off).
            property int idleWarningSeconds: 30

            // Popups (services/Notifs.qml, rules in services/NotifPolicy.js).
            property bool enabled: true
            property bool animations: true
            property bool hideInGames: true
            // Extra window classes treated as games, besides Steam's.
            property var gameClasses: []
            property bool showOverFullscreen: false
            // The island's popup when a player starts a new track.
            property bool trackPopups: true
            // Do Not Disturb set by hand; with a schedule it holds until
            // `dndUntil` (epoch ms).
            property bool dnd: false
            property real dndUntil: 0
            property bool scheduleEnabled: false
            property string scheduleStart: "22:00"
            property string scheduleEnd: "07:00"
            // Weekdays the window starts on (0 = Sunday).
            property var scheduleDays: [0, 1, 2, 3, 4, 5, 6]
            // App name -> { mode: "allow" | "history" | "block", priority, icon }.
            property var apps: ({})
        }
    }

    SettingsFile {
        id: wallpaperFile
        domain: "wallpaper"
        dir: root._dir
        JsonAdapter {
            // true: one wallpaper on every output; false: per output.
            property bool mirror: true
            // Output whose wallpaper drives the matugen accents
            // ("" = the first output).
            property string colorSource: ""
            // awww resize mode: crop | fit | stretch | no
            property string resize: "crop"
            property string cropGravity: "center"
            // Padding color (hex, no #) used by fit / no.
            property string fillColor: "000000"
            // Nearest | Bilinear | CatmullRom | Mitchell | Lanczos3
            property string filter: "Lanczos3"
            // awww transition type, duration (s) and frame rate.
            property string transitionType: "grow"
            property real transitionDuration: 1.0
            property int transitionFps: 60
            // JSON text of {output: path}, used when mirror is off.
            property string perOutput: "{}"
        }
    }

    SettingsFile {
        id: networkFile
        domain: "network"
        dir: root._dir
        JsonAdapter {
            // System proxy, applied by services/Proxy.qml and restored
            // by Hyprland at start (hypr lua/config/settings.lua).
            property JsonObject proxy: JsonObject {
                // none | manual | auto
                property string mode: "none"
                // "host:port" or "" (unset).
                property string http: ""
                property string https: ""
                property string socks: ""
                property var ignore: ["localhost", "127.0.0.0/8", "::1"]
                property string pacUrl: ""
            }
            // Last 5 speed tests: [{time, pingMs, jitterMs, downMbps,
            // upMbps, colo}], newest last (services/SpeedTest.qml).
            property var speedHistory: []
            // Firewall exceptions imported from ufw profile files:
            // [{id, name, title, description, specs}] (services/Firewall.qml).
            property var firewallExceptions: []
        }
    }

    SettingsFile {
        id: shortcutsFile
        domain: "shortcuts"
        dir: root._dir
        JsonAdapter {
            // [{id, keys} | {id, disabled: true}] over the binds of hypr
            // lua/config/binds.lua (ids from ~/.cache/rice/binds.json).
            property var overrides: []
            // [{id, name, keys, action, disabled?}], action {type: "exec", command}
            // | {type: "shell", target, fn, args} | {type: "window",
            // action, arg}.
            property var custom: []
        }
    }

    SettingsFile {
        id: displaysFile
        domain: "displays"
        dir: root._dir
        // Display profiles (Settings > Displays), owned by
        // services/Displays.qml; hypr lua/lib/displays.lua re-applies the
        // active one at load. Rules in services/DisplayLogic.js.
        JsonAdapter {
            // { <set key>: { primary, lastUsed, outputs: { <identity>:
            // { enabled, mode, x, y, scale, transform, mirror, vrr, hdr } } } }
            property var profiles: ({})
            // Key of the last applied profile.
            property string active: ""
            // Open the projection popup for a set of screens never seen.
            property bool popupOnUnknown: true
            // { <identity>: 0..100 }: DDC brightness of external screens.
            property var brightness: ({})
        }
    }
}
