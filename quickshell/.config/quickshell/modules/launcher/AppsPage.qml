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

    // Session action waiting for the second Enter.
    property string armed: ""
    onQueryChanged: armed = ""

    function reset() {
        armed = "";
        list.reset();
    }
    function move(dx, dy) {
        list.move(dy);
    }
    function activate() {
        const entry = list.model[list.currentIndex];
        if (!entry)
            return;
        if (entry.action) {
            // Session actions ask for a second Enter, in the Actions tab.
            if (entry.action.confirm && armed !== entry.action.id) {
                armed = entry.action.id;
                return;
            }
            Actions.run(entry.action);
        } else {
            Apps.launch(entry);
        }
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
        // Apps first, then the shell's actions that match what was typed.
        model: Apps.query(root.query).concat(root.query.trim() ? Actions.query(root.query).map(a => ({
                    action: a,
                    name: a.name
                })) : [])

        delegate: LauncherRow {
            required property var modelData
            required property int index

            title: modelData.name
            subtitle: modelData.action ? (root.armed === modelData.action.id ? I18n.tr("Press Enter again to confirm") : I18n.tr("Action")) : modelData.genericName || modelData.comment || ""
            onClicked: {
                list.currentIndex = index;
                root.activate();
            }

            Item {
                width: Appearance.launcher.iconSize
                height: Appearance.launcher.iconSize

                AppIcon {
                    visible: !modelData.action
                    source: modelData.action ? "" : modelData.icon
                    fallback: "\u{f003b}" // apps
                    size: Appearance.launcher.iconSize
                }
                Icon {
                    anchors.centerIn: parent
                    visible: !!modelData.action
                    icon: modelData.action?.icon ?? ""
                    color: Colors.primary
                    font.pixelSize: Appearance.launcher.iconSize - 8
                }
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
