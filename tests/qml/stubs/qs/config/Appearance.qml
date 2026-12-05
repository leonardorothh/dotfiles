pragma Singleton
import QtQuick

QtObject {
    readonly property var dock: ({ menuWidth: 180, menuRow: 30 })
    readonly property var spacing: ({ xs: 4, sm: 8 })
    readonly property var rounding: ({ small: 6, normal: 10 })
    readonly property var font: ({ size: { small: 11 } })
    readonly property var island: ({ backgroundOpacity: 0.72 })
}
