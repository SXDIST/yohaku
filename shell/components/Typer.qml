import QtQuick
import qs

// Types `target` into `typed` the way the OSD's words type: the old text backspaces to the start it shares
// with the new one, then the new one types on, a character every `step` ms (backspace a little faster).
// A run of changes is chased by one running timer. Show `typed` with Typed, which fades each character in.
// `on`: false holds it where it is (nothing typed before the window has shown, say); finish() skips to the end.
// Inside a Panel that is closing (Panel.leaving) it backspaces away about three times as fast as it typed, at the mirror of
// the moment it finished typing, so the close plays the open backwards (components/Reverse).
Item {
    id: root
    property string target: ""
    property string typed: ""
    property bool on: true
    property int step: 44
    readonly property bool running: timer.running
    visible: false

    property QtObject host: null                // the Reverse of what it sits in (components/Reverse), found once
    readonly property bool away: !!host && host.leaving
    property real doneAt: 0                     // when it last finished typing something
    // what it types towards; a function, not a binding: in onTargetChanged a binding on target can still be stale
    function goal() { return host && host.leaving ? "" : target; }

    onTargetChanged: kick()
    onOnChanged: kick()
    onAwayChanged: {
        if (away && typed !== "") {
            timer.stop();
            wait.interval = Math.max(1, host.backDelay(doneAt));
            wait.restart();
            return;
        }
        wait.stop();
        kick();
    }
    Component.onCompleted: {
        for (let p = parent; p; p = p.parent) if (p.reverse) { host = p.reverse; break; }
        kick();
    }
    function kick() {
        if (wait.running) return;
        if (!on && !(host && host.leaving)) return;
        if (Theme._m === 0) { typed = goal(); return; }
        if (typed !== goal() && !timer.running) timer.start();
    }
    function finish() { timer.stop(); typed = goal(); }

    // closing: its turn to go comes after this
    Timer { id: wait; onTriggered: { timer.interval = Math.max(1, Math.round(root.step * 0.35 * Theme._m)); timer.start(); } }
    Timer {
        id: timer
        repeat: true
        interval: Math.round(root.step * Theme._m)
        onTriggered: {
            const t = root.goal();
            if (!t.startsWith(root.typed)) {
                root.typed = root.typed.slice(0, -1);
                if (!root.away) interval = Math.round(root.step * 0.55 * Theme._m);
            }
            else if (root.typed.length < t.length) { root.typed = t.slice(0, root.typed.length + 1); interval = Math.round(root.step * Theme._m); }
            else {
                stop();
                if (t !== "" && !root.away) { root.doneAt = Date.now(); if (root.host) root.host.mark(root.doneAt); }
            }
        }
    }
}
