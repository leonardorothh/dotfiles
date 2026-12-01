pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.config

// Default output (speakers) and input (microphone) devices (PipeWire).
Singleton {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool ready: sink?.ready ?? false
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false

    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool hasMic: source?.audio ? true : false
    readonly property real micVolume: source?.audio?.volume ?? 0
    readonly property bool micMuted: source?.audio?.muted ?? false

    // Emitted on user-visible output volume/mute changes (drives the OSD).
    signal changed

    function setVolume(v) {
        if (sink?.audio) {
            sink.audio.muted = false;
            sink.audio.volume = Math.max(0, Math.min(1, v));
        }
    }
    function toggleMute() {
        if (sink?.audio)
            sink.audio.muted = !sink.audio.muted;
    }
    function setMicVolume(v) {
        if (source?.audio) {
            source.audio.muted = false;
            source.audio.volume = Math.max(0, Math.min(1, v));
        }
    }
    function toggleMicMute() {
        if (source?.audio)
            source.audio.muted = !source.audio.muted;
    }

    // Bind the devices so their audio properties are populated.
    PwObjectTracker {
        objects: [root.sink, root.source]
    }

    property bool _settled: false
    onSinkChanged: {
        _settled = false;
        settle.restart();
    }

    Timer {
        id: settle
        interval: Config.island.settleMs
        running: true
        onTriggered: root._settled = true
    }

    Connections {
        target: root.sink?.audio ?? null
        function onVolumesChanged() {
            if (root._settled)
                root.changed();
        }
        function onMutedChanged() {
            if (root._settled)
                root.changed();
        }
    }
}
