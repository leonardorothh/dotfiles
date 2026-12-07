import QtQuick
import "../../quickshell/.config/quickshell/services/I18nLogic.js" as L

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/i18n_logic_test.qml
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

    Component.onCompleted: {
        check("system pt_BR", L.fromSystem("pt_BR.UTF-8"), "pt");
        check("system es", L.fromSystem("es"), "es");
        check("system upper", L.fromSystem("PT_br"), "pt");
        check("system unknown", L.fromSystem("de_DE.UTF-8"), "en");
        check("system empty", L.fromSystem(""), "en");
        check("system undefined", L.fromSystem(undefined), "en");
        check("stored wins", L.pick("es", "pt_BR.UTF-8"), "es");
        check("empty follows system", L.pick("", "pt_BR.UTF-8"), "pt");
        check("bad stored follows system", L.pick("xx", "es_ES"), "es");
        check("nothing at all", L.pick("", ""), "en");

        check("parse ok", L.parse('{"a": "b"}'), { a: "b" });
        check("parse broken", L.parse("{broken"), {});
        check("parse array", L.parse('["a"]'), {});
        check("parse null", L.parse("null"), {});
        check("parse drops non-strings", L.parse('{"a": 1, "b": "x"}'), { b: "x" });
        check("parse drops empty", L.parse('{"a": ""}'), {});

        const pt = { Save: "Salvar" }, en = { Save: "Save", Cancel: "Cancel" };
        check("hit", L.translate(pt, en, "Save"), "Salvar");
        check("miss falls to english", L.translate(pt, en, "Cancel"), "Cancel");
        check("miss in both returns text", L.translate(pt, en, "Hello"), "Hello");
        check("placeholder untouched", L.translate({ "%1 devices": "%1 dispositivos" }, {}, "%1 devices"), "%1 dispositivos");
        check("prototype key is not a hit", L.translate({}, {}, "constructor"), "constructor");
        check("locale pt", L.localeName("pt"), "pt_BR");
        check("locale es", L.localeName("es"), "es_ES");
        check("locale unknown", L.localeName("xx"), "en_US");
        Qt.exit(failures);
    }
}
