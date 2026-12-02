import QtQuick
import qs.config
import qs.services

// A group of settings: optional small title above a rounded card. Put
// SettingRow items (or anything) inside; rows draw their own dividers.
Column {
    id: root

    property string title: ""
    default property alias rows: body.data

    spacing: Appearance.spacing.xs + 2

    StyledText {
        visible: root.title !== ""
        leftPadding: Appearance.spacing.xs
        text: root.title
        color: Colors.foregroundMuted
        font.pixelSize: Appearance.font.size.small
        font.weight: Appearance.font.weight.semibold
    }

    Rectangle {
        width: parent.width
        height: body.implicitHeight
        radius: Appearance.settings.cardRadius
        color: Colors.alpha(Colors.surface, 0.6)
        border.width: 1
        border.color: Colors.alpha(Colors.border, 0.35)

        Column {
            id: body
            width: parent.width
        }
    }
}
