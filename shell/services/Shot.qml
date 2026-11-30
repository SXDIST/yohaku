pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs

// Screenshots (shell/capture). `yohaku shot` freezes the focused screen (grim, before anything of ours is on
// it) and opens the overlay: pick a region, a window or the text on it. `yohaku shot screen|window` keep the
// whole screen or the focused window at once. A shot is then copied and kept in the folder as Settings →
// Screenshots says, and waits a few seconds as a thumbnail in the corner (click: the editor, drag: the file).
// The words on the frozen screen are read in the background (scripts/yohaku-shot ocr, tesseract) so Text
// mode is ready when it is chosen. Nothing here runs between shots.
//
// Recording (Super Shift R): the same frozen screen in Video mode picks what to record; scripts/yohaku-record
// runs the recorder on its own (gpu-screen-recorder or wf-recorder), so a restart of the shell does not cut
// the file, and the shell asks it what runs when it starts. The bar shows REC and the time; a frame round the
// region (capture/RecFrame) has pause and stop; Super Shift R again stops. The video then waits in the corner.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string run: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/yohaku/shot"
    readonly property string script: Quickshell.shellDir + "/../scripts/yohaku-shot"
    readonly property string folder: String(Prefs.screenshotDir || "~/Pictures/Screenshots").replace(/^~(?=\/|$)/, home).replace(/\/+$/, "")
    readonly property string ext: Prefs.data.shotFormat === "jpg" ? "jpg" : "png"

    // ── the overlay ─────────────────────────────────────────────────────────
    property bool open: false
    property bool grabbing: false
    property var screen: null                 // the ShellScreen frozen
    property string frame: ""                 // the frozen frame without the pointer, and with it
    property string framePtr: ""
    property int stamp: 0                     // a new frame: images reload
    property bool pointer: false              // the pointer in this shot (starts as the setting says)
    property var windows: []                  // the windows on it: [{x, y, w, h, title, app, floating}], logical px
    property var words: []                    // the words on it: [{x, y, w, h, t, line}], frame px, reading order
    property bool reading: false
    property string readError: ""             // "tesseract": not installed

    // ── what was taken ──────────────────────────────────────────────────────
    property string last: ""                  // the newest shot's file (the thumbnail's)
    property bool lastKept: false             // in the folder (else a file of ours that goes away)
    property bool lastVideo: false            // a recording: the thumbnail shows its poster
    property string lastPoster: ""
    property int lastStamp: 0
    property bool card: false                 // the thumbnail is up
    property var made: []                     // files this session kept in the folder: the editor saves over them
    // the editor: one window, the file it edits; its work on each file is kept while the shell runs
    property bool editing: false
    property string editPath: ""
    property var sessions: ({})
    signal said(string text)                  // a word on screen a moment (the overlay's or the editor's)

    Component.onCompleted: {
        Quickshell.execDetached(["sh", "-c", 'rm -rf -- "$1"; mkdir -p -- "$1"', "sh", run]);
        recState();                           // a recording that went on while the shell restarted
    }

    // the overlay's mode as it opens: "area", or "video" (Super Shift R)
    property string startMode: "area"
    // yohaku shot [screen|window|edit FILE]; yohaku record → take("record")
    function take(kind, arg) {
        if (Ui.locked) return;
        if (kind === "record") {
            if (recording) { recStop(); return; }
            if (open) { close(); return; }
            startMode = "video";
            kind = "";
        } else if (kind === "") startMode = "area";
        if (kind === "edit") { if (arg) edit(String(arg).replace(/^file:\/\//, "")); return; }
        if (kind === "screen" || kind === "window") { whole(kind); return; }
        if (open) { close(); return; }        // the key again: away
        if (grabbing) return;
        Ui.close();
        const name = Niri.focusedOutput, all = Quickshell.screens;
        let s = all.length ? all[0] : null;
        for (let i = 0; i < all.length; i++) if (all[i].name === name) s = all[i];
        if (!s) return;
        screen = s;
        pointer = !!Prefs.data.shotPointer;
        words = []; readError = ""; windows = [];
        stamp++;
        frame = run + "/frame-" + stamp + ".ppm";
        framePtr = run + "/frame-" + stamp + "-ptr.ppm";
        grabbing = true;
        grab.command = ["sh", "-c",
            'mkdir -p "$1"; find "$1" -name "frame-*" -delete; grim -t ppm -o "$2" "$3" & grim -t ppm -c -o "$2" "$4" & ' +
            'niri msg -j windows; niri msg -j workspaces; wait', "sh", run, s.name, frame, framePtr];
        grab.running = true;
    }
    Process {
        id: grab
        stdout: StdioCollector { id: grabOut }
        onExited: code => {
            root.grabbing = false;
            if (code !== 0) { root.notify("The screen could not be captured", "grim is needed: install it, then try again."); return; }
            root.windows = root._windowsOn(root.screen, grabOut.text);
            root.open = true;
            if (Prefs.data.shotRead) root.readWords();
        }
    }
    // niri's windows on the active workspace of that screen, where they are on it (logical px)
    function _windowsOn(s, text) {
        const parts = text.trim().split("\n");
        let wins = [], wss = [];
        try { wins = JSON.parse(parts[0]); wss = JSON.parse(parts[1]); } catch (e) { return []; }
        const ws = wss.find(w => w.output === s.name && w.is_active);
        if (!ws) return [];
        const out = [], cols = [];
        for (const w of wins) {
            const l = w.layout;
            if (w.workspace_id !== ws.id || !l) continue;
            // a tiled window without a place (stock niri): found on the frame below
            if (!l.tile_pos_in_workspace_view) {
                const p = l.pos_in_scrolling_layout;
                if (!p || !l.tile_size) continue;
                const c = cols[p[0] - 1] = cols[p[0] - 1] || [];
                const off = l.window_offset_in_tile || [0, 0];
                c[p[1] - 1] = { id: w.id, tw: l.tile_size[0], th: l.tile_size[1], ww: l.window_size[0], wh: l.window_size[1], ox: off[0], oy: off[1] };
                continue;
            }
            const off = l.window_offset_in_tile || [0, 0];
            const x = l.tile_pos_in_workspace_view[0] + off[0], y = l.tile_pos_in_workspace_view[1] + off[1];
            const r = { x: Math.max(0, x), y: Math.max(0, y), title: w.title || "", app: w.app_id || "", floating: !!w.is_floating,
                        focus: w.focus_timestamp ? w.focus_timestamp.secs * 1e3 + w.focus_timestamp.nanos / 1e6 : 0 };
            r.w = Math.min(s.width, x + l.window_size[0]) - r.x; r.h = Math.min(s.height, y + l.window_size[1]) - r.y;
            if (r.w > 8 && r.h > 8) out.push(r);
        }
        if (cols.length) {
            const job = { w: Math.round(s.width), h: Math.round(s.height), gap: Prefs.data.gaps, focus: ws.active_window_id, cols: [] };
            for (let i = 0; i < cols.length; i++) job.cols.push((cols[i] || []).filter(t => t));
            job.cols = job.cols.filter(c => c.length);
            const byId = {};
            for (const w of wins) byId[w.id] = w;
            placer.byId = byId; placer.screen = s;
            placer.command = [script, "place", frame, JSON.stringify(job)];
            placer.running = true;
        }
        return root._order(out);
    }
    // the pointer finds floating windows first (they are on top), then the last focused
    function _order(l) { return l.sort((a, b) => (b.floating - a.floating) || (b.focus - a.focus)); }
    Process {
        id: placer
        property var byId: ({})
        property var screen: null
        stdout: StdioCollector {
            onStreamFinished: {
                let r = {};
                try { r = JSON.parse(text.trim()); } catch (e) { return; }
                if (!r.wins || !root.open && !root.grabbing) return;
                const s = placer.screen, add = [];
                for (const p of r.wins) {
                    const w = placer.byId[p.id];
                    if (!w) continue;
                    const l = w.layout, o = { x: Math.max(0, p.x), y: Math.max(0, p.y), title: w.title || "", app: w.app_id || "", floating: false,
                                              focus: w.focus_timestamp ? w.focus_timestamp.secs * 1e3 + w.focus_timestamp.nanos / 1e6 : 0 };
                    o.w = Math.min(s.width, p.x + l.window_size[0]) - o.x; o.h = Math.min(s.height, p.y + l.window_size[1]) - o.y;
                    if (o.w > 8 && o.h > 8) add.push(o);
                }
                root.windows = root._order(root.windows.concat(add));
            }
        }
    }
    function close() { open = false; reader.running = false; reading = false; }

    // ── the words on the frame ──────────────────────────────────────────────
    function readWords() {
        if (reading || words.length || !frame) return;
        reading = true; readError = "";
        reader.command = [script, "ocr", frame];
        reader.running = true;
    }
    Process {
        id: reader
        stdout: StdioCollector {
            onStreamFinished: {
                root.reading = false;
                let r = {};
                try { r = JSON.parse(text.trim().split("\n").pop() || "{}"); } catch (e) { r = { error: "no answer" }; }
                if (r.error) root.readError = r.error;
                else root.words = r.words || [];
            }
        }
    }

    // ── keeping a picture ───────────────────────────────────────────────────
    // a fresh file of ours (the overlay's or the editor's picture); how: "done" (as the settings say),
    // "copy", "save", "edit". done(path): where it ended up
    function fresh() { return run + "/shot-" + Date.now() + "." + ext; }
    function keep(file, how, done) {
        if (how === "edit") { edit(file); return; }
        const copy = how === "copy" || how === "done" && Prefs.data.shotCopy;
        const save = how === "save" || how === "done" && Prefs.data.shotDisk;
        if (!copy && !save) { show(file, false); return; }
        keeper.createObject(root, { file: file, copy: copy, save: save, done: done || null });
    }
    // the next free name in the folder, as niri names its own shots
    function nameFor(ext) {
        return folder + "/" + Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss") + "." + ext;
    }
    Component {
        id: keeper
        Process {
            id: k
            property string file
            property bool copy
            property bool save
            property var done: null
            running: true
            command: ["sh", "-c",
                'f=$1; if [ "$3" = 1 ]; then mkdir -p -- "$(dirname -- "$2")" || exit 1; t=$2; n=2; ' +
                'while [ -e "$t" ]; do t="${2%.*}-$n.${2##*.}"; n=$((n+1)); done; cp -- "$1" "$t" || exit 1; f=$t; fi; ' +
                'if [ "$4" = 1 ]; then case $f in *.jpg) m=image/jpeg ;; *) m=image/png ;; esac; wl-copy --type "$m" < "$f" || exit 2; fi; echo "$f"',
                "sh", file, nameFor(file.slice(file.lastIndexOf(".") + 1)), save ? "1" : "0", copy ? "1" : "0"]
            stdout: StdioCollector { id: kOut }
            onExited: code => {
                const path = kOut.text.trim();
                if (code === 1) root.notify("The screenshot was not saved", "The folder " + root.folder + " cannot be written. Settings → Screenshots picks another.");
                else if (code === 2) root.notify("The screenshot was not copied", "wl-copy is needed: install wl-clipboard.");
                if (path) {
                    if (k.save) root.made = root.made.concat([path]);
                    root.show(path, k.save || root.made.indexOf(path) >= 0);
                    if (k.done) k.done(path);
                }
                Qt.callLater(k.destroy);
            }
        }
    }
    // the thumbnail in the corner (Settings → Screenshots → Thumbnail)
    function show(path, kept) {
        last = path; lastKept = kept; lastVideo = false; lastPoster = ""; lastStamp++;
        card = !!Prefs.data.shotCard && !editing;
    }

    // the whole screen (grim) or the focused window (niri: its whole content, even where it is covered)
    function whole(kind) {
        const f = run + "/whole-" + Date.now() + ".png";
        const ptr = Prefs.data.shotPointer ? "true" : "false";
        wholeRun.createObject(root, { path: f, command: ["sh", "-c",
            kind === "screen"
                ? 'mkdir -p "$(dirname "$1")"; o=$3; if [ "$2" = true ]; then exec grim -c ${o:+-o "$o"} "$1"; else exec grim ${o:+-o "$o"} "$1"; fi'
                : 'mkdir -p "$(dirname "$1")"; niri msg action screenshot-window --write-to-disk true --path "$1" >/dev/null || exit 1; ' +
                  'for i in $(seq 60); do [ -s "$1" ] && sleep 0.1 && exit 0; sleep 0.05; done; exit 1',
            "sh", f, ptr, Niri.focusedOutput] });
    }
    Component {
        id: wholeRun
        Process {
            id: w
            property string path
            running: true
            onExited: code => {
                const p = w.path;
                if (code === 0) root.keep(p, "done");        // PNG whatever the format: niri writes only that
                else root.notify("No screenshot", "Nothing to capture: no window is focused, or grim is missing.");
                Qt.callLater(w.destroy);
            }
        }
    }

    // ── recording ───────────────────────────────────────────────────────
    readonly property string recScript: Quickshell.shellDir + "/../scripts/yohaku-record"
    readonly property string videos: String(Prefs.data.recordDir || "~/Videos").replace(/^~(?=\/|$)/, home).replace(/\/+$/, "")
    property bool recording: false            // running or paused
    property bool recPaused: false
    property real recSince: 0                 // ms: the running piece's start
    property real recAcc: 0                   // ms recorded before it
    property string recFile: ""
    property var recScreen: null
    property var recRect: null                // the region on recScreen (logical px); null: the whole screen
    property bool recBusy: false
    property string recAudio: "none"          // what the running recording takes: none|system|mic|both
    readonly property bool sysOn: Prefs.data.recAudio === "system" || Prefs.data.recAudio === "both"
    readonly property bool micOn: Prefs.data.recAudio === "mic" || Prefs.data.recAudio === "both"
    function setSound(sys, mic) { Prefs.data.recAudio = sys ? (mic ? "both" : "system") : (mic ? "mic" : "none"); }
    function recElapsed(now) { return recAcc + (recPaused || !recSince ? 0 : Math.max(0, now - recSince)); }
    function clock(ms) {
        const s = Math.floor(ms / 1000), h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, ss = String(s % 60).padStart(2, "0");
        return (h ? h + ":" + String(m).padStart(2, "0") : String(m).padStart(2, "0")) + ":" + ss;
    }
    // from the overlay: rect null = the whole screen. It starts once the overlay has gone, so it is not in the video
    function record(s, rect) {
        if (recording || recBusy) return;
        recScreen = s; recRect = rect;
        recBusy = true;
        recLater.restart();
    }
    Timer {
        id: recLater
        interval: Theme.mFast + 200
        onTriggered: {
            const s = root.recScreen, r = root.recRect;
            const out = root.videos + "/" + Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss") + ".mp4";
            // the test stand records its own nested screen: only wf-recorder sees it (gpu-screen-recorder takes the GPU's)
            const rec = Quickshell.env("YOHAKU_RECORDER") || (Ui.dev ? "wf" : "auto");
            const args = [root.recScript, "start", out, String(Prefs.data.recFps || 60), Prefs.data.recAudio || "none",
                          Prefs.data.recCodec || "auto", rec, s.name];
            if (r) args.push(Math.round(s.x + r.x) + "," + Math.round(s.y + r.y) + " " + Math.round(r.w) + "x" + Math.round(r.h));
            root.recAudio = Prefs.data.recAudio || "none";
            recStart.command = args;
            recStart.running = true;
        }
    }
    Process {
        id: recStart
        stdout: StdioCollector {
            onStreamFinished: {
                root.recBusy = false;
                let r = {};
                try { r = JSON.parse(text.trim()); } catch (e) { r = { error: "no answer" }; }
                if (r.error === "no recorder") root.notify("Recording needs a recorder", "Install gpu-screen-recorder or wf-recorder, then try again.");
                else if (r.error) root.notify("The recording did not start", r.error);
                root.recState();
            }
        }
    }
    function recPause() { if (recording) { recCmd.command = [recScript, "pause"]; recCmd.running = true; } }
    Process { id: recCmd; onExited: root.recState() }
    function recStop() {
        if (!recording || recStopper.running) return;
        recStopper.command = [recScript, "stop"];
        recStopper.running = true;
    }
    Process {
        id: recStopper
        stdout: StdioCollector {
            onStreamFinished: {
                let r = {};
                try { r = JSON.parse(text.trim()); } catch (e) { r = { error: "no answer" }; }
                root.recording = false; root.recPaused = false; root.recRect = null;
                if (r.error) { root.notify("The recording was not saved", r.error); return; }
                root.last = r.path; root.lastKept = true; root.lastVideo = true; root.lastPoster = r.poster || ""; root.lastStamp++;
                root.card = !!Prefs.data.shotCard;
                if (!root.card) root.notify("Recording saved", r.path);
            }
        }
    }
    function recState() { if (!recLook.running) recLook.running = true; }
    Process {
        id: recLook
        command: [root.recScript, "state"]
        stdout: StdioCollector {
            onStreamFinished: {
                let r = {};
                try { r = JSON.parse(text.trim()); } catch (e) { return; }
                const on = r.on === "1";
                root.recording = on;
                root.recPaused = on && r.paused === "1";
                root.recSince = on ? Number(r.since) || 0 : 0;
                root.recAcc = on ? Number(r.acc) || 0 : 0;
                root.recFile = on ? r.path : "";
                if (on && r.audio) root.recAudio = r.audio;
                if (!on) { root.recRect = null; return; }
                // after a restart of the shell: the screen and the region from what the recorder was given
                const all = Quickshell.screens;
                for (let i = 0; i < all.length; i++) if (all[i].name === r.output) root.recScreen = all[i];
                const m = /^(-?\d+),(-?\d+) (\d+)x(\d+)$/.exec(r.geom || "");
                if (m && root.recScreen) root.recRect = { x: +m[1] - root.recScreen.x, y: +m[2] - root.recScreen.y, w: +m[3], h: +m[4] };
            }
        }
    }
    // a recorder that dies by itself is noticed (a slow look while one runs)
    Timer { interval: 4000; repeat: true; running: root.recording && !root.recPaused; onTriggered: root.recState() }

    // ── sound levels ────────────────────────────────────────────────────
    // The loudness of what you hear and of the microphone (scripts/yohaku-shot levels, two parec), for the sound
    // buttons of Video mode and the recording's frame. It runs only while one of them is on screen.
    property bool meterWanted: false          // set by the overlay while it is in Video mode
    readonly property bool _metering: (open && meterWanted) || (recording && !recPaused && !!recRect && recAudio !== "none")
    property real sysLevel: 0
    property real micLevel: 0
    property string micName: ""
    on_MeteringChanged: if (!_metering) { sysLevel = 0; micLevel = 0; }
    Process {
        id: levels
        running: root._metering
        command: ["setpriv", "--pdeathsig", "TERM", "--", root.script, "levels"]
        stdout: SplitParser {
            onRead: line => {
                const sp = line.indexOf(" "), sp2 = line.indexOf(" ", sp + 1);
                root.sysLevel = Number(line.slice(0, sp)) || 0;
                root.micLevel = Number(line.slice(sp + 1, sp2 < 0 ? undefined : sp2)) || 0;
                if (sp2 > 0) root.micName = line.slice(sp2 + 1);
            }
        }
    }

    // ── the editor ──────────────────────────────────────────────────────────
    function edit(path) {
        card = false;
        editPath = path;
        editing = true;
    }

    // ── the rest ────────────────────────────────────────────────────────────
    function copyText(t) {
        if (!t) return;
        Quickshell.execDetached(["wl-copy", "--", t]);
        said("Text copied");
    }
    function openUrl(url) {
        Niri.spawn(Prefs.browser ? Prefs.browser.split(/\s+/).filter(a => a).concat([url]) : ["xdg-open", url]);
    }
    function searchText(t) {
        const u = Prefs.webUrl(t);
        if (u) openUrl(u);
    }
    // the picture to Google Lens: only on its button, since it leaves the computer
    function lens(file) {
        lensRun.command = [script, "lens", file];
        lensRun.running = true;
    }
    Process {
        id: lensRun
        stdout: StdioCollector {
            onStreamFinished: { try { const r = JSON.parse(text.trim()); if (r.page) root.openUrl("file://" + r.page); } catch (e) {} }
        }
    }
    property string translation: ""
    property string translateError: ""
    property bool translating: false
    function translate(t) {
        if (!t) return;
        translation = ""; translateError = ""; translating = true;
        translator.command = [script, "translate", Prefs.data.shotTranslate || "", t];
        translator.running = true;
    }
    Process {
        id: translator
        stdout: StdioCollector {
            onStreamFinished: {
                root.translating = false;
                let r = {};
                try { r = JSON.parse(text.trim()); } catch (e) { r = { error: "no answer" }; }
                if (r.error === "trans") root.translateError = "Translating needs translate-shell (trans)";
                else if (r.error) root.translateError = "Not translated: " + r.error;
                else root.translation = r.text || "";
            }
        }
    }
    function notify(title, body) {
        Quickshell.execDetached(["notify-send", "-a", "Yohaku", "-i", "camera", "--", title, body]);
    }
    function folderOpen() {
        Quickshell.execDetached(["sh", "-c", 'mkdir -p -- "$1" && exec xdg-open "$1"', "sh", folder]);
    }
    // a file onto the clipboard as a file (a video pastes into chats and file managers)
    function copyFile(path) {
        Quickshell.execDetached(["wl-copy", "--type", "text/uri-list", "--", "file://" + path]);
    }
    function openFile(path) { Quickshell.execDetached(["xdg-open", path]); }
    function remove(path) {
        if (!path) return;
        Quickshell.execDetached(["rm", "-f", "--", path]);
        made = made.filter(p => p !== path);
        if (last === path) { card = false; last = ""; }
    }
}
