import QtQuick
import qs.components
import qs.config
import qs.services

// One theme in the picker grid: mockup of the shown variant, the theme's
// name and a chip per variant. Clicking the card or a chip only selects
// (the page previews it); Apply commits.
Item {
    id: root

    // Entry of Theme.available: { name, family, variants: [...] }.
    required property var theme
    property string selectedVariant: ""   // set when this theme is the selection
    property string activeVariant: ""     // set when this theme is the applied one
    property string preferredMode: "dark" // which variant the mockup shows when not selected

    signal picked(string variant)

    readonly property bool selected: selectedVariant !== ""
    readonly property var shown: theme.variants.find(v => v.variant === selectedVariant) ?? theme.variants.find(v => v.variant === activeVariant) ?? theme.variants.find(v => v.mode === preferredMode) ?? theme.variants[0]

    implicitHeight: Appearance.settings.themeCardHeight + label.implicitHeight + chips.implicitHeight + Appearance.spacing.sm * 2

    Rectangle {
        anchors.fill: mockup
        anchors.margins: -3
        radius: Appearance.settings.cardRadius + 1
        color: "transparent"
        border.width: 2
        border.color: Colors.primary
        opacity: root.selected ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Appearance.anim.fast
            }
        }
    }

    ThemeMockup {
        id: mockup
        width: parent.width
        height: Appearance.settings.themeCardHeight
        palette: root.shown?.palette ?? ({})
        scale: area.pressed ? 0.97 : 1

        Behavior on scale {
            NumberAnimation {
                duration: Appearance.anim.fast
            }
        }

        KeyTarget {
            id: cardKeys
            radius: Appearance.settings.cardRadius
            onActivated: root.picked(root.shown.variant)
        }
        MouseArea {
            id: area
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                cardKeys.byMouse();
                root.picked(root.shown.variant);
            }
        }
    }

    Row {
        id: label
        anchors.top: mockup.bottom
        anchors.topMargin: Appearance.spacing.sm
        width: parent.width
        spacing: Appearance.spacing.xs

        StyledText {
            width: parent.width - (active.visible ? active.width + parent.spacing : 0)
            text: root.theme.family
            font.weight: Appearance.font.weight.semibold
        }
        Icon {
            id: active
            visible: root.activeVariant !== ""
            icon: "\u{f012c}" // check
            color: Colors.primary
            font.pixelSize: Appearance.font.size.normal
        }
    }

    // Variant chips (hidden for single-variant themes).
    Flow {
        id: chips
        anchors.top: label.bottom
        anchors.topMargin: Appearance.spacing.xs
        width: parent.width
        spacing: Appearance.spacing.xs
        visible: root.theme.variants.length > 1

        Repeater {
            model: root.theme.variants.length > 1 ? root.theme.variants : []

            Rectangle {
                required property var modelData
                readonly property bool isSel: modelData.variant === root.selectedVariant
                width: chipText.implicitWidth + Appearance.spacing.sm * 2
                height: 20
                radius: height / 2
                color: isSel ? Colors.primary : (chipArea.containsMouse ? Colors.alpha(Colors.foreground, 0.12) : Colors.alpha(Colors.foreground, 0.06))

                StyledText {
                    id: chipText
                    anchors.centerIn: parent
                    // "Catppuccin Mocha" -> "Mocha"; fall back to the file name.
                    text: modelData.label.startsWith(root.theme.family + " ") ? modelData.label.slice(root.theme.family.length + 1) : (modelData.label === root.theme.family ? modelData.variant : modelData.label)
                    color: parent.isSel ? Colors.onAccent : Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small - 1
                }
                KeyTarget {
                    id: chipKeys
                    radius: height / 2
                    onActivated: root.picked(parent.modelData.variant)
                }
                MouseArea {
                    id: chipArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        chipKeys.byMouse();
                        root.picked(parent.modelData.variant);
                    }
                }
            }
        }
    }
}
