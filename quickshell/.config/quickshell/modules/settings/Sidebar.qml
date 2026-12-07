import QtQuick
import qs.components
import qs.config
import qs.services

// Settings sidebar: search field, then the sections (icon + name). With a
// query, the list shows matching settings instead ("Dark mode - Appearance").
Item {
    id: root

    // [{ id, name, icon, ready, keywords: [...] }]
    property var sections: []
    property string current: ""
    property alias query: search.text

    signal opened(string id)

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
                    ready: s.ready
                });
            for (const k of s.keywords ?? [])
                if (match(I18n.tr(k)) || match(k)) // i18n-dynamic: keywords
                    hits.push({
                        id: s.id,
                        title: I18n.tr(k), // i18n-dynamic: keywords
                        sub: s.name + soon,
                        icon: s.icon,
                        ready: s.ready
                    });
        }
        return hits;
    }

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
            anchors.left: glass.right
            anchors.leftMargin: Appearance.spacing.sm
            anchors.right: clear.left
            anchors.verticalCenter: parent.verticalCenter
            color: Colors.foreground
            selectionColor: Colors.alpha(Colors.primary, 0.4)
            font.family: Appearance.font.text
            font.pixelSize: Appearance.font.size.normal
            clip: true
            // Enter opens the first result.
            Keys.onReturnPressed: if (root.results.length > 0)
                root.opened(root.results[0].id)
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
            onClicked: search.text = ""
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

        delegate: Item {
            id: entry
            required property var modelData
            readonly property bool searching: root.query.trim() !== ""
            // Unbuilt sections are dimmed but still open (a "coming soon" page).
            readonly property bool ready: modelData.ready
            readonly property bool isCurrent: !searching && modelData.id === root.current

            width: list.width
            height: searching && modelData.sub ? Appearance.settings.sidebarRow + 8 : Appearance.settings.sidebarRow
            opacity: ready || isCurrent ? 1 : 0.45

            Rectangle {
                anchors.fill: parent
                radius: 9
                color: entry.isCurrent ? Colors.alpha(Colors.primary, 0.2) : (area.containsMouse ? Colors.alpha(Colors.foreground, 0.06) : "transparent")

                Behavior on color {
                    ColorAnimation {
                        duration: Appearance.anim.fast
                    }
                }
            }

            // Icon badge.
            Rectangle {
                id: badge
                anchors.left: parent.left
                anchors.leftMargin: Appearance.spacing.sm
                anchors.verticalCenter: parent.verticalCenter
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
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.opened(entry.modelData.id)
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
