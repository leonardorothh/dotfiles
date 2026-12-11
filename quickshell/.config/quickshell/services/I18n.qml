pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "I18nLogic.js" as Logic

// Interface language. `tr("English text")` returns the text in the chosen
// language, the English text when a translation is missing. The files are
// i18n/<code>.json, flat maps of English text to translation. Read `tr` in
// a binding and it follows the language with no restart.
//
// The choice is Settings.language.code ("" = follow $LANG).
//
// qs ipc call i18n get
// qs ipc call i18n set <code>
Singleton {
    id: root

    readonly property var languages: Logic.languages
    readonly property string language: Logic.pick(Settings.language.code, Quickshell.env("LANG"))

    // Locale of the language: month and day names in the bar and calendar.
    readonly property var locale: Qt.locale(Logic.localeName(language))
    // Weekday initials, Sunday first.
    readonly property var dayInitials: [0, 1, 2, 3, 4, 5, 6].map(i => locale.standaloneDayName(i, Locale.NarrowFormat).toUpperCase())

    property var _map: ({})
    property var _english: ({})
    // Counts text changes so a binding that calls tr() re-evaluates.
    property int revision: 0

    function tr(text) {
        revision;
        return Logic.translate(_map, _english, text);
    }

    function setLanguage(code) {
        if (Logic.codes().includes(code))
            Settings.language.code = code;
    }

    readonly property string _dir: Quickshell.shellDir + "/i18n/"

    FileView {
        id: englishFile
        path: root._dir + "en.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            root._english = Logic.parse(text());
            root.revision++;
        }
        onLoadFailed: console.warn("I18n: cannot read en.json")
    }

    FileView {
        id: langFile
        path: root._dir + root.language + ".json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            root._map = Logic.parse(text());
            root.revision++;
        }
        onLoadFailed: {
            console.warn("I18n: cannot read " + root.language + ".json, using English");
            root._map = ({});
            root.revision++;
        }
    }

    IpcHandler {
        target: "i18n"
        function get(): string {
            return root.language;
        }
        function set(code: string): string {
            root.setLanguage(code);
            return root.language;
        }
    }
}
