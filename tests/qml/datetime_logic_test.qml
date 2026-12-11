import QtQuick
import "../../quickshell/.config/quickshell/services/DateTimeLogic.js" as L

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 20 qml6 tests/qml/datetime_logic_test.qml
Item {
    property int failures: 0

    function check(name, got, want) {
        const g = JSON.stringify(got), w = JSON.stringify(want);
        if (g === w) {
            console.log("PASS " + name);
        } else {
            failures++;
            check("offset east", L.offsetMinutes("+0530"), 330);
        check("offset west", L.offsetMinutes("-0300\n"), -180);
        check("bad offset", L.offsetMinutes("UTC"), null);
        const noon = new Date(2026, 11, 11, 12, 0);
        const there = L.shifted(noon, -noon.getTimezoneOffset() + 13 * 60);
        check("thirteen hours ahead", [there.getDate(), there.getHours()], [12, 1]);
        check("it is tomorrow there", L.dayShift(noon, there), 1);
        check("city name", L.cityName("America/Argentina/Buenos_Aires"), "Buenos Aires");

        console.log("FAIL " + name + ": got " + g + " want " + w);
        }
    }

    Component.onCompleted: {
        const show = "Timezone=America/Sao_Paulo\nCanNTP=yes\nNTP=yes\nNTPSynchronized=no\nOffset=-0300\n";
        check("show", L.parseShow(show), { zone: "America/Sao_Paulo", ntp: true, ntpAvailable: true, synced: false, offset: "UTC-03:00" });
        check("show empty", L.parseShow(""), { zone: "", ntp: false, ntpAvailable: true, synced: false, offset: "" });
        check("no ntp service", L.parseShow("CanNTP=no\n").ntpAvailable, false);
        check("offsets", ["+0530", "+0000", "bad", ""].map(L.offsetText), ["UTC+05:30", "UTC+00:00", "", ""]);
        check("zone label", L.zoneLabel("America/Argentina/Buenos_Aires"), "America/Argentina/Buenos Aires");
        check("zone name", L.zoneName("America/Sao Paulo"), "America/Sao_Paulo");
        const zones = ["America/Sao_Paulo", "UTC"];
        check("valid zone", [L.validZone("UTC", zones), L.validZone("Mars/Base", zones), L.validZone("UTC; rm", zones)], [true, false, false]);
        check("list", L.parseList("a\n\n b \n"), ["a", "b"]);

        check("date time", L.dateTimeText("2026-12-06", "23:08"), "2026-12-06 23:08:00");
        check("date time seconds", L.dateTimeText(" 2026-12-06 ", "07:05:09"), "2026-12-06 07:05:09");
        check("bad dates", ["2026-13-01", "2026-02-30", "26-12-06", "1960-01-01", ""].map(d => L.dateTimeText(d, "10:00")), ["", "", "", "", ""]);
        check("bad times", ["24:00", "10:60", "10", "10:00:61", ""].map(t => L.dateTimeText("2026-12-06", t)), ["", "", "", "", ""]);
        check("leap day", L.dateTimeText("2028-02-29", "00:00"), "2028-02-29 00:00:00");

        check("short date default", [L.validShortDate("dd/MM"), L.validShortDate("junk"), L.validShortDate("")], ["dd/MM", "ddd d", "ddd d"]);

        check("region of", [L.regionOf("LC_TIME=pt_BR.UTF-8\n"), L.regionOf("LANG=en_US.UTF-8\n"), L.regionOf("LC_TIME=\"pt_BR.UTF-8\"\n"), L.regionOf("")], ["pt_BR.UTF-8", "", "pt_BR.UTF-8", ""]);
        const conf = "LANG=en_US.UTF-8\nLC_TIME=en_US.UTF-8\nLC_PAPER=en_US.UTF-8\nEDITOR=vim\n";
        check("rewrite sets all keys, keeps others", L.rewriteConf(conf, "pt_BR.UTF-8"), "LANG=en_US.UTF-8\nEDITOR=vim\nLC_TIME=pt_BR.UTF-8\nLC_NUMERIC=pt_BR.UTF-8\nLC_MONETARY=pt_BR.UTF-8\nLC_MEASUREMENT=pt_BR.UTF-8\nLC_PAPER=pt_BR.UTF-8\n");
        check("rewrite removes keys", L.rewriteConf(conf, ""), "LANG=en_US.UTF-8\nEDITOR=vim\n");
        check("rewrite empty file", L.rewriteConf("", "de_DE.UTF-8").split("\n")[0], "LC_TIME=de_DE.UTF-8");
        check("rewrite to empty", L.rewriteConf("LC_TIME=x\n", ""), "");
        check("rewrite is stable", L.rewriteConf(L.rewriteConf(conf, "pt_BR.UTF-8"), "pt_BR.UTF-8"), L.rewriteConf(conf, "pt_BR.UTF-8"));

        const supported = "pt_BR.UTF-8 UTF-8\npt_BR ISO-8859-1\nen_US.UTF-8 UTF-8\nca_ES.UTF-8@valencia UTF-8\npt_BR.UTF-8 UTF-8\n";
        check("supported", L.supportedLocales(supported), ["en_US.UTF-8", "pt_BR.UTF-8"]);
        check("generated", [L.isGenerated("pt_BR.UTF-8", ["C", "pt_BR.utf8"]), L.isGenerated("de_DE.UTF-8", ["C", "pt_BR.utf8"])], [true, false]);
        check("valid locale", ["pt_BR.UTF-8", "pt_BR", "pt_BR.UTF-8; x", "PT_br.UTF-8"].map(L.validLocale), [true, false, false, false]);
        Qt.exit(failures === 0 ? 0 : 1);
    }
}
