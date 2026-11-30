pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Warmer screen in the evening: wlsunset on a fixed schedule (Prefs: from, to, temperature). On means the
// schedule runs; the screen warms with a slow fade at `from` and cools at `to`.
Singleton {
    id: root
    readonly property bool on: Prefs.nightLight
    property bool failed: false                                     // wlsunset quit: no gamma control here
    readonly property bool active: on && !failed && _inWindow(Time.now)   // warm right now
    readonly property string state: !on ? "Off" : failed ? "Unavailable here" : active ? "Until " + Prefs.nightTo : "From " + Prefs.nightFrom

    function toggle() { failed = false; Prefs.nightLight = !Prefs.nightLight; }
    function _min(s) { const p = s.split(":"); return parseInt(p[0]) * 60 + parseInt(p[1]); }
    function _inWindow(d) {
        const n = d.getHours() * 60 + d.getMinutes(), a = _min(Prefs.nightFrom), b = _min(Prefs.nightTo);
        return a > b ? (n >= a || n < b) : (n >= a && n < b);
    }

    Process {
        running: root.on && !root.failed
        onExited: code => { if (code !== 0 && root.on) root.failed = true; }
        command: ["setpriv", "--pdeathsig", "TERM", "--", "wlsunset", "-t", String(Prefs.nightTemp), "-T", "6500", "-s", Prefs.nightFrom, "-S", Prefs.nightTo, "-d", "1800"]
    }
}
