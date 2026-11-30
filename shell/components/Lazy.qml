import QtQuick
import Quickshell
import qs

// A window that exists only while it is wanted. It loads on `want`, stays through its exit animation
// (`exitMs`), then is destroyed and its memory freed. Content animates on `shown`, which turns true one
// frame after creation so that the entry animation always runs.
LazyLoader {
    id: root
    property bool want: false
    property int exitMs: Theme.mBase
    property bool shown: false

    active: want || _hold.running
    onWantChanged: {
        if (want) { _hold.stop(); Qt.callLater(() => root.shown = root.want); }
        else { shown = false; _hold.restart(); }
    }
    property Timer _hold: Timer { interval: root.exitMs + 40 }
}
