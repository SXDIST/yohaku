import QtQuick
import qs

// Brings its parent in when it is made: clear and a little low, then after `delay` ms it fades and rises into
// place, as the lines of the sheet of shortcuts and of Settings do under their typed names. `on`: false, it is
// simply there (a list refilled later, a search). `auto`: false waits for go() (a group that starts later).
// Inside a closing Panel it goes the same way back, at the mirror of the moment it arrived (components/Reverse).
// The parent must not have a transform of its own.
Item {
    id: root
    property bool on: true
    property bool auto: true
    property int delay: 0
    readonly property Item it: parent
    visible: false

    property QtObject host: null                // the Reverse of what it sits in (components/Reverse)
    readonly property bool away: !!host && host.leaving
    property real doneAt: 0
    property int leaveDelay: 0

    Translate { id: lift }
    Component.onCompleted: {
        for (let p = parent; p; p = p.parent) if (p.reverse) { host = p.reverse; break; }
        if (!it) return;
        it.transform = [lift];
        if (!on || Theme._m === 0) { doneAt = Date.now(); return; }
        it.opacity = 0; lift.y = Theme.px(3);
        if (auto) go();
    }
    // hidden when made (doneAt 0), it comes whatever `on` says by now: a sheet settling meanwhile must not
    // leave its late lines clear
    function go() { if (doneAt === 0 && !come.running) come.start(); }
    onAwayChanged: {
        if (away) { come.stop(); leaveDelay = host.backDelay(doneAt); leave.restart(); }
        else { leave.stop(); if (it) it.opacity = 1; lift.y = 0; }
    }
    SequentialAnimation {
        id: come
        PauseAnimation { duration: Math.round(root.delay * Theme._m) }
        ParallelAnimation {
            NumberAnimation { target: root.it; property: "opacity"; to: 1; duration: Theme.mBase; easing.type: Easing.OutCubic }
            NumberAnimation { target: lift; property: "y"; to: 0; duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph }
        }
        ScriptAction { script: { root.doneAt = Date.now(); if (root.host) root.host.mark(root.doneAt); } }
    }
    SequentialAnimation {
        id: leave
        PauseAnimation { duration: root.leaveDelay }
        ParallelAnimation {
            NumberAnimation { target: root.it; property: "opacity"; to: 0; duration: Theme.mFast; easing.type: Easing.InCubic }
            NumberAnimation { target: lift; property: "y"; to: Theme.px(3); duration: Theme.mFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeOut }
        }
    }
}
