import QtQuick
import qs.components
import qs.config
import qs.services

// Apps tab: desktop entries, most used first; fuzzy search by name,
// generic name, comment and keywords.
Item {
    id: root

    property string query: ""
    readonly property string placeholder: I18n.tr("Search apps...")

    signal done

    function reset() {
        list.reset();
    }
    function move(dx, dy) {
        list.move(dy);
    }
    function activate() {
        const entry = list.model[list.currentIndex];
        if (!entry)
            return;
        Apps.launch(entry);
        done();
    }
    function removeCurrent() {
        return false;
    }

    implicitWidth: Appearance.launcher.width
    implicitHeight: Appearance.launcher.listHeight

    LauncherList {
        id: list
        anchors.fill: parent
        anchors.leftMargin: Appearance.spacing.sm
        anchors.rightMargin: Appearance.spacing.sm
        model: Apps.query(root.query)

        delegate: LauncherRow {
            required property var modelData
            required property int index

            title: modelData.name
            subtitle: modelData.genericName || modelData.comment || ""
            onClicked: {
                list.currentIndex = index;
                root.activate();
            }

            AppIcon {
                source: modelData.icon
                fallback: "\u{f003b}" // apps
                size: Appearance.launcher.iconSize
            }
        }
    }

    StyledText {
        anchors.centerIn: parent
        visible: list.count === 0
        text: I18n.tr("No apps match “%1”").arg(root.query)
        color: Colors.foregroundMuted
    }
}
