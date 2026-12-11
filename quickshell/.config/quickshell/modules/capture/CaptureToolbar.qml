import QtQuick
import qs.components
import qs.config
import qs.services
import "../../services/CaptureLogic.js" as Logic

// Screenshot or recording, what to take, and the recording sound.
Rectangle {
    id: root

    width: column.implicitWidth + Appearance.spacing.lg * 2
    height: column.implicitHeight + Appearance.spacing.md * 2
    radius: Appearance.rounding.large
    color: Colors.alpha(Colors.surface, 0.95)
    border.width: 1
    border.color: Colors.border

    // Clicks on the toolbar never reach the selection under it.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
    }

    component Sound: Row {
        id: sound
        required property string key
        required property string icon
        required property string label
        readonly property bool on: Capture.value(key)
        spacing: Appearance.spacing.sm

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            icon: sound.icon
            color: sound.on ? Colors.foreground : Colors.foregroundMuted
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: sound.label
        }
        Toggle {
            anchors.verticalCenter: parent.verticalCenter
            checked: sound.on
            onToggled: Capture.set(sound.key, !sound.on)
        }
    }

    Column {
        id: column
        anchors.centerIn: parent
        spacing: Appearance.spacing.md

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Appearance.spacing.md

            Segmented {
                options: [{ value: "shot", label: I18n.tr("Screenshot") }, { value: "record", label: I18n.tr("Record") }]
                current: Capture.job
                onSelected: value => Capture.job = value
            }
            Segmented {
                options: [{ value: "region", label: I18n.tr("Region") }, { value: "window", label: I18n.tr("Window") }, { value: "screen", label: I18n.tr("Screen") }]
                current: Capture.mode
                onSelected: value => Capture.mode = value
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: Capture.job === "record"
            spacing: Appearance.spacing.xl

            Sound {
                key: "systemSound"
                icon: "\u{f057e}" // volume-high
                label: I18n.tr("System sound")
            }
            Sound {
                key: "microphone"
                icon: "\u{f036c}" // microphone
                label: I18n.tr("Microphone")
            }
            Sound {
                key: "webcam"
                icon: "\u{f05a0}" // webcam
                label: I18n.tr("Webcam")
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: Capture.job === "record"
            spacing: Appearance.spacing.sm

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("Quality")
            }
            Segmented {
                options: [{ value: "normal", label: I18n.tr("Normal") }, { value: "high", label: I18n.tr("High") }, { value: "max", label: I18n.tr("Max") }]
                current: Logic.quality(Capture.value("quality"))
                onSelected: value => Capture.set("quality", value)
            }
        }
    }
}
