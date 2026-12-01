import QtQuick
import Quickshell
import qs

// A window that exists only while it is wanted. It loads on `want`, stays through its exit animation
// (`exitMs`), then is destroyed and its memory freed. Content animates on `shown`, which turns true one
// frame after creation so that the entry animation always runs.
// Wanted again while the last one is still leaving: that one goes at once and a new one comes, so every open
// is the same open (a window brought back would show its pictures, words and lines already there).
LazyLoader {
    id: root
    property bool want: false
    property int exitMs: Theme.mBase
    property bool shown: false

    property bool _again: false
    active: (want || _hold.running) && !_again
    onWantChanged: {
        if (want) {
            if (_hold.running) { _hold.stop(); _again = true; _back.restart(); return; }
            Qt.callLater(() => root.shown = root.want);
            return;
        }
        if (_again) { _again = false; _back.stop(); shown = false; return; }   // gone already: nothing to hold
        shown = false;
        _hold.restart();
    }
    property Timer _hold: Timer { interval: root.exitMs + 40 }
    property Timer _back: Timer { interval: 1; onTriggered: { root._again = false; Qt.callLater(() => root.shown = root.want); } }
}
