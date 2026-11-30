pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// The one player the shell shows: the one playing, else the last one that played. MPRIS does not push
// positions, so `position` is polled — only while someone shows it (`watch()` / `unwatch()`) and only
// while playing.
Singleton {
    id: root
    readonly property var players: Mpris.players.values
    property MprisPlayer active: null
    readonly property bool has: !!active && (active.trackTitle || "") !== ""
    readonly property bool playing: has && active.isPlaying

    readonly property string title: has ? active.trackTitle : ""
    readonly property string artist: has ? (active.trackArtist || "") : ""
    readonly property string album: has ? (active.trackAlbum || "") : ""
    readonly property string artUrl: has ? (active.trackArtUrl || "") : ""
    readonly property real length: has && active.lengthSupported ? active.length : 0
    readonly property string source: has ? (active.identity || "") : ""
    property real position: 0
    property real at: 0                 // when `position` was read (ms): views run their own clock from it
    // the position now, between polls
    function now() { return playing ? position + (Date.now() - at) / 1000 : position; }

    onPlayersChanged: pick()
    Connections {
        target: root.active
        function onIsPlayingChanged() { root.pick(); }
        function onTrackTitleChanged() { root._tick(); }
    }
    Instantiator {                      // re-pick when any player starts playing
        model: Mpris.players
        delegate: Connections {
            required property MprisPlayer modelData
            target: modelData
            function onIsPlayingChanged() { root.pick(); }
        }
    }
    function pick() {
        const all = players;
        let best = null;
        for (let i = 0; i < all.length; i++) if (all[i].isPlaying) { best = all[i]; break; }
        if (!best && active && all.indexOf(active) >= 0) best = active;
        if (!best) for (let i = 0; i < all.length; i++) if (all[i].trackTitle) { best = all[i]; break; }
        if (best !== active) active = best;
        _tick();
    }
    Component.onCompleted: pick()

    function toggle() { if (has && active.canTogglePlaying) active.togglePlaying(); }
    function next() { if (has && active.canGoNext) active.next(); }
    function previous() { if (has && active.canGoPrevious) active.previous(); }
    function seek(sec) { if (has && active.canSeek) { active.position = sec; at = Date.now(); position = sec; } }
    function raise() { if (has && active.canRaise) active.raise(); }

    property int watchers: 0
    function watch() { watchers++; _tick(); }
    function unwatch() { watchers = Math.max(0, watchers - 1); }
    property int pollMs: 250
    Timer {
        interval: root.pollMs
        repeat: true
        running: root.watchers > 0 && root.playing
        onTriggered: root._tick()
    }
    function _tick() {
        if (!has) { at = Date.now(); position = 0; return; }
        active.positionChanged();          // ask the property to re-read
        at = Date.now();
        position = active.position;
    }

    function fmt(sec) {
        sec = Math.max(0, Math.floor(sec));
        return Math.floor(sec / 60) + ":" + String(sec % 60).padStart(2, "0");
    }
}
