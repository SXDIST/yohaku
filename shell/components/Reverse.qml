import QtQuick
import qs

// Closing plays the opening backwards, quicker than it came (`pace` of its length). Sits on what holds the words (Panel has one; the
// Settings window's body too) as a property named `reverse`, which Typer and Arrive look for up their parents.
// While it opens, every typed word (components/Typer, TypeOn) and every arriving line (components/Arrive)
// marks when it was done; when `leaving` turns true each goes in reverse: what came last goes first, a word
// backspaces at about the pace it typed, and `gone` (the holder's own fade and drop) comes at the end, as
// it was the first thing in.
QtObject {
    id: root
    property bool leaving: false
    // plain properties set in handlers, not bindings: a Behavior reading a binding that changes in the same
    // step can see the old value, and the fade then ran with the words still on
    property bool gone: true            // from the start: it fades in
    property bool out: false            // leaving: set just before `gone` turns true

    // how long the opening took: from `leaving` turning false to the last thing done (2.5 s at most counts:
    // a word that types again later, a turned month, is not part of the opening)
    property real openedAt: 0
    property real openEnd: 0
    readonly property real openMs: Math.min(1800 * Theme._m, openEnd - openedAt)
    readonly property real pace: 0.3                    // the close takes this much of the opening's time
    function mark(t) { if (t - openedAt < 2500) openEnd = Math.max(openEnd, t); }
    // when something done at time t goes on closing: mirrored about the opening
    function backDelay(t) { return t > 0 ? Math.max(0, Math.round((openMs - (t - openedAt)) * pace)) : 0; }

    onLeavingChanged: {
        if (leaving) { fade.interval = Math.max(1, Math.round(openMs * pace - Theme.mBase)); fade.restart(); return; }
        fade.stop(); out = false; gone = false;
        openedAt = Date.now(); openEnd = openedAt;
    }
    // the holder fades in as the first words start, so it fades out as the last ones end
    property Timer fade: Timer { onTriggered: { root.out = true; root.gone = true; } }
}
