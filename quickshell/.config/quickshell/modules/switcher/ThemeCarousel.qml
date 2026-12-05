import QtQuick
import qs.components
import qs.config
import qs.modules.settings
import qs.services
import "../../services/SwitcherLogic.js" as Logic

// Theme tab: one card per theme family, drawn with the palette of the chosen
// variant, and a chip per variant. Nothing changes until activate().
Item {
    id: root

    property alias instant: list.instant

    // Selection by name: a rescan replaces Theme.available.
    property string family: ""
    property string variant: ""
    readonly property int selected: Math.max(0, Theme.available.findIndex(t => t.name === family))
    readonly property var theme: Theme.available[selected] ?? null
    readonly property var variants: theme?.variants ?? []

    signal done

    function _startVariant(t) {
        return t ? Logic.variantFor(t.variants, Theme.mode, t.name === Theme.name ? Theme.variant : "") : "";
    }
    function _select(index) {
        const t = Theme.available[index];
        if (!t || t.name === family)
            return;
        family = t.name;
        variant = _startVariant(t);
    }
    // Select the applied theme.
    function reset() {
        family = Theme.name;
        variant = _startVariant(Theme.available.find(t => t.name === family));
        list.sync();
    }
    function move(delta) {
        _select(Logic.step(selected, delta, Theme.available.length));
    }
    function moveVariant(delta) {
        variant = Logic.stepVariant(variants, variant, delta);
    }
    function activate() {
        if (theme && Theme.set(theme.name, variant))
            done();
    }

    // The first scan may finish after the switcher opened.
    onVariantsChanged: if (theme && !variants.some(v => v.variant === variant)) {
        family = theme.name;
        variant = _startVariant(theme);
    }

    Carousel {
        id: list
        anchors.left: parent.left
        anchors.right: parent.right
        height: Appearance.switcher.itemHeight
        model: Theme.available
        selected: root.selected
        onMoveRequested: delta => root.move(delta)
        onFocusRequested: index => root._select(index)
        onActivated: root.activate()

        delegate: CarouselSlot {
            id: slot

            required property var modelData
            readonly property string shownVariant: selected ? root.variant : root._startVariant(modelData)

            ThemeMockup {
                anchors.fill: parent
                palette: slot.modelData.variants.find(v => v.variant === slot.shownVariant)?.palette ?? ({})
            }
            Rectangle {
                anchors.fill: parent
                radius: Appearance.settings.cardRadius - 2
                color: "transparent"
                border.width: 2
                border.color: Colors.primary
                visible: slot.selected
            }
        }
    }

    StyledText {
        id: caption
        anchors.top: list.bottom
        anchors.topMargin: Appearance.spacing.sm
        width: parent.width
        height: Appearance.switcher.captionHeight
        horizontalAlignment: Text.AlignHCenter
        text: (root.theme?.family ?? "") + (root.theme?.name === Theme.name && root.variant === Theme.variant ? " (current)" : "")
        font.weight: Appearance.font.weight.semibold
    }

    Row {
        anchors.top: caption.bottom
        anchors.topMargin: Appearance.spacing.xs
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Appearance.spacing.xs
        visible: root.variants.length > 1

        Repeater {
            model: root.variants

            Rectangle {
                required property var modelData
                readonly property bool isSel: modelData.variant === root.variant
                width: chipText.implicitWidth + Appearance.spacing.sm * 2
                height: Appearance.switcher.chipHeight
                radius: height / 2
                color: isSel ? Colors.primary : Colors.alpha(Colors.foreground, chipArea.containsMouse ? 0.12 : 0.06)

                StyledText {
                    id: chipText
                    anchors.centerIn: parent
                    text: Logic.shortLabel(root.theme?.family ?? "", parent.modelData.label, parent.modelData.variant)
                    color: parent.isSel ? Colors.onAccent : Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small
                }
                MouseArea {
                    id: chipArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.variant = parent.modelData.variant
                }
            }
        }
    }
}
