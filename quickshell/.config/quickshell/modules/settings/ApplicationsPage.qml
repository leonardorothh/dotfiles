import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import qs.config
import qs.services

// Settings > Apps: which app opens what, and web apps (a website with its own
// launcher entry and window). Everything applies at once.
Column {
    id: root

    spacing: Appearance.spacing.xl

    readonly property var kinds: [
        { key: "browser", label: I18n.tr("Web browser"), category: "WebBrowser", bind: "app.browser" },
        { key: "terminal", label: I18n.tr("Terminal"), category: "TerminalEmulator", bind: "app.terminal" },
        { key: "fileManager", label: I18n.tr("File manager"), category: "FileManager", bind: "app.files" },
        { key: "textEditor", label: I18n.tr("Text editor"), category: "TextEditor", bind: "" },
        { key: "imageViewer", label: I18n.tr("Image viewer"), category: "Graphics", bind: "" },
        { key: "pdfViewer", label: I18n.tr("PDF viewer"), category: "Viewer", bind: "" },
        { key: "videoPlayer", label: I18n.tr("Video player"), category: "Player", bind: "" }
    ]

    readonly property var entries: DesktopEntries.applications.values.filter(e => !e.noDisplay)

    function _binary(command) {
        const first = String(command ?? "").trim().split(/\s+/)[0] ?? "";
        return first.split("/").pop();
    }
    function entriesOf(category) {
        return entries.filter(e => (e.categories ?? []).includes(category)).sort((a, b) => a.name.localeCompare(b.name));
    }
    // The entry whose program is the saved command, else the command itself.
    function currentName(kind) {
        const saved = Settings.apps[kind.key] ?? "";
        const match = entriesOf(kind.category).find(e => _binary((e.command ?? []).join(" ")) === _binary(saved));
        return match ? match.name : saved;
    }
    function choose(kind, entry) {
        Settings.apps[kind.key] = (entry.command ?? []).join(" ");
        setDefault.command = ["bash", Quickshell.shellDir + "/scripts/set-default-app.sh", kind.key, entry.id];
        setDefault.running = true;
        // The Hyprland binds read the command when they load.
        if (["browser", "terminal", "fileManager"].includes(kind.key))
            reload.restart();
    }

    Process {
        id: setDefault
        onExited: code => {
            if (code !== 0)
                console.warn("Apps: set-default-app.sh exited with", code);
        }
    }
    Timer {
        id: reload
        interval: 600
        onTriggered: Quickshell.execDetached(["hyprctl", "reload"])
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("Default apps")

        Repeater {
            model: root.kinds

            SettingRow {
                id: kindRow
                required property var modelData
                readonly property var choices: root.entriesOf(modelData.category)
                label: modelData.label
                // The shortcut that opens it, as the user has it.
                description: Input.shortcuts.find(s => s.id === modelData.bind && !s.disabled)?.keys ?? ""
                control: Dropdown {
                    tabStop: true
                    width: 240
                    popupHeight: 280
                    searchable: kindRow.choices.length > 8
                    enabled: kindRow.choices.length > 0
                    model: kindRow.choices.map(e => e.name)
                    current: root.currentName(kindRow.modelData)
                    onSelected: name => {
                        const entry = kindRow.choices.find(e => e.name === name);
                        if (entry)
                            root.choose(kindRow.modelData, entry);
                    }
                }
            }
        }
    }

    // ---- Web apps -----------------------------------------------------------

    readonly property string _webapp: Quickshell.shellDir + "/scripts/webapp.sh"
    property var webApps: []
    property string webError: ""

    Process {
        id: list
        running: true
        command: ["bash", root._webapp, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.webApps = JSON.parse(text);
                } catch (e) {
                    root.webApps = [];
                }
            }
        }
    }
    Process {
        id: change
        property bool adding: false
        stderr: StdioCollector {
            id: changeErrors
        }
        onExited: code => {
            root.webError = code === 0 ? "" : code === 2 ? I18n.tr("Use a name without slashes and a web address (https://…)") : I18n.tr("Could not change the web app");
            if (code === 0 && adding) {
                name.text = "";
                address.text = "";
                // Done: no field stays focused.
                if (name.inputFocus || address.inputFocus)
                    root.forceActiveFocus();
            }
            list.running = true;
        }
    }
    function add() {
        if (change.running || name.text.trim() === "" || address.text.trim() === "")
            return;
        change.adding = true;
        change.command = ["bash", _webapp, "add", name.text.trim(), address.text.trim()];
        change.running = true;
    }
    function remove(appName) {
        if (change.running)
            return;
        change.adding = false;
        change.command = ["bash", _webapp, "remove", appName];
        change.running = true;
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("Web apps")

        SettingRow {
            label: I18n.tr("Add a web app")
            description: I18n.tr("A website with its own launcher entry and window")
            below: Column {
                width: parent.width
                spacing: Appearance.spacing.sm

                Row {
                    spacing: Appearance.spacing.sm
                    TextField {
                        id: name
                        tabStop: true
                        width: 160
                        placeholder: I18n.tr("Name")
                        onAccepted: root.add()
                        onCanceled: root.forceActiveFocus()
                    }
                    TextField {
                        id: address
                        tabStop: true
                        width: 260
                        placeholder: "https://example.com"
                        onAccepted: root.add()
                        onCanceled: root.forceActiveFocus()
                    }
                    PillButton {
                        tabStop: true
                        anchors.verticalCenter: parent.verticalCenter
                        text: change.running && change.adding ? I18n.tr("Adding…") : I18n.tr("Add")
                        highlighted: true
                        enabled: !change.running && name.text.trim() !== "" && address.text.trim() !== ""
                        onClicked: root.add()
                    }
                }
                StyledText {
                    visible: text !== ""
                    text: root.webError
                    color: Colors.red
                    font.pixelSize: Appearance.font.size.small
                }
            }
        }

        Repeater {
            model: root.webApps

            SettingRow {
                required property var modelData
                icon: "\u{f059f}" // web
                label: modelData.name
                description: modelData.url
                control: PillButton {
                    tabStop: true
                    text: I18n.tr("Remove")
                    accent: Colors.red
                    onClicked: root.remove(modelData.name)
                }
            }
        }
    }
}
