import QtQuick
import qs.components
import qs.config
import qs.services

// Settings sidebar: search field, then the sections (icon + name). With a
// query, the list shows matching settings instead ("Dark mode - Appearance").
Item {
    id: root

    // [{ id, name, icon, group, ready, keywords: [...], at: {keyword: label} }]
    property var sections: []
    // (section, keyword) -> the labels on its page to go to.
    property var targetOf: (section, keyword) => ""
    property string current: ""
    property alias query: search.text

    // `label`: the setting on that page to go to ("" = the top of the page).
    signal opened(string id, string label)

    // The section list has the keyboard (Up/Down change section).
    readonly property bool listFocused: list.activeFocus

    // Result the keyboard is on.
    property int picked: 0
    onQueryChanged: picked = 0
    function openResult(index) {
        const r = results[index];
        if (!r)
            return;
        picked = index;
        opened(r.id, r.target);
    }

    // Sections whose name or keywords match every word of the query (case
    // and accents ignored). Unbuilt sections are found too, marked "soon".
    readonly property var results: {
        const norm = t => t.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();
        const q = norm(query.trim());
        if (!q)
            return [];
        const words = q.split(/\s+/);
        const match = t => words.every(w => norm(t).includes(w));
        const hits = [];
        for (const s of sections) {
            const soon = s.ready ? "" : " (" + I18n.tr("soon") + ")";
            // `aliases` (other words, Portuguese names) find the section itself.
            if (match(s.name) || (s.aliases ?? []).some(match))
                hits.push({
                    id: s.id,
                    title: s.name,
                    sub: s.ready ? "" : I18n.tr("Coming soon"),
                    icon: s.icon,
                    ready: s.ready,
                    target: ""
                });
            for (const k of s.keywords ?? [])
                if (match(I18n.tr(k)) || match(k)) // i18n-dynamic: keywords
                    hits.push({
                        id: s.id,
                        title: I18n.tr(k), // i18n-dynamic: keywords
                        sub: s.name + soon,
                        icon: s.icon,
                        ready: s.ready,
                        target: root.targetOf(s, k)
                    });
        }
        return hits;
    }

    // A section opened from elsewhere (a link, a keybind) is scrolled into view.
    function reveal() {
        const at = sections.findIndex(s => s.id === current);
        if (at >= 0 && query.trim() === "")
            list.positionViewAtIndex(at, ListView.Contain);
    }
    onCurrentChanged: Qt.callLater(reveal)
    onHeightChanged: Qt.callLater(reveal)

    function focusSearch() {
        search.forceActiveFocus();
    }

    // Search field.
    Rectangle {
        id: field
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 32
        radius: 9
        color: Colors.alpha(Colors.foreground, 0.07)
        border.width: search.activeFocus ? 1 : 0
        border.color: Colors.alpha(Colors.primary, 0.6)

        Icon {
            id: glass
            anchors.left: parent.left
            anchors.leftMargin: Appearance.spacing.sm + 2
            anchors.verticalCenter: parent.verticalCenter
            icon: "\u{f0349}" // magnify
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.normal + 1
        }

        TextInput {
            id: search
            activeFocusOnTab: true
            anchors.left: glass.right
            anchors.leftMargin: Appearance.spacing.sm
            anchors.right: clear.left
            anchors.verticalCenter: parent.verticalCenter
            color: Colors.foreground
            selectionColor: Colors.alpha(Colors.primary, 0.4)
            font.family: Appearance.font.text
            font.pixelSize: Appearance.font.size.normal
            clip: true
            // Enter opens the picked result; Up and Down pick another.
            Keys.onReturnPressed: root.openResult(root.picked)
            Keys.onEnterPressed: root.openResult(root.picked)
            Keys.onDownPressed: {
                if (root.query.trim() === "") {
                    list.forceActiveFocus();
                    return;
                }
                root.picked = Math.min(root.results.length - 1, root.picked + 1);
                list.positionViewAtIndex(root.picked, ListView.Contain);
            }
            Keys.onUpPressed: {
                root.picked = Math.max(0, root.picked - 1);
                list.positionViewAtIndex(root.picked, ListView.Contain);
            }
            Keys.onEscapePressed: event => {
                if (text !== "")
                    text = "";
                else
                    event.accepted = false;
            }

            StyledText {
                anchors.fill: parent
                visible: search.text === ""
                text: I18n.tr("Search Settings")
                color: Colors.foregroundMuted
            }
        }

        IconButton {
            id: clear
            anchors.right: parent.right
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            size: 22
            iconSize: Appearance.font.size.small + 1
            visible: search.text !== ""
            icon: "\u{f0156}" // close
            color: Colors.foregroundMuted
            onClicked: {
                search.text = "";
                search.forceActiveFocus();
            }
        }
    }

    ListView {
        id: list
        anchors.top: field.bottom
        anchors.topMargin: Appearance.spacing.md
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: root.query.trim() ? root.results : root.sections
        // One Tab stop: Up and Down walk the sections (or the results).
        activeFocusOnTab: true
        keyNavigationEnabled: false
        Keys.onPressed: event => {
            const step = event.key === Qt.Key_Down ? 1 : event.key === Qt.Key_Up ? -1 : 0;
            if (root.query.trim() !== "") {
                if (step !== 0)
                    root.picked = Math.max(0, Math.min(root.results.length - 1, root.picked + step));
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                    root.openResult(root.picked);
                else
                    return;
            } else {
                if (step === 0)
                    return;
                const at = root.sections.findIndex(s => s.id === root.current);
                const next = root.sections[Math.max(0, Math.min(root.sections.length - 1, at + step))];
                root.opened(next.id, "");
            }
            event.accepted = true;
        }

        delegate: Item {
            id: entry
            required property var modelData
            required property int index
            // A new group of sections starts a little lower.
            readonly property int gap: !searching && index > 0 && modelData.group !== root.sections[index - 1]?.group ? Appearance.spacing.sm + 2 : 0
            readonly property bool searching: root.query.trim() !== ""
            // Unbuilt sections are dimmed but still open (a "coming soon" page).
            readonly property bool ready: modelData.ready
            readonly property bool isCurrent: searching ? index === root.picked : modelData.id === root.current

            width: list.width
            height: (searching && modelData.sub ? Appearance.settings.sidebarRow + 8 : Appearance.settings.sidebarRow) + gap
            opacity: ready || isCurrent ? 1 : 0.45

            Rectangle {
                anchors.fill: parent
                anchors.topMargin: entry.gap
                radius: 9
                color: entry.isCurrent ? Colors.alpha(Colors.primary, 0.2) : (area.containsMouse ? Colors.alpha(Colors.foreground, 0.06) : "transparent")
                border.width: entry.isCurrent && list.activeFocus ? 2 : 0
                border.color: Colors.alpha(Colors.primary, 0.8)

                Behavior on color {
                    ColorAnimation {
                        duration: Appearance.anim.fast
                    }
                }
            }

            Rectangle {
                visible: entry.gap > 0
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Appearance.spacing.sm
                anchors.rightMargin: Appearance.spacing.sm
                y: Math.round(entry.gap / 2) - 1
                height: 1
                color: Colors.alpha(Colors.border, 0.45)
            }

            // Icon badge.
            Rectangle {
                id: badge
                anchors.left: parent.left
                anchors.leftMargin: Appearance.spacing.sm
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: entry.gap / 2
                width: 24
                height: 24
                radius: 7
                color: entry.isCurrent ? Colors.primary : Colors.alpha(Colors.foreground, 0.1)

                Icon {
                    anchors.centerIn: parent
                    icon: entry.modelData.icon
                    color: entry.isCurrent ? Colors.onAccent : Colors.foreground
                    font.pixelSize: Appearance.font.size.normal + 1
                }
            }

            Column {
                anchors.left: badge.right
                anchors.leftMargin: Appearance.spacing.sm + 2
                anchors.right: parent.right
                anchors.rightMargin: Appearance.spacing.sm
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: entry.gap / 2

                StyledText {
                    width: parent.width
                    text: entry.searching ? entry.modelData.title : entry.modelData.name
                    font.pixelSize: Appearance.font.size.normal
                    font.weight: entry.isCurrent ? Appearance.font.weight.semibold : Appearance.font.weight.medium
                }
                StyledText {
                    width: parent.width
                    visible: entry.searching && entry.modelData.sub !== ""
                    text: entry.modelData.sub ?? ""
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small - 1
                }
            }

            MouseArea {
                id: area
                anchors.fill: parent
                anchors.topMargin: entry.gap
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: entry.searching ? root.openResult(entry.index) : root.opened(entry.modelData.id, "")
            }
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Appearance.spacing.lg
            visible: root.query.trim() !== "" && root.results.length === 0
            text: I18n.tr("No results")
            color: Colors.foregroundMuted
        }
    }
}
