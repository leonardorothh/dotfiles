pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "WeatherLogic.js" as Logic

// Current weather from Open-Meteo, refreshed periodically.
// Exposes the raw values plus the icon glyph and temperature band used by
// the bar (icon shape and color follow the temperature).
Singleton {
    id: root

    // No city chosen yet (the product default): nothing is fetched and the
    // temperature stays hidden.
    readonly property bool configured: Settings.weather.city !== ""

    property bool ready: false
    property real temperature: 0
    property int code: -1
    property bool isDay: true

    // "cold" | "mild" | "hot"
    readonly property string band: temperature < Config.weather.coldBelow ? "cold" : (temperature > Config.weather.hotAbove ? "hot" : "mild")

    readonly property string temperatureText: ready ? Math.round(temperature) + "°C" : "--°C"
    readonly property string description: !configured ? I18n.tr("No city set") : (ready ? _describe(code) : I18n.tr("Loading"))

    // Material Design glyphs from the Nerd Font.
    readonly property string icon: {
        if (!ready)
            return "\u{f050f}"; // thermometer
        // Clear or mainly clear: the shape follows the temperature.
        if (code <= 1) {
            if (!isDay)
                return "\u{f0594}"; // night
            if (band === "cold")
                return "\u{f10c3}"; // thermometer-low
            if (band === "hot")
                return "\u{f0f37}"; // sunny-alert
            return "\u{f0599}"; // sunny
        }
        if (code === 2)
            return isDay ? "\u{f0595}" : "\u{f0f31}"; // partly cloudy
        if (code === 3)
            return "\u{f0590}"; // cloudy
        if (code === 45 || code === 48)
            return "\u{f0591}"; // fog
        if (code >= 95)
            return "\u{f0593}"; // thunderstorm
        if ((code >= 71 && code <= 77) || code === 85 || code === 86)
            return "\u{f0598}"; // snow
        if (code === 56 || code === 57 || code === 66 || code === 67)
            return "\u{f067f}"; // freezing rain
        if (code === 65 || code === 82)
            return "\u{f0596}"; // heavy rain
        return "\u{f0597}"; // drizzle / rain / showers
    }

    function _describe(c) {
        if (c === 0) return I18n.tr("Clear sky");
        if (c === 1) return I18n.tr("Mainly clear");
        if (c === 2) return I18n.tr("Partly cloudy");
        if (c === 3) return I18n.tr("Overcast");
        if (c === 45 || c === 48) return I18n.tr("Fog");
        if (c >= 51 && c <= 57) return I18n.tr("Drizzle");
        if (c >= 61 && c <= 67) return I18n.tr("Rain");
        if (c >= 71 && c <= 77) return I18n.tr("Snow");
        if (c >= 80 && c <= 82) return I18n.tr("Showers");
        if (c === 85 || c === 86) return I18n.tr("Snow showers");
        if (c >= 95) return I18n.tr("Thunderstorm");
        return I18n.tr("Unknown");
    }

    readonly property string _url: "https://api.open-meteo.com/v1/forecast" + "?latitude=" + Settings.weather.latitude + "&longitude=" + Settings.weather.longitude + "&current=temperature_2m,weather_code,is_day" + "&timezone=" + encodeURIComponent(Settings.weather.timezone)

    // A new location in Settings fetches again (debounced: the settings file
    // updates several keys at once).
    on_UrlChanged: locationChange.restart()

    Timer {
        id: locationChange
        interval: 500
        onTriggered: {
            root.ready = false;
            root.refresh();
        }
    }

    function refresh() {
        if (configured && !fetcher.running)
            fetcher.running = true;
    }

    Process {
        id: fetcher
        command: ["curl", "-sf", "--max-time", "10", root._url]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const cur = JSON.parse(text).current;
                    root.temperature = cur.temperature_2m;
                    root.code = cur.weather_code;
                    root.isDay = cur.is_day === 1;
                    root.ready = true;
                } catch (e) {
                    console.warn("Weather: bad response -", e);
                    retry.restart();
                }
            }
        }
        onExited: (exitCode) => {
            if (exitCode !== 0) {
                console.warn("Weather: curl exited with", exitCode, "- retrying");
                retry.restart();
            }
        }
    }

    Timer {
        interval: Config.weather.refreshMinutes * 60 * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Timer {
        id: retry
        interval: Config.weather.retrySeconds * 1000
        onTriggered: root.refresh()
    }

    // City search for Settings (Open-Meteo geocoding). `places` holds the
    // last answer; choose() stores one as the location.
    property var places: []
    property bool searching: false
    property string searchError: ""

    function search(query) {
        const url = Logic.searchUrl(query);
        places = [];
        searchError = "";
        if (url === "")
            return;
        searcher.running = false;
        searcher.command = ["curl", "-sf", "--max-time", "10", url];
        searching = true;
        searcher.running = true;
    }

    function choose(place) {
        Settings.weather.city = place.city;
        Settings.weather.latitude = place.latitude;
        Settings.weather.longitude = place.longitude;
        Settings.weather.timezone = place.timezone;
        places = [];
    }

    function clearLocation() {
        Settings.weather.city = "";
        Settings.weather.latitude = 0;
        Settings.weather.longitude = 0;
        Settings.weather.timezone = "auto";
        ready = false;
    }

    Process {
        id: searcher
        stdout: StdioCollector {
            onStreamFinished: {
                root.searching = false;
                try {
                    root.places = Logic.parsePlaces(text);
                    if (root.places.length === 0)
                        root.searchError = I18n.tr("No city found");
                } catch (e) {
                    root.searchError = I18n.tr("Search failed");
                }
            }
        }
        onExited: exitCode => {
            if (exitCode !== 0) {
                root.searching = false;
                root.searchError = I18n.tr("Search failed, check the connection");
            }
        }
    }
}
