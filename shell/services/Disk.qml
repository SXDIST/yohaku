pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Disks for Settings → Storage: what is on them, what takes the space, what can go. scripts/yohaku-disk runs
// only while the page watches (`watch()` / `unwatch()`): one Python helper that counts with ncdu (8 threads),
// keeps the count of folders in memory (files only as the largest few hundred) and answers the page line by
// line. It counts as the user, as dua does (a folder only root may read counts as empty), so it never asks for a
// password. The count is kept in ~/.cache/yohaku/disk and stays until the page is asked to count again: leaving
// the page mid-count lets the helper finish and keep it, and the page comes back to the folder it showed.
//
// Nothing here removes anything: the page runs `yohaku-disk trash|rm|empty|steam` and the cleaning commands
// through settings/Run (only logged on the dev stand), then tells the helper what is gone (`forget`).
Singleton {
    id: root
    readonly property string script: Quickshell.shellDir + "/../scripts/yohaku-disk"
    function argv(args) { return ["python3", "-I", script].concat(args); }

    property int watchers: 0
    function watch() { watchers++; if (watchers === 1) { counted = false; if (!_proc.running) { _proc.stdinEnabled = true; _proc.running = true; } } }
    // stdin closed: the helper ends, and fclones with it; a count under way is finished and kept first. What is
    // asked meanwhile waits for the next helper (onExited starts it when the page is back)
    function unwatch() { watchers = Math.max(0, watchers - 1); if (!watchers) { _up = false; _proc.stdinEnabled = false; } }
    readonly property bool up: _up
    // the Storage page's tab: overview · folders · big · left · old · dupes (kept while the shell runs)
    property string tab: "overview"

    // ── what the helper said ────────────────────────────────────────────
    property bool hasNcdu: true
    property bool hasFclones: false
    property string home: Quickshell.env("HOME")
    property var disks: []                  // [{dev, fs, size, used, avail, label, model, tran, ssd, removable, mounts, at, home, snapshots?}]
    property string countRoot: ""           // the path the count is of
    property real countAt: 0                // when it was made (s)
    property bool counted: false            // the helper has answered whether there is a count
    property string scanning: ""            // the path being counted now
    property int scanFiles: 0
    property real scanTook: 0
    // the folder on view: {path, entries: [{n, k: d|f|l|o, s, i, m, f}], rest: {n, s}, size, items, counted, root, at, writable, error}
    property var view: ({ path: "", entries: [] })
    property var big: []                    // [{p, s, m}]
    property var leftovers: []              // [{p, s, kind: node|cargo|venv|cache, m}]
    property var old: ({ path: "", files: [] })
    property var dupes: ({ path: "", groups: [], busy: false })
    property var junk: ({})                 // id → {id, title, sub, size, items?, clean, root?, terminal?, cleanItems?}
    property bool junkBusy: false
    property string error: ""

    // ── asking ──────────────────────────────────────────────────────────
    function send(o) {
        const line = JSON.stringify(o) + "\n";
        if (_up) _proc.write(line); else _queue.push(line);
    }
    function refreshDisks() { send({ op: "disks" }); }
    function scan(path) {
        if (scanning) return;
        scanning = path || home; scanFiles = 0;
        send({ op: "scan", path: scanning });
    }
    function open(path) { send({ op: "ls", path: path }); }
    // the count on view when it holds the path, else one kept from before (another disk), else count it now
    function openCount(path) { send({ op: "load", path: path }); }
    // the dev stand only logs removals (settings/Run): the lines go, the count kept on disk stays as it was
    function forget(paths) { send({ op: "forget", paths: paths, save: Ui.live }); }
    property bool _wantBig: false
    property bool _wantLeft: false
    function askBig() { _wantBig = true; send({ op: "big", n: 120 }); }
    function askLeftovers() { _wantLeft = true; send({ op: "leftovers" }); }
    function askOld(path, days) { send({ op: "old", path: path, days: days }); }
    function askDupes(path) { dupes = { path: path, groups: [], busy: true }; send({ op: "dupes", path: path }); }
    function askJunk() { if (junkBusy) return; junkBusy = true; _junkNext = {}; send({ op: "junk" }); }
    property var _junkNext: ({})

    // ── the helper ──────────────────────────────────────────────────────
    property bool _up: false
    property var _queue: []
    function _on(line) {
        let m;
        try { m = JSON.parse(line); } catch (e) { return; }
        switch (m.ev) {
        case "hello":
            hasNcdu = m.ncdu; hasFclones = m.fclones; home = m.home || home;
            countRoot = m.root || ""; countAt = m.at || 0; counted = true;
            break;
        case "disks": disks = m.disks || []; break;
        case "progress": if (m.path === scanning) scanFiles = m.files; break;
        case "scanned":
            scanning = ""; countRoot = m.path; countAt = m.at; scanTook = m.took || 0;
            // stay where the view was when it is inside what was counted, else go to the top of it
            open(view.path && (view.path === m.path || view.path.startsWith(m.path.replace(/\/$/, "") + "/")) ? view.path : m.path);
            if (_wantBig) askBig();
            if (_wantLeft) askLeftovers();
            refreshDisks();
            break;
        case "loaded":
            if (m.found) {
                countRoot = m.path; countAt = m.at;
                open(m.open || m.path);
                if (_wantBig) askBig();
                if (_wantLeft) askLeftovers();
            } else scan(m.open || m.path);
            break;
        case "ls": view = m; break;
        case "forgot":
            if (view.path) open(view.path);
            if (_wantBig) askBig();
            if (_wantLeft) askLeftovers();
            break;
        case "big": big = m.files || []; break;
        case "leftovers": leftovers = m.dirs || []; break;
        case "old": old = m; break;
        case "dupes": dupes = { path: m.path, groups: m.groups || [], busy: false, error: m.error || "" }; break;
        case "junk": { const n = Object.assign({}, _junkNext); n[m.cat.id] = m.cat; _junkNext = n; junk = n; break; }
        case "junkDone": junk = _junkNext; junkBusy = false; break;
        case "error":
            error = m.why || "";
            if (m.op === "scan") scanning = "";
            break;
        }
    }
    Process {
        id: _proc
        command: ["setpriv", "--pdeathsig", "TERM", "--"].concat(root.argv(["serve"]))
        stdout: SplitParser { splitMarker: "\n"; onRead: line => root._on(line) }
        stderr: SplitParser { onRead: line => console.warn("yohaku-disk: " + line) }
        onStarted: { root._up = true; for (const l of root._queue) write(l); root._queue = []; }
        onExited: {
            root._up = false; root.scanning = ""; root.junkBusy = false;
            if (root.dupes.busy) root.dupes = { path: root.dupes.path, groups: [], busy: false };
            // a watcher came back while it was closing (finishing a count): start again with what it asked
            if (root.watchers > 0) Qt.callLater(() => { _proc.stdinEnabled = true; _proc.running = true; });
            else root._queue = [];
        }
    }
}
