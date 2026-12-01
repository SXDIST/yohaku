pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The clipboard's history (Super+V, shell/clipboard): scripts/yohaku-clip keeps what is copied in a folder of
// its own, index.json plus one file an entry; pinned entries stay through the limit and through Clear. The
// shell runs its watcher (`wl-paste --watch`, one small process, a short Python run per copy) while Settings →
// Clipboard keeps a history, and asks the script for everything else. The menu reads index.json itself, only
// while it is open.
//
// The stand (YOHAKU_DEV) keeps its own history in the runtime dir: it watches the stand's clipboard, not yours.
Singleton {
    id: root
    readonly property string script: Quickshell.shellDir + "/../scripts/yohaku-clip"
    readonly property string dir: {
        const own = Quickshell.env("YOHAKU_CLIP_DIR");
        if (own) return own;
        if (Ui.dev) return (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/yohaku-stand-clipboard";
        return (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/yohaku/clipboard";
    }
    readonly property string index: dir + "/index.json"
    readonly property bool wanted: Prefs.data.clipHistory
    readonly property int keep: Prefs.data.clipKeep
    readonly property bool images: Prefs.data.clipImages

    function argv(args) {
        return ["env", "YOHAKU_CLIP_DIR=" + dir, "YOHAKU_CLIP_KEEP=" + keep, "YOHAKU_CLIP_IMAGES=" + (images ? "1" : "0"),
                "python3", "-I", script].concat(args);
    }
    // a change to the store; `done` (optional) when it is written
    function run(args, done) {
        const p = runner.createObject(root, { command: argv(args) });
        p.exited.connect(() => { if (done) done(); p.destroy(); });
        p.running = true;
    }
    Component { id: runner; Process {} }

    function copy(id) { run(["copy", id]); }
    // into the window under the menu: the menu closes first, the script waits for the window to have the keyboard
    // (a terminal takes Ctrl+Shift+V). While the menu has the keyboard niri focuses no window, so the app is the
    // last one that had the focus
    property string _app: ""
    readonly property string _focused: Niri.focusedAppId
    on_FocusedChanged: if (_focused) _app = _focused
    function paste(id) {
        const app = (_focused || _app).toLowerCase();
        const term = /term|kitty|foot|alacritty|wezterm|ghostty|konsole|console|tilix|terminator|xterm|urxvt|rio|blackbox|ptyxis/.test(app)
            || (!!Prefs.terminal && app !== "" && Prefs.terminal.split(/\s+/)[0].toLowerCase().indexOf(app) >= 0);
        Quickshell.execDetached(argv(["paste", id].concat(term ? ["term"] : [])));
    }
    function pin(id, on, done) { run([on ? "pin" : "unpin", id], done); }
    function remove(ids, done) { if (ids.length) run(["delete"].concat(ids), done); }
    function clear(done) { run(["clear"], done); }

    // the watcher; a new limit or pictures on/off starts it anew (it trims as it starts)
    readonly property string _how: wanted + "|" + keep + "|" + images + "|" + dir
    on_HowChanged: { watcher.running = false; _again.restart(); }
    Timer { id: _again; interval: 300; onTriggered: watcher.running = root.wanted }
    Process {
        id: watcher
        running: root.wanted
        command: ["setpriv", "--pdeathsig", "TERM", "--"].concat(root.argv(["watch"]))
        // wl-paste went (the compositor restarted, a crash): again in a few seconds
        onExited: code => { if (root.wanted) _back.restart(); }
    }
    Timer { id: _back; interval: 5000; onTriggered: if (root.wanted && !watcher.running) watcher.running = true }
}
