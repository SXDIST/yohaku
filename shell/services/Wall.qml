pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The wallpaper being made, and the pictures it can be made from.
// make(): any change of the picture or its style (Settings → Wallpaper, the chooser on Super+W, `yohaku pref`)
// remakes it half a second after the last one, with scripts/yohaku-wall; the new one fades in. Dots are stored
// at their grid (1280×720 for 2560×1440: 2 px dots; 4 px read as blocky pixels); the grain is the shell's layer.
// Each made wallpaper is a new file (wall-<time>-<what from>.png in the state dir); old ones go after a day.
// scan(): the chooser's folder (Settings → Wallpaper → Folder, else ~/Pictures/Wallpapers), newest first, with
// freedesktop thumbnails (scripts/yohaku-walls); the last list is kept, so the chooser opens with it at once.
// preview(): what a picture would become in a style, small, for the chooser (kept in the cache dir).
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    // the demo stand's own state (as NiriConf's): its walls and its clearing-out stay away from yours
    readonly property string dir: (Ui.demo ? Quickshell.env("XDG_STATE_HOME") : home + "/.local/state") + "/yohaku"
    readonly property string scripts: Quickshell.shellDir + "/../scripts/"
    readonly property string cacheDir: (Quickshell.env("XDG_CACHE_HOME") || home + "/.cache") + "/yohaku/walls"
    property string error: ""
    readonly property bool making: maker.running || settle.running
    // the largest output, in pixels: what to make it for
    readonly property size target: {
        let w = 2560, h = 1440;
        for (const s of Quickshell.screens) {
            const r = s.devicePixelRatio || 1;
            if (s.width * r * s.height * r > w * h) { w = Math.round(s.width * r); h = Math.round(s.height * r); }
        }
        return Qt.size(w, h);
    }

    // the arguments of yohaku-wall for a style, at a width × height
    function styleArgs(mode, place, ink, invert, w, h, grid) {
        // letters need more ink than dots to read the same: the slider's middle is each one's own default
        const k = Math.min(1, mode === "ascii" ? ink * 0.9 / 0.48 : ink).toFixed(3);
        // the same cells as on the screen, in proportion: 2 px dots and 8 px letters at the target's size
        const f = w / target.width;
        return ["-m", mode, "-p", place, "--ink", String(k), "--invert", invert, "-W", String(w), "-H", String(h), "--grain", "0"]
            .concat(mode === "dots" ? (grid ? ["--grid", "-s", "2"] : ["-s", String(Math.max(1, Math.round(2 * f)))])
                                    : ["-s", String(Math.max(3, Math.round(8 * f)))]);
    }

    // ── the live eye (wallpaper/Eye): where the pointer is, in global px, as the wallpapers see it ──
    // Only the wallpaper (and the bar) hear the pointer, so the eye watches it over the desktop and keeps
    // looking where it left; a click on the desktop blinks every eye.
    property real gazeX: 0
    property real gazeY: 0
    property bool gazeSeen: false
    signal blink()
    function gaze(x, y) { gazeX = x; gazeY = y; gazeSeen = true; }

    function make() {
        error = "";
        if (!Prefs.wallSource || Prefs.wallMode === "photo" || Prefs.wallMode === "eye") return;
        const args = styleArgs(Prefs.wallMode, Prefs.wallPlace, Prefs.wallInk, Prefs.wallInvert, target.width, target.height, true);
        // the file's name says what it was made from: a shell that starts (or reloads) sees the settings arrive
        // as changes, and must not make the same wallpaper again (two shells, the stand's and yours, would then
        // delete each other's)
        const sig = Qt.md5(Prefs.wallSource + "|" + args.join(" ")).slice(0, 10);
        if (Prefs.wallFile.indexOf("-" + sig + ".png") > 0) return;
        const stamp = Date.now(), out = dir + "/wall-" + stamp + "-" + sig + ".png";
        maker.out = out; maker.stamp = stamp;
        // older ones go after a day, never the new one or the one it replaces: another shell (the test stand,
        // which shares the settings) may still show that one
        maker.command = ["sh", "-c",
            'o=$0 d=$1 old=$2; shift 2; mkdir -p "$d" && "$@" && { find "$d" -maxdepth 1 -name "wall-*.png" ! -name "${o##*/}" '
            + '! -name "${old##*/}" -mmin +1440 -delete; true; }',
            out, dir, Prefs.wallFile, scripts + "yohaku-wall"].concat(args).concat([Prefs.wallSource, out]);
        maker.running = true;
    }
    Timer { id: settle; interval: 500; onTriggered: root.make() }
    Connections {
        target: Prefs
        function onWallSourceChanged() { settle.restart(); }
        function onWallModeChanged() { settle.restart(); }
        function onWallPlaceChanged() { settle.restart(); }
        function onWallInkChanged() { settle.restart(); }
        function onWallInvertChanged() { settle.restart(); }
    }
    Process {
        id: maker
        property string out
        property real stamp
        stderr: StdioCollector { id: err }
        onExited: code => {
            if (code === 0) { Prefs.wallFile = out; Prefs.wallStamp = stamp % 2147483647; }
            else root.error = (err.text.trim().split("\n").pop() || "it stopped (" + code + ")").replace(/^yohaku-wall: /, "");
        }
    }

    // ── the chooser's pictures ───────────────────────────────────────────
    // the folder: Settings → Wallpaper → Folder, else ~/Pictures/Wallpapers (or ~/Pictures/wallpapers), else ~/Pictures
    readonly property string folder: Prefs.data.wallDir || _guess
    property string _guess: home + "/Pictures/Wallpapers"
    Process {
        running: true
        command: ["sh", "-c", 'for d in "$1/Pictures/Wallpapers" "$1/Pictures/wallpapers" "$1/Wallpapers"; do [ -d "$d" ] && { echo "$d"; exit; }; done; echo "${2:-$1/Pictures}"',
                  "sh", root.home, Quickshell.env("XDG_PICTURES_DIR")]
        stdout: StdioCollector { onStreamFinished: { const d = text.trim(); if (d) root._guess = d; } }
    }

    property var pictures: []           // [{path, name, w, h, bytes, mtime, thumb}], newest first
    property string scanned: ""         // the folder `pictures` is from
    property string scanError: ""
    readonly property bool scanning: lister.running
    function scan() {
        if (lister.running) return;
        lister.folder = folder; lister._got = [];
        lister.command = [scripts + "yohaku-walls", folder];
        lister.running = true;
    }
    onFolderChanged: if (scanned && scanned !== folder) { pictures = []; scanned = ""; }
    Process {
        id: lister
        property string folder
        property var _got: []
        // a line per picture; cached thumbnails come at once, made ones later: shown in batches
        stdout: SplitParser {
            onRead: line => {
                try { lister._got.push(JSON.parse(line)); } catch (e) { return; }
                flush.start();
            }
        }
        stderr: StdioCollector { id: listErr }
        onExited: code => {
            flush.stop(); root._publish();
            root.scanError = code === 0 ? "" : (listErr.text.trim().split("\n").pop() || "").replace(/^yohaku-walls: /, "");
        }
    }
    Timer { id: flush; interval: 120; onTriggered: root._publish() }
    function _publish() {
        // newest first, as the script lists them; made thumbnails arrive out of order
        const l = lister._got.slice().sort((a, b) => b.mtime - a.mtime || (a.name < b.name ? -1 : 1));
        if (lister.running && l.length < pictures.length && scanned === lister.folder) {
            // still arriving: keep the old ones whose thumbnails are not here yet
            const seen = {};
            for (const p of l) seen[p.path] = true;
            for (const p of pictures) if (!seen[p.path]) l.push(p);
            l.sort((a, b) => b.mtime - a.mtime || (a.name < b.name ? -1 : 1));
        }
        pictures = l; scanned = lister.folder;
    }

    // ── previews: what a picture becomes in a style ─────────────────────
    // preview() returns the file it will be; previewed(file, ok) says when it is there. One at a time: a request
    // made while one runs replaces the one waiting. A preview made before is given at once (the cache keeps the newest 300).
    signal previewed(string file, bool ok)
    property var _want: null
    function preview(path, mode, place, ink, invert, w, h) {
        const args = styleArgs(mode, place, ink, invert, w, h, mode === "dots");
        const out = cacheDir + "/" + Qt.md5(path + "|" + args.join(" ")) + ".png";
        if (previewer.out === out) return out;
        _want = { path: path, args: args, out: out };
        if (!previewer.running) _nextPreview();
        return out;
    }
    function _nextPreview() {
        const w = _want; _want = null;
        if (!w) return;
        previewer.out = w.out;
        previewer.command = ["sh", "-c",
            'o=$1; shift; mkdir -p "${o%/*}"; if [ -s "$o" ]; then touch "$o"; else "$@" "$o.tmp.png" >/dev/null && mv "$o.tmp.png" "$o" || exit 1; '
            + 'ls -1t "${o%/*}"/*.png 2>/dev/null | tail -n +301 | xargs -r rm -f; fi',
            "sh", w.out, scripts + "yohaku-wall"].concat(w.args).concat([w.path]);
        previewer.running = true;
    }
    Process {
        id: previewer
        property string out
        onExited: code => {
            const o = out; out = "";
            root.previewed(o, code === 0);
            root._nextPreview();
        }
    }
}
