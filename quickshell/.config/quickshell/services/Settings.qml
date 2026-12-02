pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// User preferences that a future settings module will edit at runtime
// (profile picture, weather city, idle timeouts, ...).
//
// They live in a JSON file outside the repo, so editing them never dirties
// the dotfiles. The defaults below are used when the file or a key is
// missing, and the file is created with them on first run. Edits to the file
// apply live; QML that assigns a property (e.g. `Settings.idle.lockMinutes = 10`)
// is written back to the file.
//
// Static behavior and design tokens stay in `config/Config.qml` and
// `config/Appearance.qml`: put a value here only if the user should be able
// to change it from the UI.
Singleton {
    id: root

    readonly property string path: Quickshell.env("HOME") + "/.config/rice/settings.json"

    readonly property alias profile: adapter.profile
    readonly property alias weather: adapter.weather
    readonly property alias idle: adapter.idle
    readonly property alias theme: adapter.theme
    readonly property alias appearance: adapter.appearance
    readonly property alias wallpaper: adapter.wallpaper
    readonly property alias power: adapter.power
    readonly property alias network: adapter.network
    property alias input: adapter.input
    readonly property alias shortcuts: adapter.shortcuts

    // Display name and avatar shown on the lockscreen, with fallbacks.
    readonly property string userName: Quickshell.env("USER") ?? ""
    readonly property string displayName: profile.name || userName
    // An empty avatar falls back to ~/.face (the freedesktop convention),
    // then to "" (the Avatar component shows an icon).
    readonly property string avatarPath: profile.avatar || (_hasFace ? faceFile.path : "")
    property bool _hasFace: false

    // True once settings.json has been read (or created with the defaults).
    property bool loaded: false

    function _write() {
        file.writeAdapter();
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

    FileView {
        id: file
        path: root.path
        watchChanges: true
        // Keep the file readable when edited by hand.
        atomicWrites: true

        onFileChanged: reload()
        onLoaded: root.loaded = true
        // Coalesce: code that sets several keys in a row (Theme.set) must
        // write once. One write per key let the watcher reload an
        // intermediate file over the keys set after it.
        onAdapterUpdated: Qt.callLater(root._write)
        onLoadFailed: error => {
            // First run: create the file with the defaults so the user can
            // see and edit every key. `mkdir` because FileView does not
            // create parent directories.
            if (error === FileViewError.FileNotFound)
                mkdir.running = true;
            else
                console.warn("Settings: cannot read", root.path, "-", FileViewError.toString(error));
            root.loaded = true;
        }

        JsonAdapter {
            id: adapter

            property JsonObject profile: JsonObject {
                // Empty name: use the login name.
                property string name: ""
                // Absolute path to an image. Empty: ~/.face, then an icon.
                property string avatar: ""
            }

            // Open-Meteo location (no API key, no IP geolocation).
            property JsonObject weather: JsonObject {
                property string city: "Chapecó"
                property real latitude: -27.09639
                property real longitude: -52.61833
                property string timezone: "America/Sao_Paulo"
            }

            // Idle actions, in minutes after the last input. 0 disables one.
            // Apps that inhibit idle (video players, browsers playing video)
            // pause these timers. Locking before suspend is handled by
            // hypridle, not by these timers.
            property JsonObject idle: JsonObject {
                property int lockMinutes: 5
                property int screenOffMinutes: 7
                property int suspendMinutes: 0
            }

            // Active theme: ~/.config/rice/themes/<name>/<variant>.json.
            // `mode` mirrors the variant file's mode (dark | light).
            // Change it through the Theme service (it re-renders matugen);
            // a hand edit here only applies on the next wallpaper change.
            property JsonObject theme: JsonObject {
                property string name: "default"
                property string variant: "dark"
                property string mode: "dark"
            }

            // Look of the shell and the desktop (Settings > Appearance).
            // Edited through the Look service, which previews a draft live
            // and writes here on Save. Hyprland reads blur, shadows and the
            // cursor from this file at start (hypr lua/config/rice.lua).
            property JsonObject appearance: JsonObject {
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
            property JsonObject power: JsonObject {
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
            property JsonObject wallpaper: JsonObject {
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
            property JsonObject network: JsonObject {
                // System proxy, applied by services/Proxy.qml and restored
                // by Hyprland at start (hypr lua/config/rice.lua).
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
            }
            // Keyboard, pointer and touchpad (Settings > Keyboard & Mouse),
            // sparse: only keys the user changed; a missing key keeps the
            // hand-written hypr lua/config/input.lua. Keys: layouts
            // [{layout, variant}], switchKeys, capsLock, repeatDelay,
            // repeatRate, numlock, sensitivity, accelProfile, scrollFactor,
            // naturalScroll, leftHanded, followMouse, touchpad {naturalScroll,
            // tapToClick, disableWhileTyping, clickMethod, swipeWorkspaces}.
            // Edited through services/Input.qml, applied by Hyprland at start
            // (hypr lua/lib/input.lua).
            property var input: ({})
            property JsonObject shortcuts: JsonObject {
                // [{id, keys} | {id, disabled: true}] over the binds of hypr
                // lua/config/binds.lua (ids from ~/.cache/rice/binds.json).
                property var overrides: []
                // [{id, name, keys, action, disabled?}], action {type: "exec", command}
                // | {type: "shell", target, fn, args} | {type: "window",
                // action, arg}.
                property var custom: []
            }
        }
    }

    Process {
        id: mkdir
        command: ["mkdir", "-p", root.path.substring(0, root.path.lastIndexOf("/"))]
        onExited: code => {
            if (code === 0)
                file.writeAdapter();
        }
    }
}
