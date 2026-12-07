pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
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

    // All audio nodes, split for the settings page. Streams are playback
    // streams (applications); devices are the real sinks and sources.
    readonly property var _nodes: Pipewire.nodes.values.filter(n => n.audio)
    readonly property var sinks: _nodes.filter(n => n.isSink && !n.isStream)
    readonly property var sources: _nodes.filter(n => !n.isSink && !n.isStream)
    readonly property var playbackStreams: _nodes.filter(n => n.isSink && n.isStream)

    // Left/right balance of the default output: -1 (left) .. 1 (right).
    readonly property var _vols: sink?.audio?.volumes ?? []
    readonly property bool canBalance: _vols.length === 2
    readonly property real balance: {
        if (!canBalance)
            return 0;
        const l = _vols[0], r = _vols[1];
        const hi = Math.max(l, r);
        if (hi <= 0)
            return 0;
        return l >= r ? -(1 - r / hi) : (1 - l / hi);
    }

    function displayName(node) {
        if (!node)
            return "";
        const p = node.properties ?? {};
        if (node.isStream)
            return p["application.name"] || node.nickname || node.description || node.name;
        return node.description || node.nickname || node.name;
    }

    function setDefaultSink(node) {
        Pipewire.preferredDefaultAudioSink = node;
    }
    // SHIFT+Mute: the next output device; the island names it.
    function nextSink() {
        if (sinks.length === 0)
            return;
        const next = sinks[(sinks.indexOf(sink) + 1) % sinks.length];
        setDefaultSink(next);
        OsdMessage.show("\u{f04c3}", sinks.length < 2 ? I18n.tr("Only one output") : displayName(next));
    }
    function setDefaultSource(node) {
        Pipewire.preferredDefaultAudioSource = node;
    }
    function setNodeVolume(node, v) {
        if (node?.audio) {
            node.audio.muted = false;
            node.audio.volume = Math.max(0, Math.min(1, v));
        }
    }
    function toggleNodeMute(node) {
        if (node?.audio)
            node.audio.muted = !node.audio.muted;
    }
    // Keep the louder channel at the current volume, lower the other.
    function setBalance(b) {
        if (!canBalance)
            return;
        const v = Math.max(_vols[0], _vols[1]);
        b = Math.max(-1, Math.min(1, b));
        sink.audio.volumes = [b > 0 ? v * (1 - b) : v, b < 0 ? v * (1 + b) : v];
    }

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
        objects: [root.sink, root.source].concat(root.sinks, root.sources, root.playbackStreams)
    }

    // qs ipc call audio nextOutput | micMute | info
    IpcHandler {
        target: "audio"
        function nextOutput(): void {
            root.nextSink();
        }
        // The mic mute key: toggles the default input and says so in the island.
        function micMute(): string {
            if (!root.source?.audio) {
                OsdMessage.show("\u{f036d}", I18n.tr("No microphone"));
                return "none";
            }
            // Read before the toggle: PipeWire may report the new state late.
            const muted = !root.source.audio.muted;
            root.toggleMicMute();
            OsdMessage.show(muted ? "\u{f036d}" : "\u{f036c}", muted ? I18n.tr("Microphone muted") : I18n.tr("Microphone on")); // microphone-off / microphone
            return muted ? "muted" : "on";
        }
        function info(): string {
            const row = n => ({
                    name: root.displayName(n),
                    volume: n.audio.volume,
                    muted: n.audio.muted,
                    isDefault: n === root.sink || n === root.source
                });
            return JSON.stringify({
                sinks: root.sinks.map(row),
                sources: root.sources.map(row),
                streams: root.playbackStreams.map(row),
                balance: root.balance
            });
        }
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
