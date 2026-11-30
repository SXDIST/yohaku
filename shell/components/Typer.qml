import QtQuick
import qs

// Types `target` into `typed` the way the OSD's words type: the old text backspaces to the start it shares
// with the new one, then the new one types on, a character every `step` ms (backspace a little faster).
// A run of changes is chased by one running timer. Show `typed` with Typed, which fades each character in.
// `on`: false holds it where it is (nothing typed before the window has shown, say); finish() skips to the end.
Item {
    id: root
    property string target: ""
    property string typed: ""
    property bool on: true
    property int step: 44
    readonly property bool running: timer.running
    visible: false

    onTargetChanged: kick()
    onOnChanged: kick()
    Component.onCompleted: kick()
    function kick() {
        if (!on) return;
        if (Theme._m === 0) { typed = target; return; }
        if (typed !== target && !timer.running) timer.start();
    }
    function finish() { timer.stop(); typed = target; }

    Timer {
        id: timer
        repeat: true
        interval: Math.round(root.step * Theme._m)
        onTriggered: {
            const t = root.target;
            if (!t.startsWith(root.typed)) { root.typed = root.typed.slice(0, -1); interval = Math.round(root.step * 0.55 * Theme._m); }
            else if (root.typed.length < t.length) { root.typed = t.slice(0, root.typed.length + 1); interval = Math.round(root.step * Theme._m); }
            else stop();
        }
    }
}
