import QtQuick
import qs.components
import qs.config
import qs.services

// What the island holds on the lock screen and the greeter: padlock and
// picture on the left, and in the middle the user's name, which gives way to
// the password field while typing. The pill keeps its size.
Item {
    id: root

    // Auth state for the password field (LockScreen or GreeterAuth).
    required property var lock
    // The password field is shown instead of the name.
    property bool typing: false
    property string name: Settings.displayName
    property alias avatarSource: avatar.source
    readonly property alias hasError: field.hasError
    readonly property alias message: field.message

    // Width taken by the padlock and the picture, mirrored on the right.
    readonly property int side: Appearance.spacing.md + padlock.width + Appearance.spacing.sm + avatar.width + Appearance.spacing.sm

    implicitWidth: Appearance.lock.pillWidth
    implicitHeight: Math.max(Appearance.island.pillHeight, Appearance.lock.pillAvatar + Appearance.spacing.sm)

    LockGlyph {
        id: padlock
        x: Appearance.spacing.md
        anchors.verticalCenter: parent.verticalCenter
        open: root.lock.unlocking
    }

    Avatar {
        id: avatar
        anchors.left: padlock.right
        anchors.leftMargin: Appearance.spacing.sm
        anchors.verticalCenter: parent.verticalCenter
        size: Appearance.lock.pillAvatar
    }

    // The name leaves upwards and the field comes in from below.
    component Swap: Behavior {
        NumberAnimation {
            duration: Appearance.anim.normal
            easing.type: Appearance.anim.curve
        }
    }

    StyledText {
        x: (root.width - width) / 2
        y: (root.height - height) / 2 - (root.typing ? Appearance.spacing.sm : 0)
        width: Math.min(implicitWidth, root.width - root.side * 2)
        text: root.name
        textFormat: Text.PlainText
        font.weight: Appearance.font.weight.semibold
        opacity: root.typing ? 0 : 1

        Swap on y {}
        Swap on opacity {}
    }

    // Never hidden or disabled: the field keeps the keyboard in every state,
    // so the first key typed already goes into the password.
    PasswordField {
        id: field
        lock: root.lock
        width: root.width
        height: root.height
        y: root.typing ? 0 : Appearance.spacing.sm
        sideMargin: root.side
        clickable: root.typing
        opacity: root.typing ? 1 : 0

        Swap on y {}
        Swap on opacity {}
    }
}
