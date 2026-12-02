import QtQuick
import qs.config
import qs.services

// One setting inside a SettingsCard: label (+ optional description) on the
// left, a control on the right (`control`), an optional value text before
// it ("15 px"), and optional full-width content below (`below`, e.g. a
// StepSlider). Draws a divider above itself unless it is the first row.
Item {
    id: root

    property string label: ""
    property string description: ""
    property string valueText: ""
    property alias control: controlSlot.data
    property alias below: belowSlot.data
    property bool enabled: true

    readonly property int pad: Appearance.spacing.md + 2
    readonly property bool _first: parent ? parent.children[0] === root : true

    width: parent?.width ?? implicitWidth
    implicitHeight: Math.max(Appearance.settings.rowHeight, top.implicitHeight + pad) + (belowSlot.children.length > 0 ? belowSlot.childrenRect.height + pad * 0.75 : 0)
    opacity: enabled ? 1 : 0.45

    Rectangle {
        visible: !root._first
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.pad
        anchors.rightMargin: root.pad
        height: 1
        color: Colors.alpha(Colors.border, 0.3)
    }

    Item {
        id: top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.pad
        anchors.rightMargin: root.pad
        y: (Math.max(Appearance.settings.rowHeight, implicitHeight + root.pad) - height) / 2
        height: implicitHeight
        implicitHeight: Math.max(labels.implicitHeight, controlSlot.childrenRect.height)

        Column {
            id: labels
            anchors.left: parent.left
            anchors.right: value.left
            anchors.rightMargin: Appearance.spacing.md
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            StyledText {
                width: parent.width
                text: root.label
                font.pixelSize: Appearance.font.size.normal
            }
            StyledText {
                width: parent.width
                visible: root.description !== ""
                text: root.description
                color: Colors.foregroundMuted
                font.pixelSize: Appearance.font.size.small
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
            }
        }

        StyledText {
            id: value
            anchors.right: controlSlot.left
            anchors.rightMargin: controlSlot.children.length > 0 && text !== "" ? Appearance.spacing.sm : 0
            anchors.verticalCenter: parent.verticalCenter
            text: root.valueText
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.normal
            font.features: {
                "tnum": 1
            }
        }

        Item {
            id: controlSlot
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: childrenRect.width
            height: childrenRect.height
            enabled: root.enabled
        }
    }

    Item {
        id: belowSlot
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.pad
        anchors.rightMargin: root.pad
        anchors.top: top.bottom
        anchors.topMargin: root.pad * 0.6
        height: childrenRect.height
        enabled: root.enabled
    }
}
