pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// MPRIS media players. `active` is the player the shell shows and controls:
// a player picked by the user (`select`) wins, otherwise a playing one,
// preferring Spotify, otherwise the first player.
Singleton {
    id: root

    readonly property var players: Mpris.players.values
    property var pinned: null

    readonly property var active: {
        const list = players;
        if (pinned && list.indexOf(pinned) >= 0)
            return pinned;
        const playing = list.filter(p => p.isPlaying);
        const pool = playing.length > 0 ? playing : list;
        const spotify = pool.find(p => (p.identity || "").toLowerCase().includes("spotify"));
        return spotify ?? pool[0] ?? null;
    }
    readonly property int activeIndex: active ? players.indexOf(active) : -1

    readonly property bool hasPlayer: active !== null
    readonly property bool isPlaying: active?.isPlaying ?? false
    readonly property string title: active?.trackTitle || "Nothing playing"
    readonly property string artist: active?.trackArtist || (active?.identity ?? "")
    readonly property string artUrl: active?.trackArtUrl ?? ""
    readonly property real progress: active && active.lengthSupported && active.length > 0 ? Math.min(1, active.position / active.length) : 0

    // Emitted when the shown player starts a new track (drives the island).
    signal trackChanged

    function select(index) {
        if (index >= 0 && index < players.length)
            pinned = players[index];
    }
    readonly property bool canSeek: (active?.canSeek ?? false) && (active?.lengthSupported ?? false) && active.length > 0

    // Jump to a fraction (0..1) of the current track.
    function seekTo(fraction) {
        if (canSeek)
            active.position = Math.max(0, Math.min(1, fraction)) * active.length;
    }
    function togglePlaying() {
        if (active?.canTogglePlaying)
            active.togglePlaying();
    }
    function next() {
        if (active?.canGoNext)
            active.next();
    }
    function previous() {
        if (active?.canGoPrevious)
            active.previous();
    }

    // Announce when playback starts, the track changes while playing, or a
    // playing player appears. Watching title/artist instead of the player's
    // own trackChanged signal also covers resume and new players.
    readonly property string _trackKey: active ? active.trackTitle + "\u0001" + active.trackArtist : ""
    property string _lastKey: ""
    property bool _wasPlaying: false

    function _check() {
        const key = _trackKey;
        const started = isPlaying && !_wasPlaying;
        const changed = key !== _lastKey;
        _wasPlaying = isPlaying;
        _lastKey = key;
        if (isPlaying && active?.trackTitle && (started || changed))
            trackChanged();
    }
    // callLater merges title, artist and state updates that arrive together.
    on_TrackKeyChanged: Qt.callLater(_check)
    onIsPlayingChanged: Qt.callLater(_check)
    Component.onCompleted: {
        _lastKey = _trackKey;
        _wasPlaying = isPlaying;
    }

    // `qs ipc call media seek 0.5` etc. (for keybinds and scripts).
    IpcHandler {
        target: "media"
        function seek(fraction: real): void {
            root.seekTo(fraction);
        }
        function toggle(): void {
            root.togglePlaying();
        }
    }

    // MPRIS does not push position updates: ask for them while playing.
    Timer {
        interval: 1000
        repeat: true
        running: root.isPlaying
        onTriggered: root.active.positionChanged()
    }
}
