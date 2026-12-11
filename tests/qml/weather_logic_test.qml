import QtQuick
import "../../quickshell/.config/quickshell/services/WeatherLogic.js" as W

// Run: QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/weather_logic_test.qml
Item {
    property int failures: 0

    function check(name, got, want) {
        const g = JSON.stringify(got), w = JSON.stringify(want);
        if (g === w) {
            console.log("PASS " + name);
        } else {
            failures++;
            console.log("FAIL " + name + ": got " + g + " want " + w);
        }
    }

    function readText(rel) {
        const x = new XMLHttpRequest();
        x.open("GET", Qt.resolvedUrl(rel), false);
        x.send();
        return x.responseText;
    }

    Component.onCompleted: {
        check("short query", [W.searchUrl(""), W.searchUrl(" a "), W.searchUrl(null)], ["", "", ""]);
        check("url", W.searchUrl(" São Paulo "), "https://geocoding-api.open-meteo.com/v1/search?name=S%C3%A3o%20Paulo&count=6&format=json");
        check("label", [W.placeLabel({ name: "Chapecó", admin1: "Santa Catarina", country: "Brazil" }),
            W.placeLabel({ name: "Singapore", admin1: "", country: "Singapore" })], ["Chapecó, Santa Catarina, Brazil", "Singapore"]);
        check("no results", W.parsePlaces('{"generationtime_ms":0.1}'), []);
        check("answer", W.parsePlaces(JSON.stringify({ results: [
                { name: "Chapecó", latitude: -27.09639, longitude: -52.61833, timezone: "America/Sao_Paulo", admin1: "Santa Catarina", country: "Brazil" },
                { name: "Nowhere", country: "X" },
                { name: "Sea", latitude: 1, longitude: 2 }
            ] })), [
            { label: "Chapecó, Santa Catarina, Brazil", city: "Chapecó", latitude: -27.09639, longitude: -52.61833, timezone: "America/Sao_Paulo" },
            { label: "Sea", city: "Sea", latitude: 1, longitude: 2, timezone: "auto" }
        ]);
        let threw = false;
        try { W.parsePlaces("<html>"); } catch (e) { threw = true; }
        check("not json throws", threw, true);
        const defs = JSON.parse(readText("../../atol/.config/atol/defaults/weather.json"));
        check("no city by default", defs.city, "");
        Qt.exit(failures ? 1 : 0);
    }
}
