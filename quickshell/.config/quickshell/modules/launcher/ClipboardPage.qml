import QtQuick
import qs.components
import qs.config
import qs.services

// Clipboard tab: cliphist history, newest first. Images show a thumbnail.
// Enter copies the entry back, Delete removes it, "Clear all" wipes the
// history after an inline confirmation.
Item {
    id: root

    property string query: ""
    readonly property string placeholder: I18n.tr("Search clipboard...")
    property bool confirmWipe: false

    signal done

    function reset() {
        confirmWipe = false;
        list.reset();
    }
    function move(dx, dy) {
        list.move(dy);
    }
    function activate() {
        const entry = list.model[list.currentIndex];
        if (!entry)
            return;
        Clipboard.copy(entry);
        done();
    }
    // Delete key. Returns true when an entry was removed.
    function removeCurrent() {
        const entry = list.model[list.currentIndex];
        if (!entry)
            return false;
        const i = list.currentIndex;
        Clipboard.remove(entry);
        list.currentIndex = Math.min(i, list.count - 1);
        return true;
    }

    implicitWidth: Appearance.launcher.width
    implicitHeight: Appearance.launcher.listHeight

    Timer {
        id: confirmTimer
        interval: Config.power.confirmSeconds * 1000
        onTriggered: root.confirmWipe = false
    }

    // Count + clear all.
    Item {
        id: toolbar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Appearance.spacing.lg
        anchors.rightMargin: Appearance.spacing.md
        height: 34

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: Clipboard.entries.length + (Clipboard.entries.length === 1 ? " item" : " items")
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small
        }
        PillButton {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            implicitHeight: 26
            icon: "\u{f0a7a}" // trash-can-outline
            text: root.confirmWipe ? I18n.tr("Confirm") : I18n.tr("Clear all")
            highlighted: root.confirmWipe
            accent: Colors.red
            enabled: Clipboard.entries.length > 0
            onClicked: {
                if (root.confirmWipe) {
                    confirmTimer.stop();
                    root.confirmWipe = false;
                    Clipboard.wipe();
                } else {
                    root.confirmWipe = true;
                    confirmTimer.restart();
                }
            }
        }
    }

    LauncherList {
        id: list
        anchors.top: toolbar.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Appearance.spacing.sm
        anchors.rightMargin: Appearance.spacing.sm
        model: Clipboard.query(root.query)

        delegate: LauncherRow {
            id: row
            required property var modelData
            required property int index

            leadingWidth: modelData.image ? 72 : Appearance.launcher.iconSize
            title: modelData.image ? I18n.tr("Image") : modelData.text.replace(/\s+/g, " ").trim()
            subtitle: modelData.image ? modelData.kind.toUpperCase() + "  ·  " + modelData.width + "×" + modelData.height : ""
            onClicked: {
                list.currentIndex = index;
                root.activate();
            }

            // Thumbnail for images, a paste glyph for text.
            Item {
                width: row.leadingWidth
                height: Appearance.launcher.rowHeight - 10

                Image {
                    id: thumb
                    anchors.centerIn: parent
                    width: parent.width
                    height: parent.height
                    visible: row.modelData.image && status === Image.Ready
                    // Loaded only after the decode script has run (thumbRun > 0);
                    // the query forces a retry after each run.
                    source: row.modelData.image && Clipboard.thumbRun > 0 ? Clipboard.thumbnail(row.modelData.id) + "?" + Clipboard.thumbRun : ""
                    sourceSize.width: 144
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: false
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: Appearance.launcher.iconSize
                    height: width
                    radius: width / 2
                    visible: !thumb.visible
                    color: Colors.alpha(Colors.primary, 0.18)

                    Icon {
                        anchors.centerIn: parent
                        icon: row.modelData.image ? "\u{f02e9}" : "\u{f0192}" // image / content-paste
                        color: Colors.primary
                    }
                }
            }

            trailing: IconButton {
                visible: row.hovered || row.selected
                size: 28
                icon: "\u{f09e7}" // delete-outline
                color: Colors.foregroundMuted
                onClicked: {
                    list.currentIndex = row.index;
                    root.removeCurrent();
                }
            }
        }
    }

    StyledText {
        anchors.centerIn: list
        visible: list.count === 0
        text: Clipboard.entries.length === 0 ? I18n.tr("Clipboard history is empty") : I18n.tr("Nothing matches “%1”").arg(root.query)
        color: Colors.foregroundMuted
    }
}
