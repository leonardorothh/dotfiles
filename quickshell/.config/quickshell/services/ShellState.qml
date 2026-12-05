pragma Singleton

import QtQuick
import Quickshell

// Shell-wide toggles that belong to the shell itself (not to a system
// service). Kept across config reloads; reset when the shell restarts.
Singleton {
    id: root

    // System tray item whose menu is open in the Overview tab, or null.
    // Shared so Esc and closing the island can dismiss the menu.
    property var trayMenuItem: null

    // Settings window: open flag, current section and back/forward history.
    // Kept across reloads so editing the settings QML keeps it open.
    property alias settingsOpen: persist.settingsOpen
    property alias settingsSection: persist.settingsSection
    property var settingsBack: []
    property var settingsForward: []

    function navigateSettings(id) {
        if (id === settingsSection)
            return;
        settingsBack = settingsBack.concat([settingsSection]);
        settingsForward = [];
        settingsSection = id;
    }
    function settingsGoBack() {
        if (settingsBack.length === 0)
            return;
        settingsForward = [settingsSection].concat(settingsForward);
        settingsSection = settingsBack[settingsBack.length - 1];
        settingsBack = settingsBack.slice(0, -1);
    }
    function settingsGoForward() {
        if (settingsForward.length === 0)
            return;
        settingsBack = settingsBack.concat([settingsSection]);
        settingsSection = settingsForward[0];
        settingsForward = settingsForward.slice(1);
    }

    // A control center action handed over to another window (a tray app, a
    // notification action): the control center closes.
    signal dashboardDismissed

    // The dock asks the island of its screen to open the launcher (Bar.qml).
    signal launcherRequested(var screen)

    PersistentProperties {
        id: persist
        reloadableId: "shellState"
        property bool settingsOpen: false
        property string settingsSection: "appearance"
    }
}
