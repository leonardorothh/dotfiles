import QtQuick
import qs.config
import qs.services

// Single-line text field in the settings style. `password` hides the text
// and adds an eye button to show it; `valid: false` draws a red border once
// something is typed. Enter emits accepted(), Esc emits canceled().
// `tabStop` puts it in the Tab order.
Rectangle {
    id: root

    property alias text: input.text
    property string placeholder: ""
    property bool password: false
    property bool valid: true
    property alias inputFocus: input.activeFocus
    property bool tabStop: false
    property bool _shown: false

    signal accepted
    signal canceled

    function focusField() {
        input.forceActiveFocus();
    }

    function unfocus() {
        input.focus = false;
    }

    implicitWidth: 220
    implicitHeight: 30
    radius: height / 2
    color: Colors.surfaceContainer
    border.width: 1
    border.color: !valid && input.text !== "" ? Colors.red : input.activeFocus ? Colors.alpha(Colors.primary, 0.7) : Colors.alpha(Colors.foreground, 0.12)

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.IBeamCursor
        onPressed: input.forceActiveFocus()
    }

    TextInput {
        id: input
        activeFocusOnTab: root.tabStop
        anchors.fill: parent
        anchors.leftMargin: Appearance.spacing.md
        anchors.rightMargin: root.password ? eye.width + Appearance.spacing.sm : Appearance.spacing.md
        verticalAlignment: TextInput.AlignVCenter
        color: Colors.foreground
        selectionColor: Colors.alpha(Colors.primary, 0.4)
        selectedTextColor: Colors.foreground
        font.family: Appearance.font.text
        font.pixelSize: Appearance.font.size.normal
        renderType: Text.NativeRendering
        echoMode: root.password && !root._shown ? TextInput.Password : TextInput.Normal
        passwordCharacter: "•"
        clip: true
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                root.accepted();
                event.accepted = true;
            } else if (event.key === Qt.Key_Escape) {
                root.canceled();
                event.accepted = true;
            }
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            visible: input.text === "" && !input.activeFocus
            text: root.placeholder
            color: Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.normal
        }
    }

    Icon {
        id: eye
        visible: root.password
        anchors.right: parent.right
        anchors.rightMargin: Appearance.spacing.md
        anchors.verticalCenter: parent.verticalCenter
        icon: root._shown ? "\u{f0209}" : "\u{f0208}" // eye-off / eye
        color: Colors.foregroundMuted
        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            cursorShape: Qt.PointingHandCursor
            onClicked: root._shown = !root._shown
        }
    }
}
