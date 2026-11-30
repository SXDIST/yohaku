import QtQuick
import qs

// Smooth wheel scrolling for a Flickable or ListView. The shell uses it through Scroll and ScrollList;
// inside a view it lies under the content, so sliders and lists that take the wheel themselves still get
// it first.
//
// A wheel notch moves a target and the view follows it on a critically damped spring: quick notches add
// up, the speed never jumps, nothing overshoots. A touchpad scrolls smoothly by itself, so its events go
// on to the view with its own momentum. On Wayland both send pixel deltas; only a touchpad's come in
// phases (begin/update/end), a wheel's have none.
//
// Steps are taken once per frame of this window (afterAnimating), not by Qt's animation clock: with more
// than one window shown (bar, wallpaper, this one) Qt ticks animations from a 6 ms system timer that drifts
// against the screen's vsync, so a timer-driven scroll gets two steps on one frame and none on the next.
//
// glideTo(y) / glideBy(d) glide there too (keys). Anything else that moves the view (drag, scrollbar, a
// page change, the selection) stops the glide. It costs nothing while still.
MouseArea {
    id: root
    required property Flickable flick
    property real notch: Theme.px(110)   // one wheel notch
    property real omega: 22              // spring, 1/s: ~95 % of a single notch in 215 ms

    readonly property real minY: flick.originY - flick.topMargin
    readonly property real maxY: Math.max(minY, flick.originY + flick.contentHeight + flick.bottomMargin - flick.height)
    property real dest: 0
    property real vel: 0                 // px/s
    property real last: 0                // what we set, to tell when someone else moved the view
    property bool gliding: false
    // frame pacing, learnt from this window's frames
    property real stamp: 0
    property real frame: 1000 / 144
    property var gaps: []

    readonly property var win: root.Window.window

    // under the rows, across the whole content. Declared inside a Flickable it lands in the contentItem by
    // itself; a ListView keeps it as its own child, and there it never gets the wheel
    anchors.fill: parent
    z: -1
    acceptedButtons: Qt.NoButton
    Component.onCompleted: if (parent !== flick.contentItem) parent = flick.contentItem

    function clamp(v) { return Math.max(minY, Math.min(maxY, v)); }
    function glideTo(v) {
        dest = clamp(v);
        if (!gliding) { last = flick.contentY; vel = 0; stamp = 0; gliding = true; }
        if (win) win.update();
    }
    // from where the glide is heading, so repeated steps add up
    function glideBy(d) { glideTo((gliding ? dest : flick.contentY) + d); }
    function stop() { gliding = false; vel = 0; }

    onWheel: ev => {
        if (ev.phase !== Qt.NoScrollPhase || ev.angleDelta.y === 0 || !flick.interactive) {
            stop(); ev.accepted = false; return;
        }
        glideBy(-ev.angleDelta.y / 120 * notch);
    }

    Connections {
        target: root.win
        enabled: root.gliding
        function onAfterAnimating() { root.step(); }
    }

    function step() {
        // someone else moved the view: let them have it
        if (Math.abs(flick.contentY - last) > 0.5 || flick.dragging || flick.flicking) { stop(); return; }
        const now = Date.now();
        let frames = 1;
        if (stamp) {
            const g = now - stamp;
            // a second sync inside one frame (an expose, an extra update): this frame has its step already
            if (g < frame / 2) { if (win) win.update(); return; }
            if (g > 0 && g < 50) {
                gaps.push(g);
                if (gaps.length > 7) gaps.shift();
                frame = gaps.slice().sort((a, b) => a - b)[gaps.length >> 2];   // the short ones: missed frames come as 2×
            }
            frames = Math.max(1, Math.min(4, Math.round(g / frame)));   // a dropped frame counts double
        }
        stamp = now;
        // equal steps per shown frame: frames reach the screen at vsync, whenever this code ran
        const dt = frame / 1000, to = Math.min(dest, maxY);
        let p = flick.contentY, v = vel;
        for (let i = 0; i < frames; i++) {
            v += (omega * omega * (to - p) - 2 * omega * v) * dt;
            p += v * dt;
        }
        if (p <= minY || p >= maxY) { p = clamp(p); v = 0; }
        if (Math.abs(to - p) < 0.5 && Math.abs(v) < 20) { p = to; gliding = false; v = 0; }
        vel = v;
        flick.contentY = p;
        last = flick.contentY;
        if (gliding && win) win.update();
    }
}
