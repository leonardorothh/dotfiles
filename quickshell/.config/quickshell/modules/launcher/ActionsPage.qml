import QtQuick
import qs.components
import qs.config
import qs.services

// Actions tab: everything the shell can do, searchable. A line that starts with
// a number is a reminder ("15 tea is ready"). Reboot, power off and log out
// ask for a second Enter.
Item {
    id: root

    property string query: ""
    // Opened to set a reminder (SUPER+CTRL+R).
    property bool reminding: false
    readonly property string placeholder: reminding ? I18n.tr("Minutes and message, e.g. 15 tea is ready") : I18n.tr("Search actions...")

    property string armed: ""
    onQueryChanged: armed = ""

    signal done

    function reset() {
        armed = "";
        list.reset();
    }
    function move(dx, dy) {
        armed = "";
        list.move(dy);
    }
    function activate() {
        const action = list.model[list.currentIndex];
        if (!action)
            return;
        if (action.confirm && armed !== action.id) {
            armed = action.id;
            return;
        }
        Actions.run(action);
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
        model: {
            const reminder = Actions.reminderFrom(root.query);
            if (reminder)
                return [reminder];
            return root.reminding && root.query.trim() === "" ? Actions.reminderRows : Actions.query(root.query);
        }

        delegate: LauncherRow {
            required property var modelData
            required property int index

            title: modelData.name
            subtitle: root.armed === modelData.id ? I18n.tr("Press Enter again to confirm") : (modelData.subtitle ?? "")
            onClicked: {
                list.currentIndex = index;
                root.activate();
            }

            Item {
                width: Appearance.launcher.iconSize
                height: Appearance.launcher.iconSize

                Icon {
                    anchors.centerIn: parent
                    icon: modelData.icon
                    color: Colors.primary
                    font.pixelSize: Appearance.launcher.iconSize - 8
                }
            }
        }
    }

    StyledText {
        anchors.centerIn: parent
        visible: list.count === 0
        text: root.reminding ? I18n.tr("Start with the minutes") : I18n.tr("No actions match “%1”").arg(root.query)
        color: Colors.foregroundMuted
    }
}
