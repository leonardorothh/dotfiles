import QtQuick
import qs.components
import qs.config
import qs.services

// Calculator tab: the search field is the expression, the result updates
// while typing. Enter copies the result (or the selected history row).
Item {
    id: root

    property string query: ""
    readonly property string placeholder: I18n.tr("Type an expression...")
    readonly property var result: Calc.evaluate(query)
    readonly property string resultText: result.ok ? Calc.format(result.value) : ""

    signal done

    function reset() {
        history.currentIndex = -1;
        history.positionViewAtBeginning();
    }
    function move(dx, dy) {
        history.move(dy);
    }
    function activate() {
        if (history.currentIndex >= 0) {
            Clipboard.copyText(Calc.history[history.currentIndex].result);
        } else if (result.ok) {
            Calc.remember(query.trim(), resultText);
            Clipboard.copyText(resultText);
        } else {
            return;
        }
        done();
    }
    // Delete key: removes the selected history row.
    function removeCurrent() {
        const i = history.currentIndex;
        if (i < 0)
            return false;
        // The new model resets the selection to the live result.
        Calc.forget(i);
        return true;
    }

    implicitWidth: Appearance.launcher.width
    implicitHeight: Appearance.launcher.listHeight

    // Live result.
    Item {
        id: display
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Appearance.spacing.lg
        height: 96

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            spacing: Appearance.spacing.xs

            StyledText {
                width: parent.width
                text: root.query.trim() === "" ? "12 * (3 + 4)   2^10   15% * 80   sqrt(2)" : root.query
                color: Colors.foregroundMuted
                font.pixelSize: Appearance.font.size.normal
            }
            StyledText {
                width: parent.width
                text: root.query.trim() === "" ? "= 0" : (root.result.ok ? "= " + root.resultText : I18n.tr("Invalid expression"))
                color: root.result.ok || root.query.trim() === "" ? Colors.foreground : Colors.red
                opacity: root.query.trim() === "" ? 0.35 : 1
                font.family: Appearance.font.display
                font.pixelSize: Appearance.island.clockSize
                font.weight: Appearance.font.weight.semibold
            }
            StyledText {
                text: root.result.ok ? I18n.tr("Enter copies the result") : " "
                color: Colors.foregroundMuted
                font.pixelSize: Appearance.font.size.small
                font.weight: Appearance.font.weight.regular
            }
        }
    }

    // History title + clear.
    Item {
        id: historyTitle
        anchors.top: display.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Appearance.spacing.lg
        anchors.rightMargin: Appearance.spacing.md
        height: 26
        visible: Calc.history.length > 0

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("History")
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small
            font.weight: Appearance.font.weight.semibold
        }
        PillButton {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            implicitHeight: 24
            icon: "\u{f0a7a}" // trash-can-outline
            text: I18n.tr("Clear")
            onClicked: Calc.clearHistory()
        }
    }

    LauncherList {
        id: history
        anchors.top: historyTitle.bottom
        anchors.topMargin: Appearance.spacing.xs
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Appearance.spacing.sm
        anchors.rightMargin: Appearance.spacing.sm
        minIndex: -1
        currentIndex: -1
        model: Calc.history
        onModelChanged: currentIndex = -1

        delegate: LauncherRow {
            id: row
            required property var modelData
            required property int index

            implicitHeight: 40
            title: modelData.result
            subtitle: modelData.expr
            onClicked: {
                history.currentIndex = index;
                root.activate();
            }

            trailing: IconButton {
                visible: row.hovered || row.selected
                size: 26
                icon: "\u{f09e7}" // delete-outline
                color: Colors.foregroundMuted
                onClicked: {
                    history.currentIndex = row.index;
                    root.removeCurrent();
                }
            }

            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                icon: "\u{f00ec}" // calculator
                color: Colors.foregroundMuted
            }
        }
    }
}
