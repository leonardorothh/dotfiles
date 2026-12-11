import QtQuick
import qs.components
import qs.config
import qs.services

// The launcher, shown by the island in its "launcher" mode: a search field,
// a tab strip (Apps, Calculator, Emoji, Clipboard, Actions) and the current
// page.
// The search field keeps keyboard focus; every key is routed from it:
//   Tab / Shift+Tab  switch tab        Up / Down  move the selection
//   Left / Right     switch tab (move in the Emoji grid)
//   Enter            run / copy
//   Delete           remove (Clipboard / Calculator history, at the end of the text)
//   Esc              close
Item {
    id: root

    readonly property var tabs: [
        {
            name: "Apps",
            icon: "\u{f003b}" // apps
        },
        {
            name: "Calculator",
            icon: "\u{f00ec}" // calculator
        },
        {
            name: "Emoji",
            icon: "\u{f01f5}" // emoticon-happy-outline
        },
        {
            name: "Clipboard",
            icon: "\u{f014c}" // clipboard-outline
        },
        {
            name: "Actions",
            icon: "\u{f0241}" // flash
        }
    ]
    readonly property var pages: [appsPage, calcPage, emojiPage, clipboardPage, actionsPage]
    property int current: 0
    readonly property Item currentPage: pages[current] ?? appsPage

    signal closeRequested

    // Called by the island every time the launcher opens. Tab 5 is the
    // Actions tab asking for a reminder.
    function open(tab) {
        actionsPage.reminding = tab === 5;
        current = tab === 5 ? 4 : (tab ?? 0);
        search.text = "";
        Clipboard.refresh();
        for (const p of pages)
            p.reset();
        search.forceActiveFocus();
    }
    function switchTab(delta) {
        selectTab((current + delta + tabs.length) % tabs.length);
    }
    function selectTab(i) {
        actionsPage.reminding = false;
        current = i;
        search.text = "";
        currentPage.reset();
        search.forceActiveFocus();
    }

    implicitWidth: Appearance.launcher.width
    implicitHeight: Appearance.launcher.searchHeight + Appearance.launcher.tabsHeight + Appearance.launcher.listHeight + Appearance.spacing.sm

    // Search field.
    Item {
        id: searchRow
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: Appearance.launcher.searchHeight

        Icon {
            id: magnifier
            anchors.left: parent.left
            anchors.leftMargin: Appearance.spacing.xl
            anchors.verticalCenter: parent.verticalCenter
            icon: "\u{f0349}" // magnify
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.large + 2
        }

        TextInput {
            id: search
            anchors.left: magnifier.right
            anchors.leftMargin: Appearance.spacing.md
            anchors.right: parent.right
            anchors.rightMargin: Appearance.spacing.xl
            anchors.verticalCenter: parent.verticalCenter
            color: Colors.foreground
            selectionColor: Colors.alpha(Colors.primary, 0.4)
            selectedTextColor: Colors.foreground
            font.family: Appearance.font.text
            font.pixelSize: Appearance.font.size.large
            renderType: Text.NativeRendering
            clip: true
            focus: true

            Keys.onPressed: event => {
                const page = root.currentPage;
                switch (event.key) {
                case Qt.Key_Tab:
                    root.switchTab(1);
                    break;
                case Qt.Key_Backtab:
                    root.switchTab(-1);
                    break;
                case Qt.Key_Up:
                    page.move(0, -1);
                    break;
                case Qt.Key_Down:
                    page.move(0, 1);
                    break;
                case Qt.Key_Left:
                case Qt.Key_Right:
                    // The emoji grid moves sideways; elsewhere the arrows
                    // switch tabs (the text cursor does not move with them).
                    if (page === emojiPage)
                        page.move(event.key === Qt.Key_Left ? -1 : 1, 0);
                    else
                        root.switchTab(event.key === Qt.Key_Left ? -1 : 1);
                    break;
                case Qt.Key_Return:
                case Qt.Key_Enter:
                    page.activate();
                    break;
                case Qt.Key_Escape:
                    root.closeRequested();
                    break;
                case Qt.Key_Delete:
                    if (cursorPosition < length || !page.removeCurrent())
                        return;
                    break;
                default:
                    return;
                }
                event.accepted = true;
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                visible: search.text === ""
                text: root.currentPage.placeholder
                color: Colors.foregroundMuted
                font.pixelSize: Appearance.font.size.large
                font.weight: Appearance.font.weight.regular
            }
        }

        Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: Colors.alpha(Colors.border, 0.6)
        }
    }

    // Tab strip with a sliding accent highlight.
    Item {
        id: tabStrip
        anchors.top: searchRow.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: tabRow.implicitWidth
        height: Appearance.launcher.tabsHeight

        Rectangle {
            readonly property Item target: tabRepeater.count > 0 ? tabRepeater.itemAt(root.current) : null
            anchors.verticalCenter: parent.verticalCenter
            x: target?.x ?? 0
            width: target?.width ?? 0
            height: 26
            radius: height / 2
            color: Colors.alpha(Colors.primary, 0.18)

            Behavior on x {
                NumberAnimation {
                    duration: Appearance.anim.normal
                    easing.type: Appearance.anim.curve
                }
            }
            Behavior on width {
                NumberAnimation {
                    duration: Appearance.anim.normal
                    easing.type: Appearance.anim.curve
                }
            }
        }

        Row {
            id: tabRow
            anchors.verticalCenter: parent.verticalCenter
            spacing: Appearance.spacing.xs

            Repeater {
                id: tabRepeater
                model: root.tabs

                Item {
                    id: tab
                    required property var modelData
                    required property int index
                    readonly property bool active: index === root.current
                    readonly property color tint: active ? Colors.primary : Colors.foregroundMuted

                    implicitWidth: tabContent.implicitWidth + Appearance.spacing.md * 2
                    implicitHeight: 26

                    Row {
                        id: tabContent
                        anchors.centerIn: parent
                        spacing: Appearance.spacing.xs + 2

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            icon: tab.modelData.icon
                            color: tab.tint
                            font.pixelSize: Appearance.font.size.normal + 1
                        }
                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: I18n.tr(tab.modelData.name) // i18n-dynamic: launcher tabs
                            color: tab.tint
                            font.pixelSize: Appearance.font.size.small + 1
                            font.weight: Appearance.font.weight.semibold
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectTab(tab.index)
                    }
                }
            }
        }
    }

    // Pages: all laid out, only the current one visible (crossfade).
    Item {
        anchors.top: tabStrip.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: Appearance.launcher.listHeight

        AppsPage {
            id: appsPage
            anchors.fill: parent
            query: root.current === 0 ? search.text : ""
            visible: opacity > 0
            opacity: root.current === 0 ? 1 : 0
            onDone: root.closeRequested()
            Behavior on opacity { NumberAnimation { duration: Appearance.anim.fast } }
        }
        CalcPage {
            id: calcPage
            anchors.fill: parent
            query: root.current === 1 ? search.text : ""
            visible: opacity > 0
            opacity: root.current === 1 ? 1 : 0
            onDone: root.closeRequested()
            Behavior on opacity { NumberAnimation { duration: Appearance.anim.fast } }
        }
        EmojiPage {
            id: emojiPage
            anchors.fill: parent
            query: root.current === 2 ? search.text : ""
            visible: opacity > 0
            opacity: root.current === 2 ? 1 : 0
            onDone: root.closeRequested()
            Behavior on opacity { NumberAnimation { duration: Appearance.anim.fast } }
        }
        ClipboardPage {
            id: clipboardPage
            anchors.fill: parent
            query: root.current === 3 ? search.text : ""
            visible: opacity > 0
            opacity: root.current === 3 ? 1 : 0
            onDone: root.closeRequested()
            Behavior on opacity { NumberAnimation { duration: Appearance.anim.fast } }
        }
        ActionsPage {
            id: actionsPage
            anchors.fill: parent
            query: root.current === 4 ? search.text : ""
            visible: opacity > 0
            opacity: root.current === 4 ? 1 : 0
            onDone: root.closeRequested()
            Behavior on opacity { NumberAnimation { duration: Appearance.anim.fast } }
        }
    }
}
