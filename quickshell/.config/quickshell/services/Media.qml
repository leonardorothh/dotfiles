pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland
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

    // Path of a youtube.com page ("/watch", "/results", ...), or null when
    // the player is not on YouTube (YouTube Music included).
    function _youtubePath(p) {
        const url = (p?.metadata?.["xesam:url"] ?? "").toString();
        const m = url.match(/^https?:\/\/(www\.|m\.)?youtube\.com(\/[^?#]*)?/);
        return m ? (m[2] ?? "/") : null;
    }

    // YouTube plays a muted preview while the pointer rests on a thumbnail,
    // and Firefox reports it as a normal track (title of the video, the
    // listing page as xesam:url, no length). Media on a YouTube page that is
    // not a player page is such a preview: it neither counts as playing nor
    // announces.
    function isPreview(p) {
        const path = _youtubePath(p);
        return path !== null && !/^\/(watch|shorts|live|embed)(\/|$)/.test(path);
    }

    // During an ad YouTube puts the advertiser's title and artist in the
    // media session, on the same /watch URL, with nothing marking it as an
    // ad. The tab title keeps the real video, so a YouTube track whose
    // title is in no window title is an ad: it plays and can be controlled
    // as usual, but does not announce. (A video playing in a background tab
    // does not announce either.)
    function isAd(p) {
        if (_youtubePath(p) === null || !p.trackTitle)
            return false;
        const title = p.trackTitle;
        return !ToplevelManager.toplevels.values.some(w => (w.title ?? "").indexOf(title) >= 0);
    }

    function _playing(p) {
        return p.isPlaying && !isPreview(p);
    }

    readonly property var active: {
        const list = players;
        if (pinned && list.indexOf(pinned) >= 0)
            return pinned;
        const playing = list.filter(p => _playing(p));
        if (playing.length === 0 && _lastPlaying && list.indexOf(_lastPlaying) >= 0)
            return _lastPlaying;
        const pool = playing.length > 0 ? playing : list;
        const spotify = pool.find(p => (p.identity || "").toLowerCase().includes("spotify"));
        return spotify ?? pool[0] ?? null;
    }
    readonly property int activeIndex: active ? players.indexOf(active) : -1

    readonly property bool hasPlayer: active !== null
    readonly property bool isPlaying: active ? _playing(active) : false
    readonly property string title: active?.trackTitle || I18n.tr("Nothing playing")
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
        // A thumbnail preview counts as paused (see isPreview).
        if (!_playing(p)) {
            if (_pausedAt[id] === undefined)
                _pausedAt[id] = Date.now();
            return;
        }
        if (!p.trackTitle)
            return;
        _lastPlaying = p;
        // Not marked as announced: the video after the ad announces.
        if (isAd(p))
            return;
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
    // The tab title can change after the track (navigation, ad ending).
    readonly property bool _activeIsAd: active ? isAd(active) : false
    on_ActiveIsAdChanged: Qt.callLater(_check)
    // Tracks already playing at startup or reload are not announced; paused
    // ones announce when they resume.
    Component.onCompleted: {
        for (const p of players) {
            if (p.trackTitle)
                _announced[p.dbusName] = _keyOf(p);
            if (_playing(p))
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
        // Debug: how each player is classified.
        function info(): string {
            return JSON.stringify(root.players.map(p => ({
                player: p.identity,
                title: p.trackTitle,
                playing: p.isPlaying,
                preview: root.isPreview(p),
                ad: root.isAd(p),
                active: p === root.active
            })));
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
