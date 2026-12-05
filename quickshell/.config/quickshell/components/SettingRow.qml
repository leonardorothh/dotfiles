import QtQuick
import qs.config
import qs.services

// One setting inside a SettingsCard: label (+ optional description) on the
// left, a control on the right (`control`), an optional value text before
// it ("15 px"), and optional full-width content below (`below`, e.g. a
// StepSlider). Optional leading glyph (`icon`, Nerd Font) in a round badge.
// Draws a divider above itself unless it is the first row.
Item {
    id: root

    property string label: ""
    property string description: ""
    property color descriptionColor: Colors.foregroundMuted
    property string valueText: ""
    property string icon: ""
    property color iconColor: Colors.foreground
    property alias control: controlSlot.data
    property alias below: belowSlot.data
    property bool enabled: true

    readonly property int pad: Appearance.spacing.md + 2
    readonly property bool _first: parent ? parent.children[0] === root : true

    width: parent?.width ?? implicitWidth
    implicitHeight: Math.max(Appearance.settings.rowHeight, top.implicitHeight + pad) + (belowSlot.childrenRect.height > 0 ? belowSlot.childrenRect.height + pad * 0.75 : 0)
    opacity: enabled ? 1 : 0.45

    // Fold-outs (`below`) grow and shrink smoothly; clip reveals them while
    // the height animates. Off until the first layout settles, so a page
    // does not animate its rows open when it loads.
    height: implicitHeight
    clip: heightAnim.running
    property bool _animate: false
    // The row may be gone by then (window closed right after opening).
    Component.onCompleted: Qt.callLater(() => {
        if (root)
            root._animate = true;
    })
    Behavior on height {
        enabled: root._animate
        NumberAnimation {
            id: heightAnim
            duration: Appearance.anim.slow
            easing.type: Appearance.anim.curve
        }
    }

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

        Rectangle {
            id: badge
            visible: root.icon !== ""
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: visible ? Appearance.settings.rowHeight - root.pad * 1.2 : 0
            height: width
            radius: width / 2
            color: Colors.alpha(root.iconColor, 0.12)

            Icon {
                anchors.centerIn: parent
                icon: root.icon
                color: root.iconColor
                font.pixelSize: Appearance.font.size.icon
            }
        }

        Column {
            id: labels
            anchors.left: badge.right
            anchors.leftMargin: badge.visible ? Appearance.spacing.md : 0
            anchors.right: value.left
            anchors.rightMargin: Appearance.spacing.md
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            StyledText {
                width: parent.width
                text: root.label
                // Names may come from files, networks or devices.
                textFormat: Text.PlainText
                font.pixelSize: Appearance.font.size.normal
            }
            StyledText {
                width: parent.width
                visible: root.description !== ""
                text: root.description
                textFormat: Text.PlainText
                color: root.descriptionColor
                font.pixelSize: Appearance.font.size.small
                // Anywhere when a "word" (a port list) is wider than the row.
                wrapMode: Text.Wrap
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
