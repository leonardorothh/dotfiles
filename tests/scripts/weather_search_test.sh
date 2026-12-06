#!/bin/sh
# Run: sh tests/scripts/weather_search_test.sh
# The real services/Weather.qml with a fake curl: no city means no forecast
# request; a search lists places and choosing one stores the location and
# fetches the forecast; Clear empties it again.
. "$(dirname "$0")/qs_harness.sh"
service Weather.qml
service WeatherLogic.js
singleton_stub config/Config.qml '    property var weather: ({ coldBelow: 15, hotAbove: 28, refreshMinutes: 30, retrySeconds: 60 })'
singleton_stub services/Settings.qml '    property QtObject weather: QtObject {
        property string city: ""
        property real latitude: 0
        property real longitude: 0
        property string timezone: "auto"
    }'
cat > "$tmp/bin/curl" <<EOF
#!/bin/sh
for a; do url=\$a; done
echo "\$url" >> "$tmp/curl.log"
case "\$url" in
*geocoding*) printf '%s' '{"results":[{"name":"Chapecó","latitude":-27.1,"longitude":-52.6,"timezone":"America/Sao_Paulo","admin1":"Santa Catarina","country":"Brazil"}]}' ;;
*forecast*) printf '%s' '{"current":{"temperature_2m":21.4,"weather_code":0,"is_day":1}}' ;;
esac
EOF
chmod +x "$tmp/bin/curl"
stub shell.qml <<'QML'
import QtQuick
import Quickshell
import qs.services

ShellRoot {
    Timer {
        running: true
        interval: 800
        onTriggered: {
            console.log("TEST start configured=" + Weather.configured + " desc=" + Weather.description);
            Weather.search("Chap");
        }
    }
    Connections {
        target: Weather
        function onPlacesChanged() {
            if (Weather.places.length > 0) {
                console.log("TEST place " + Weather.places[0].label);
                Weather.choose(Weather.places[0]);
            }
        }
        function onReadyChanged() {
            if (Weather.ready) {
                console.log("TEST chosen " + Settings.weather.city + " " + Settings.weather.timezone + " " + Weather.temperatureText);
                Weather.clearLocation();
                console.log("TEST cleared configured=" + Weather.configured + " tz=" + Settings.weather.timezone);
                Qt.quit();
            }
        }
    }
}
QML
run_config 10
expect "no city, not configured" "TEST start configured=false desc=No city set"
expect "search lists the place" "TEST place Chapecó, Santa Catarina, Brazil"
expect "choose stores and fetches" "TEST chosen Chapecó America/Sao_Paulo 21°C"
expect "clear" "TEST cleared configured=false tz=auto"
if grep -q "forecast" "$tmp/curl.log" && [ "$(grep -c forecast "$tmp/curl.log")" -eq 1 ]; then
    echo "PASS one forecast request, after a city was chosen"
else
    echo "FAIL forecast requests:"; cat "$tmp/curl.log"; exit 1
fi
