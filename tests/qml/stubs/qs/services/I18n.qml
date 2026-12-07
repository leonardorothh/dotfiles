pragma Singleton
import QtQuick

QtObject {
    readonly property string locale: "en_US"
    function tr(text) {
        return text;
    }
}
