pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Screen sharing: the shell's side of scripts/yohaku-screencast, the session's ScreenCast portal. An app asks to
// share the screen; the portal writes what can be shared into a folder (ask.json: the asking app, the screens and
// windows, their thumbnails being made beside it) and calls `cast` over IPC. The chooser (share/Share.qml) shows
// it; the answer goes back over D-Bus, and niri starts the screencast. Closing the chooser any other way (Esc,
// a click outside, another popup opening) says no.
Singleton {
    id: root
    property var ask: null              // ask.json of the request being answered (kept while the chooser fades out)
    property bool pending: false        // the portal is waiting for an answer
    property int thumbs: 0              // bumped when the portal's thumbnails are all there

    function open(dir) {
        if (pending) answer([], false);          // one chooser at a time: a new request says no to the old one
        file.path = "";
        file.path = dir + "/ask.json";
    }
    FileView {
        id: file
        blockLoading: true
        printErrors: false
        onLoaded: {
            let a = null;
            try { a = JSON.parse(text()); } catch (e) { console.warn("cast: unreadable", path); return; }
            root.thumbs = 0;
            root.ask = a;
            root.pending = true;
            Ui.show("share");
        }
    }
    function thumbsReady(id) { if (ask && ask.id === id) thumbs++; }
    // the portal gave up (the app closed its request)
    function closed(id) {
        if (!ask || ask.id !== id || !pending) return;
        pending = false;
        if (Ui.open === "share") Ui.close();
    }

    // targets: [{kind: "screen", name} | {kind: "window", id}]; none = no
    function answer(targets, remember) {
        if (!pending) return;
        pending = false;
        Quickshell.execDetached(["gdbus", "call", "--session", "--dest", "org.freedesktop.impl.portal.desktop.yohaku",
            "--object-path", "/org/yohaku/ScreenCast", "--method", "org.yohaku.ScreenCast.Answer",
            ask.id, JSON.stringify({ targets: targets, remember: !!remember })]);
        if (Ui.open === "share") Ui.close();
    }
    // the chooser went away without an answer (Esc, a click outside, another popup)
    readonly property bool _open: Ui.open === "share"
    on_OpenChanged: if (!_open && pending) answer([], false)
}
