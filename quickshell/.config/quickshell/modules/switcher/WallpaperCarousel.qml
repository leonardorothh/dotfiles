import QtQuick
import qs.components
import qs.config
import qs.services
import "../../services/SwitcherLogic.js" as Logic

// Wallpaper tab: thumbnails from the wallpaper folder; the selected one also
// loads the original image. Nothing changes until activate().
Item {
    id: root

    property int selected: 0
    property alias instant: list.instant

    readonly property int count: Wallpaper.count
    readonly property string selectedPath: count > 0 ? (Wallpaper.model.get(selected, "filePath") ?? "") : ""
    readonly property string caption: {
        if (Wallpaper.busy)
            return I18n.tr("Applying…");
        const name = selectedPath.split("/").pop().replace(/\.[^.]+$/, "");
        return selectedPath !== "" && selectedPath === Wallpaper.current ? I18n.tr("%1 (current)").arg(name) : name;
    }

    signal done

    // Select the wallpaper on screen.
    function reset() {
        let i = 0;
        for (let n = 0; n < count; n++) {
            if (Wallpaper.model.get(n, "filePath") === Wallpaper.current) {
                i = n;
                break;
            }
        }
        selected = i;
        list.sync();
    }
    function move(delta) {
        selected = Logic.step(selected, delta, count);
    }
    function moveVariant(delta) {
    }
    // Apply the selection. While a render runs nothing is accepted and the
    // switcher stays open.
    function activate() {
        if (Wallpaper.busy || selectedPath === "")
            return;
        Wallpaper.apply(selectedPath);
        done();
    }

    onCountChanged: selected = Logic.step(selected, 0, count)

    Carousel {
        id: list
        anchors.left: parent.left
        anchors.right: parent.right
        height: Appearance.switcher.itemHeight
        model: Wallpaper.model
        selected: root.selected
        onMoveRequested: delta => root.move(delta)
        onFocusRequested: index => root.selected = index
        onActivated: root.activate()

        delegate: CarouselSlot {
            id: slot

            required property string filePath

            Cover {
                // Thumbnail first, the original if it is missing.
                property int failedRun: -1
                readonly property bool useOriginal: failedRun === Wallpaper.thumbRun
                anchors.fill: parent
                source: useOriginal ? "file://" + slot.filePath : Wallpaper.thumbnail(slot.filePath)
                onStatusChanged: if (status === Image.Error && !useOriginal)
                    failedRun = Wallpaper.thumbRun
                radius: Appearance.rounding.large
                fallbackIcon: "\u{f02e9}" // image
            }

            // Sharp version over the thumbnail once it has loaded.
            Loader {
                anchors.fill: parent
                active: slot.selected
                sourceComponent: Cover {
                    source: "file://" + slot.filePath
                    radius: Appearance.rounding.large
                    opacity: status === Image.Ready ? 1 : 0
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: Appearance.rounding.large
                color: "transparent"
                border.width: 2
                border.color: Colors.primary
                visible: slot.selected
            }
        }
    }

    StyledText {
        anchors.top: list.bottom
        anchors.topMargin: Appearance.spacing.sm
        width: parent.width
        height: Appearance.switcher.captionHeight
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideMiddle
        visible: root.count > 0
        text: root.caption
        color: Colors.foregroundMuted
    }

    StyledText {
        anchors.fill: list
        visible: root.count === 0
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.WrapAnywhere
        text: I18n.tr("No images in %1").arg(Config.wallpaper.directory)
        color: Colors.foregroundMuted
    }
}
