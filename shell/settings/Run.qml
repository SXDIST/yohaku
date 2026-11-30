pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Commands the Settings window runs on the system (timedatectl, xdg-mime, nmcli, hostnamectl…), each a
// short process that ends with a callback. `sys` changes the system: on the dev stand (Ui.live false) it is
// only logged, and the callback is told it went well. `read` only reads and always runs.
//
// The last failure is kept in `error` (the window shows it under the page) until something succeeds.
Singleton {
    id: root
    property string error: ""
    property string busy: ""                // the label of what runs now, for a quiet "…" in the row

    function read(argv, done) { _go(argv, done, ""); }
    function sys(argv, label, done) {
        if (!Ui.live) {
            console.log("dev, not done: " + argv.join(" "));
            if (done) done(0, "", "");
            return;
        }
        _go(argv, done, label || argv[0]);
    }
    // a command that wants a terminal (passwd, a long update): in the chosen one; never on the stand
    function inTerminal(argv) {
        if (!Ui.live) { console.log("dev, not done (terminal): " + argv.join(" ")); return; }
        Quickshell.execDetached(Prefs.termArgv(argv));
    }
    function detached(argv) {
        if (!Ui.live) { console.log("dev, not done (detached): " + argv.join(" ")); return; }
        Quickshell.execDetached(argv);
    }

    function _go(argv, done, label) {
        if (label) busy = label;
        job.createObject(root, { argv: argv, done: done || null, label: label });
    }
    Component {
        id: job
        Process {
            id: p
            property var argv: []
            property var done: null
            property string label: ""
            command: argv
            running: true
            stdout: StdioCollector { id: out; onStreamFinished: p.part() }
            stderr: StdioCollector { id: err; onStreamFinished: p.part() }
            property int code: -1
            property int parts: 0
            onExited: c => { p.code = c; p.part(); }
            // the end: both streams read and the process gone, in whatever order they come
            function part() {
                if (++parts < 3) return;
                if (p.label) {
                    if (root.busy === p.label) root.busy = "";
                    root.error = p.code === 0 ? "" : p.label + ": " + (err.text.trim().split("\n").pop() || "exit " + p.code);
                }
                // the page that asked may be gone by now (another page opened): then its answer is dropped
                if (p.done) { try { p.done(p.code, out.text, err.text); } catch (e) { if (!/null/.test(String(e))) console.warn("Run: " + e); } }
                p.destroy();
            }
        }
    }
}
