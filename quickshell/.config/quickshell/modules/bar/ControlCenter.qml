import QtQuick
import qs.components
import qs.config
import qs.services

// The expanded island: header with tab icons, the current tab, and the
// workspace footer. Its height follows the current tab, so the island
// morphs when switching tabs.
Item {
    id: root

    // Tabs in header order. `ready: false` tabs are shown dimmed and cannot
    // be opened yet (later slices).
    readonly property var tabs: [
        {
            name: "Overview",
            icon: "\u{f056e}", // view-dashboard
            ready: true
        },
        {
            name: "General",
            icon: "\u{f062e}", // tune
            ready: true
        },
        {
            name: "Focus",
            icon: "\u{f051b}", // timer-outline
            ready: true
        },
        {
            name: "System",
            icon: "\u{f012a}", // chart-line
            ready: true
        },
        {
            name: "Power",
            icon: "\u{f0425}", // power
            ready: true
        }
    ]

    property int current: 0
    // Is the control center on screen? Set by the island.
    property bool shown: false
    // Indexed like `tabs`; null for tabs not built yet.
    readonly property var pages: [overview, general, focusTab, system, powerTab]
    readonly property Item currentPage: pages[current] ?? overview

    // Width follows the current tab too (Overview is wider than General).
    implicitWidth: currentPage.implicitWidth
    implicitHeight: Appearance.island.headerHeight + currentPage.implicitHeight + Appearance.island.footerHeight

    // Header: tab icons with a sliding accent highlight.
    Item {
        id: header
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: tabRow.implicitWidth
        height: Appearance.island.headerHeight

        Rectangle {
            // `count` makes the binding re-run once the delegates exist.
            readonly property Item target: tabRepeater.count > 0 ? tabRepeater.itemAt(root.current) : null
            anchors.verticalCenter: parent.verticalCenter
            x: target?.x ?? 0
            width: target?.width ?? 0
            height: 30
            radius: height / 2
            color: Colors.alpha(Colors.primary, 0.18)

            Behavior on x {
                NumberAnimation {
                    duration: Appearance.anim.normal
                    easing.type: Appearance.anim.curve
                }
            }
        }

        Row {
            id: tabRow
            anchors.verticalCenter: parent.verticalCenter
            spacing: Appearance.spacing.sm

            Repeater {
                id: tabRepeater
                model: root.tabs

                IconButton {
                    required property var modelData
                    required property int index
                    size: 30
                    width: 44
                    icon: modelData.icon
                    enabled: modelData.ready
                    color: index === root.current ? Colors.primary : Colors.foregroundMuted
                    onClicked: root.current = index
                }
            }
        }
    }

    // Settings window (gear, right of the tabs).
    signal settingsRequested

    IconButton {
        anchors.right: parent.right
        anchors.rightMargin: Appearance.spacing.md
        anchors.verticalCenter: header.verticalCenter
        size: 30
        icon: "\u{f0493}" // cog
        color: Colors.foregroundMuted
        onClicked: root.settingsRequested()
    }

    // Pages: all laid out, only the current one visible (crossfade).
    Item {
        id: pageArea
        anchors.top: header.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.currentPage.implicitHeight

        IslandView {
            active: root.current === 0
            anchors.top: parent.top
            OverviewTab {
                id: overview
            }
        }
        IslandView {
            active: root.current === 1
            anchors.top: parent.top
            GeneralTab {
                id: general
            }
        }
        IslandView {
            active: root.current === 2
            anchors.top: parent.top
            FocusTab {
                id: focusTab
            }
        }
        IslandView {
            active: root.current === 3
            anchors.top: parent.top
            SystemTab {
                id: system
                active: root.shown && root.current === 3
            }
        }
        IslandView {
            active: root.current === 4
            anchors.top: parent.top
            PowerTab {
                id: powerTab
            }
        }
    }

    // Footer: workspaces.
    Item {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: Appearance.island.footerHeight

        WorkspaceDots {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -3
        }
    }
}
