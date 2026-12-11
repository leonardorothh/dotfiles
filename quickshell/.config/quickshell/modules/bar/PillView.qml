import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services
import qs.modules.capture
import "../../services/BarLogic.js" as Logic

// Resting state. By default the time only (plus, leftmost, an audio
// equalizer while music plays and the focus timer while one runs); weather,
// date, battery and workspace dots are options of Settings > Bar & Dock,
// which also sets their order. A grid with one row, so each group can take
// its column from the list.
GridLayout {
    id: root

    rows: 1
    rowSpacing: 0
    columnSpacing: Appearance.spacing.sm

    readonly property color focusColor: Focus.phase === "break" || Focus.phase === "longBreak" ? Colors.green : Colors.primary

    readonly property var state: ({
            focus: Focus.active,
            recording: Capture.recording,
            playing: Media.isPlaying && Visualizer.available,
            hasBattery: Power.hasBattery,
            hasWeather: Weather.configured,
            tailscale: Tailscale.connected
        })
    readonly property var segments: Logic.segments(BarSettings, state)

    readonly property bool batteryLow: Power.unplugged && Settings.notifications.batteryLow > 0 && Math.round(Power.percentage * 100) <= Settings.notifications.batteryLow

    // One group of the pill, with a separator unless it comes first.
    component Segment: Row {
        id: segment
        required property string name
        default property alias content: holder.data

        Layout.row: 0
        Layout.column: Math.max(0, root.segments.indexOf(name))
        Layout.alignment: Qt.AlignVCenter
        visible: root.segments.includes(name)
        spacing: Appearance.spacing.sm

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: Logic.separated(root.segments, segment.name)
            width: 1
            height: Appearance.font.size.normal
            color: Colors.border
        }
        Row {
            id: holder
            anchors.verticalCenter: parent.verticalCenter
            spacing: Appearance.spacing.sm
        }
    }

    // Elapsed time of a screen recording: click stops, right click pauses.
    Segment {
        name: "recording"
        RecordIndicator {
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    // Audio equalizer, only while music plays.
    Segment {
        name: "equalizer"
        Equalizer {
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    // Focus timer, only while one runs: ring + remaining time.
    Segment {
        name: "focus"
        ProgressRing {
            anchors.verticalCenter: parent.verticalCenter
            width: 14
            height: 14
            thickness: 2.5
            value: Focus.progress
            fill: Focus.paused ? Colors.foregroundMuted : root.focusColor
            animated: false
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: Focus.remainingText
            color: Focus.paused ? Colors.foregroundMuted : Colors.foreground
            font.weight: Appearance.font.weight.semibold
            font.features: { "tnum": 1 }
        }
    }

    // Tailscale, only while connected.
    Segment {
        name: "tailscale"
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            icon: "\u{f0582}" // vpn
            color: Colors.primary
            font.pixelSize: Appearance.font.size.normal + 1
        }
    }

    Segment {
        name: "workspaces"
        WorkspaceDots {
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    Segment {
        name: "weather"
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            icon: Weather.icon
            color: Weather.band === "cold" ? Colors.blue : (Weather.band === "hot" ? Colors.red : Colors.yellow)
            font.pixelSize: Appearance.font.size.normal
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: Weather.temperatureText
            font.features: { "tnum": 1 }
        }
    }

    Segment {
        name: "date"
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: Time.dateShort
        }
    }

    Segment {
        name: "clock"
        ClockDigits {
            anchors.verticalCenter: parent.verticalCenter
            text: Time.time
        }
    }

    Segment {
        name: "battery"
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            icon: Power.batteryIcon
            color: root.batteryLow ? Colors.red : Colors.foreground
            font.pixelSize: Appearance.font.size.normal
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: Math.round(Power.percentage * 100) + "%"
            color: root.batteryLow ? Colors.red : Colors.foreground
            font.features: { "tnum": 1 }
        }
    }
}
