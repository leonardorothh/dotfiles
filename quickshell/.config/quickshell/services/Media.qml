pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import qs.config

// MPRIS media players. `active` is the player the shell shows and controls:
// a player picked by the user (`select`) wins, otherwise a playing one,
// preferring Spotify, otherwise the first player.
Singleton {
    id: root

    readonly property var players: Mpris.players.values
    property var pinned: null

    // Last player seen playing. When everything pauses, the shell keeps
    // showing it instead of jumping to another (paused) player.
    property var _lastPlaying: null

    readonly property var active: {
        const list = players;
        if (pinned && list.indexOf(pinned) >= 0)
            return pinned;
        const playing = list.filter(p => p.isPlaying);
        if (playing.length === 0 && _lastPlaying && list.indexOf(_lastPlaying) >= 0)
            return _lastPlaying;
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
    readonly property string album: active?.trackAlbum ?? ""
    readonly property string playerName: active?.identity ?? ""
    // Seconds; 0 when the player does not report a length.
    readonly property real length: active && active.lengthSupported ? active.length : 0
    readonly property real position: active?.position ?? 0
    readonly property real progress: active && active.lengthSupported && active.length > 0 ? Math.min(1, active.position / active.length) : 0

    // Emitted when the shown player starts a new track (drives the island).
    signal trackChanged

    // 83 -> "1:23", 3725 -> "1:02:05".
    function formatTime(seconds) {
        const t = Math.max(0, Math.floor(seconds));
        const h = Math.floor(t / 3600), m = Math.floor(t % 3600 / 60), sec = t % 60;
        const ss = (sec < 10 ? "0" : "") + sec;
        return h > 0 ? h + ":" + (m < 10 ? "0" : "") + m + ":" + ss : m + ":" + ss;
    }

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

    // Announce when a player starts a title/artist it has not announced
    // yet, or resumes after a real pause (Config.island.resumeAnnounceMs).
    // Browsers toggle the playback state for a moment on every control
    // (seek, buffering): those short pauses do not announce.
    readonly property string _trackKey: active ? active.trackTitle + "\u0001" + active.trackArtist : ""
    // Per player (by D-Bus name): last announced key, and when it paused.
    property var _announced: ({})
    property var _pausedAt: ({})

    function _keyOf(p) {
        return p.trackTitle + "\u0001" + p.trackArtist;
    }
    function _check() {
        const p = active;
        if (!p)
            return;
        const id = p.dbusName;
        if (!p.isPlaying) {
            if (_pausedAt[id] === undefined)
                _pausedAt[id] = Date.now();
            return;
        }
        if (!p.trackTitle)
            return;
        _lastPlaying = p;
        const pausedAt = _pausedAt[id];
        delete _pausedAt[id];
        const resumed = pausedAt !== undefined && Date.now() - pausedAt >= Config.island.resumeAnnounceMs;
        const key = _keyOf(p);
        if (_announced[id] === key && !resumed)
            return;
        _announced[id] = key;
        trackChanged();
    }
    // callLater merges title, artist and state updates that arrive together.
    on_TrackKeyChanged: Qt.callLater(_check)
    onIsPlayingChanged: Qt.callLater(_check)
    onActiveChanged: Qt.callLater(_check)
    // Tracks already playing at startup or reload are not announced; paused
    // ones announce when they resume.
    Component.onCompleted: {
        for (const p of players) {
            if (p.trackTitle)
                _announced[p.dbusName] = _keyOf(p);
            if (p.isPlaying)
                _lastPlaying = p;
            else
                _pausedAt[p.dbusName] = 0;
        }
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
