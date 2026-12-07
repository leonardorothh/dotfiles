import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import qs.config
import qs.services

// Settings > User: profile photo, real name, login name (read-only),
// computer name and the interface language. Everything applies at once through services/User.qml.
Column {
    id: root

    spacing: Appearance.spacing.xl

    readonly property int fieldWidth: Math.round(width * Appearance.user.fieldShare)

    // A file picker when one is installed, else a path field.
    property string picker: ""
    Process {
        command: ["sh", "-c", "command -v zenity || command -v kdialog"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.picker = text.trim().split("/").pop()
        }
    }

    Process {
        id: chooser
        stdout: StdioCollector {
            onStreamFinished: {
                const file = text.split("\n")[0].trim();
                if (file !== "")
                    User.setAvatar(file);
            }
        }
    }

    function choose() {
        if (picker === "zenity")
            chooser.command = ["zenity", "--file-selection", "--title=" + I18n.tr("Choose a profile photo"), "--file-filter=Images | *.png *.jpg *.jpeg *.webp"];
        else if (picker === "kdialog")
            chooser.command = ["kdialog", "--getopenfilename", Quickshell.env("HOME"), "image/png image/jpeg image/webp"];
        else
            return;
        chooser.running = true;
    }

    // Field plus Apply button; the button works once the text differs.
    component Editor: Row {
        id: editor
        property string value: ""
        property string placeholder: ""
        signal applied(string text)

        // Leaves the field before applying: otherwise the cursor stays in it
        // when the window gets the keyboard back from the password prompt.
        // Focus moves to the row, so Esc still reaches the window.
        function submit() {
            editor.forceActiveFocus();
            editor.applied(field.text);
        }

        spacing: Appearance.spacing.sm
        // Follows outside changes (a rename from a terminal).
        onValueChanged: field.text = value

        TextField {
            id: field
            width: root.fieldWidth
            placeholder: editor.placeholder
            Component.onCompleted: text = editor.value
            onAccepted: if (apply.enabled)
                editor.submit()
            onCanceled: text = editor.value
        }
        PillButton {
            id: apply
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("Apply")
            enabled: !User.busy && field.text.trim() !== editor.value
            onClicked: editor.submit()
        }
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("Profile")

        Item {
            width: parent.width
            implicitHeight: header.implicitHeight + Appearance.spacing.lg * 2

            Column {
                id: header
                anchors.centerIn: parent
                spacing: Appearance.spacing.sm

                Avatar {
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: Appearance.user.pictureSize
                }
                StyledText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Settings.displayName
                    font.family: Appearance.font.display
                    font.pixelSize: Appearance.font.size.large
                    font.weight: Appearance.font.weight.semibold
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Appearance.spacing.sm

                    PillButton {
                        visible: root.picker !== ""
                        text: I18n.tr("Change photo")
                        icon: "\u{f02e9}" // image
                        enabled: !User.busy && !chooser.running
                        onClicked: root.choose()
                    }
                    PillButton {
                        visible: Settings.avatarPath !== ""
                        text: I18n.tr("Remove")
                        enabled: !User.busy
                        onClicked: User.removeAvatar()
                    }
                }
            }
        }
        SettingRow {
            visible: root.picker === ""
            label: I18n.tr("Photo file")
            description: I18n.tr("Full path of an image (install zenity for a file picker)")
            control: Editor {
                placeholder: "/path/to/photo.jpg"
                onApplied: text => User.setAvatar(text.trim())
            }
        }
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("Account")

        SettingRow {
            label: I18n.tr("Real name")
            description: I18n.tr("Shown on the lockscreen and the dashboard")
            control: Editor {
                value: Settings.displayName === Settings.userName ? "" : Settings.displayName
                placeholder: I18n.tr("Your name")
                onApplied: text => User.setName(text)
            }
        }
        SettingRow {
            label: I18n.tr("Username")
            description: I18n.tr("Cannot be changed while you are logged in")
            valueText: Settings.userName
        }
        SettingRow {
            label: I18n.tr("Computer name")
            description: I18n.tr("Asks for your password")
            control: Editor {
                value: User.hostName
                placeholder: "hostname"
                onApplied: text => User.setHost(text)
            }
        }
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("Language")

        SettingRow {
            label: I18n.tr("Interface language")
            description: I18n.tr("Applies to the whole shell at once")
            control: Dropdown {
                width: 160
                searchable: false
                model: I18n.languages.map(l => l.name)
                current: I18n.languages.find(l => l.code === I18n.language).name
                onSelected: value => I18n.setLanguage(I18n.languages.find(l => l.name === value).code)
            }
        }
    }

    StyledText {
        width: parent.width
        visible: User.error !== ""
        text: User.error
        color: Colors.red
        wrapMode: Text.WordWrap
        elide: Text.ElideNone
    }
}
