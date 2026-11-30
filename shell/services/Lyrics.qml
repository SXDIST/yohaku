pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "lyrics.js" as L

// Lyrics for what plays, time-synced where any source has them: the player's own (xesam:asText), then
// LRCLIB, NetEase, Kugou, lrc.cx, and lyrics.ovh for plain text (the search itself is lyrics.js). Searched
// only while lyrics are shown (the player, or the bar set to lyrics), one request at a time, stopping at the
// first fit; found lyrics are cached per track, "none" for a day. Only title, artist, album and length are
// sent; the client header names the shell, nothing about you.
Singleton {
    id: root
    property string status: "idle"     // idle · loading · synced · plain · instrumental · none · error
    property var lines: []              // [{t: seconds (or -1 when not synced), text}]
    property string source: ""          // where they came from
    readonly property bool synced: status === "synced"
    property bool byWord: false         // the words' own times (not estimated)
    property bool heard: false          // those times were aligned to the song's sound here

    property int watchers: 0
    function watch() { watchers++; }
    function unwatch() { watchers = Math.max(0, watchers - 1); }
    readonly property bool want: (watchers > 0 || Prefs.barText === "lyrics") && Media.has

    readonly property string key: Media.has ? [Media.artist, Media.title, Math.round(Media.length)].join("\u001f") : ""
    property string _loadedKey: ""
    property int _run: 0                // a search's number: answers for an older one are dropped
    // players set title, artist and length one after another: search once they settle
    onKeyChanged: settle.restart()
    onWantChanged: settle.restart()
    Timer { id: settle; interval: 250; onTriggered: root._maybe(false) }
    function _maybe(force) {
        if (!want || (key === _loadedKey && !force)) return;
        _loadedKey = key; _run++; lines = []; source = ""; byWord = false; heard = false; status = "loading"; _data = null;
        http.cancel();
        if (force) { _search(); return; }
        cache.path = "";
        cache.path = Quickshell.cachePath("lyrics5-" + Qt.md5(key) + ".json");
    }
    // the player's button: search again, past the cache
    function searchLoose() { if (Media.has) _maybe(true); }

    // index of the line playing at `pos` seconds (−1 before the first)
    function indexAt(pos) {
        if (!synced) return -1;
        let lo = 0, hi = lines.length - 1, ans = -1;
        while (lo <= hi) { const m = (lo + hi) >> 1; if (lines[m].t <= pos) { ans = m; lo = m + 1; } else hi = m - 1; }
        return ans;
    }

    // Lines timed by line only, or plain text: scripts/yohaku-lyrics-align records this player's own stream
    // while the track plays (a passive monitor of its sink input, kept in memory), and after it aligns the
    // words to the separated voice on the GPU and writes their times into this cache: exact from the next
    // play on (plain text needs the song heard from the start to the end). One
    // helper a track, at most three tries; it runs on its own, so a track change or a shell restart does not
    // cut its work short. Nothing is sent anywhere; Prefs.lyricsAlign turns it off.
    property var _data: null            // the cached entry now shown
    property string _alignAsked: ""
    readonly property string _alignPy: Quickshell.env("HOME") + "/.local/share/yohaku/align/bin/python"
    Connections { target: Media; function onPlayingChanged() { root._align(); } }
    function _align() {
        const d = _data;
        if (!Prefs.lyricsAlign || !d || !Media.playing || _alignAsked === key || key !== _loadedKey) return;
        if ((d.aligned && d.aligned.tries >= 3) || Media.length < 20) return;
        // plain text is timed from the whole song: only when it is heard from the start
        if (d.synced ? !lines.some(l => !l.exact && l.text) : Media.position > 3) return;
        _alignAsked = key;
        console.info("lyrics: timing the words of", Media.title, "from the audio");
        const job = { out: String(cache.path).replace(/^file:\/\//, ""), identity: Media.source, title: Media.title, length: Media.length };
        if (d.synced) { job.lrc = d.synced; job.scale = d.scale || 1; } else job.plain = d.plain;
        // at the lowest CPU and disk priority, with a few threads: the shell runs at a raised priority (the
        // distribution's ananicy gives niri and its children -12) and this would inherit it, so the model
        // loading and the separation after a track could hold up the apps in use
        Quickshell.execDetached(["sh", "-c", '[ -x "$1" ] && OMP_NUM_THREADS=4 MKL_NUM_THREADS=4 exec nice -n 19 ionice -c 3 "$1" "$2" --job "$3"', "sh",
                                 _alignPy, Quickshell.shellDir + "/../scripts/yohaku-lyrics-align", JSON.stringify(job)]);
    }

    FileView {
        id: cache
        printErrors: false
        // the helper rewrites it when it is done (a replay, or the same track on repeat, gets the new times)
        watchChanges: true
        onFileChanged: if (root.status === "synced" || root.status === "plain") reload()
        onLoaded: {
            let d = null;
            try { d = JSON.parse(text()); } catch (e) {}
            // "none" is asked again after a day, text without times after a week (the sources grow)
            const age = Date.now() - (d && d.at || 0);
            if (d && !(d.none && age > 86400000) && !(d.plain && !d.synced && age > 7 * 86400000)) root._apply(d, false);
            else root._search();
        }
        onLoadFailed: root._search()
    }

    function _apply(d, store) {
        if (store) { d = d || { none: true }; d.at = Date.now(); cache.setText(JSON.stringify(d)); }
        source = d && d.source || "";
        byWord = false; heard = false; _data = null;
        if (d && d.instrumental) { status = "instrumental"; lines = []; return; }
        if (d && d.synced) {
            lines = L.parse(d.synced, d.scale, !!d.aligned);
            byWord = lines.some(l => l.exact); heard = byWord && !!d.aligned;
            status = lines.length ? "synced" : "none";
            _data = d; _align();
            return;
        }
        if (d && d.plain) { lines = d.plain.split(/\r?\n/).map(t => ({ t: -1, text: t })); status = "plain"; _data = d; _align(); return; }
        status = "none"; lines = [];
    }

    function _search() {
        const run = _run, p = Media.active;
        // some players carry the words themselves
        const own = p && p.metadata ? String(p.metadata["xesam:asText"] || "") : "";
        if (own.trim()) { _apply(L.goodLrc(own) ? { source: Media.source, synced: own } : { source: Media.source, plain: own }, true); return; }
        L.find({ title: Media.title, artist: Media.artist, album: Media.album, length: Media.length, identity: Media.source },
            { http: http.get, alive: () => run === root._run },
            d => {
                if (run !== root._run) return;
                if (!http.reached && !d) { status = "error"; return; }   // offline: not remembered
                _apply(d, true);
            });
    }

    // one request at a time (the search asks the sources in turn), with a watchdog
    QtObject {
        id: http
        property var xhr: null
        property var cb: null
        property bool reached: false     // some source answered during this search
        function get(url, done) {
            const x = new XMLHttpRequest();
            xhr = x; cb = done;
            x.open("GET", url);
            x.setRequestHeader("User-Agent", "Yohaku shell");
            if (url.indexOf("lrclib.net") >= 0) x.setRequestHeader("Lrclib-Client", "Yohaku shell");
            x.onreadystatechange = () => {
                if (x.readyState !== XMLHttpRequest.DONE || x !== http.xhr) return;
                watchdog.stop();
                if (x.status > 0 && x.status < 500) http.reached = true;
                http.finish(x.status, x.responseText);
            };
            watchdog.restart();
            x.send();
        }
        function finish(code, text) { const f = cb; xhr = null; cb = null; if (f) f(code, text); }
        function cancel() { watchdog.stop(); if (xhr) xhr.abort(); xhr = null; cb = null; reached = false; }
    }
    Timer { id: watchdog; interval: 8000; onTriggered: { const x = http.xhr; http.xhr = null; if (x) x.abort(); http.finish(0, ""); } }
}
