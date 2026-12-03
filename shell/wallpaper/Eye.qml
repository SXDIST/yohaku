import QtQuick
import qs
import qs.services

// The live eye (Settings → Wallpaper → Eye): a drawn picture (assets/eye/, made by dev/eye/) that
// shaders/gaze.frag moves; this item only says where it looks, how open it is and how wide the slit.
//
// It looks at `target` (this item's coordinates) as if that point stood `depth` in front of the screen, on a
// critically damped spring: quick, no overshoot. blink() shuts and opens it in a third of a second. With
// `alive`, it also blinks now and then by itself and, when nothing has moved for a while, glances aside and back.
// Steps are taken once per frame of its window (afterAnimating, as components/SmoothWheel does) and only while
// something moves: a still eye costs no frames at all.
ShaderEffect {
    id: eye

    property point target: Qt.point(width / 2, height * 0.5)
    property bool hasTarget: false
    property bool alive: false
    property real dpr: 1

    readonly property real depth: height * 0.7
    // where the eye is on the item: the picture (2560×1440) fills it as PreserveAspectCrop does
    readonly property real _k: Math.max(width / 2560, height / 1440)
    readonly property point eyeAt: Qt.point(width / 2 + (1250 - 1280) * _k, height / 2 + (705 - 720) * _k)
    // the eye's resting state
    property real lookX: 0
    property real lookY: 0
    property real openness: 1
    property real pupilNow: 0.4

    // what the shader reads
    property vector2d size: Qt.vector2d(width, height)
    property vector2d look: Qt.vector2d(lookX, lookY)
    property real open: openness
    property real pupil: pupilNow
    property var base: baseImg
    property var eyeball: ballImg
    // the picture, decoded no larger than needed here (the shader reads it by fractions, so any size will do)
    Image {
        id: baseImg
        source: Qt.resolvedUrl("../assets/eye/base.webp")
        visible: false; cache: false; smooth: true
        sourceSize.width: Math.min(2560, Math.ceil(eye.width * eye.dpr))
    }
    Image {
        id: ballImg
        source: Qt.resolvedUrl("../assets/eye/eyeball.webp")
        visible: false; cache: false; smooth: true
    }
    fragmentShader: Qt.resolvedUrl("../shaders/gaze.frag.qsb")

    // ── where it wants to be ─────────────────────────────────────────────
    property real _tx: 0
    property real _ty: 0
    property real _vx: 0
    property real _vy: 0
    property real _pupil: 0.4
    property real _blink: -1          // seconds into a blink, -1 = none
    property real _glanceX: 0         // an idle glance aside, added to the aim
    property real _glanceY: 0
    property bool _moving: false
    property real _stamp: 0

    onTargetChanged: aim(true)
    onHasTargetChanged: aim(true)
    onWidthChanged: aim(false)
    onHeightChanged: aim(false)

    function aim(moved) {
        let tx = 0, ty = 0, near = 0;
        if (hasTarget) {
            const dx = target.x - eyeAt.x, dy = eyeAt.y - target.y;
            tx = Math.atan2(dx, depth);
            ty = Math.atan2(dy, depth);
            near = Math.exp(-Math.hypot(dx, dy) / (height * 0.3));
        }
        if (moved && (_glanceX || _glanceY)) { _glanceX = 0; _glanceY = 0; glanceBack.stop(); }
        // the iris is big: it may only go so far before the lids hide it
        _tx = Math.max(-0.5, Math.min(0.5, tx + _glanceX));
        _ty = Math.max(-0.12, Math.min(0.18, ty + _glanceY));
        // wider when the pointer comes close, as if it looked harder
        _pupil = 0.3 + 0.45 * near;
        if (moved && alive) idle.restart();
        wake();
    }

    function blink() {
        _blink = 0;
        wake();
    }

    function wake() {
        if (Theme._m === 0) {               // no motion: it simply is where it looks
            lookX = _tx; lookY = _ty; pupilNow = _pupil; _vx = 0; _vy = 0;
            if (_blink < 0) return;
        }
        if (!_moving) { _moving = true; _stamp = 0; }
        if (eye.Window.window) eye.Window.window.update();
    }

    // shut fast, hold a moment, open slower
    function shutAt(t) {
        if (t < 0.085) { const u = t / 0.085; return 1 - u * u; }
        if (t < 0.13) return 0;
        if (t < 0.34) { const u = (t - 0.13) / 0.21; return 1 - Math.pow(1 - u, 3) * 1; }
        return -1;
    }

    Connections {
        target: eye.Window.window
        enabled: eye._moving
        function onAfterAnimating() { eye.step(); }
    }

    function step() {
        const now = Date.now();
        let dt = _stamp ? (now - _stamp) / 1000 : 1 / 60;
        _stamp = now;
        if (dt <= 0.002) { if (eye.Window.window) eye.Window.window.update(); return; }   // a second sync in one frame
        dt = Math.min(dt, 0.1);
        const w = 22;                       // spring, 1/s: about 0.2 s to get there
        let x = lookX, y = lookY, vx = _vx, vy = _vy;
        for (let left = dt; left > 0; left -= 1 / 240) {
            const h = Math.min(left, 1 / 240);
            vx += (w * w * (_tx - x) - 2 * w * vx) * h; x += vx * h;
            vy += (w * w * (_ty - y) - 2 * w * vy) * h; y += vy * h;
        }
        lookX = x; lookY = y; _vx = vx; _vy = vy;
        pupilNow += (_pupil - pupilNow) * (1 - Math.exp(-dt * 5));
        if (_blink >= 0) {
            _blink += dt;
            const o = shutAt(_blink);
            if (o < 0) { _blink = -1; openness = 1; } else openness = o;
        }
        const still = Math.abs(_tx - x) < 0.0005 && Math.abs(_ty - y) < 0.0005 && Math.abs(vx) + Math.abs(vy) < 0.002
                   && Math.abs(_pupil - pupilNow) < 0.002 && _blink < 0;
        if (still) { lookX = _tx; lookY = _ty; _vx = 0; _vy = 0; pupilNow = _pupil; _moving = false; return; }
        if (eye.Window.window) eye.Window.window.update();
    }

    // ── by itself ────────────────────────────────────────────────────────
    // a blink every few seconds, now and then two
    Timer {
        id: selfBlink
        running: eye.alive && Theme._m > 0
        interval: 4000
        onTriggered: {
            eye.blink();
            if (Math.random() < 0.15) twice.start();
            interval = 2800 + Math.random() * 6000;
        }
    }
    Timer { id: twice; interval: 380; onTriggered: eye.blink() }
    // nothing moved for a while: a glance aside, and back
    Timer {
        id: idle
        running: eye.alive && Theme._m > 0
        interval: 9000
        onTriggered: {
            eye._glanceX = (Math.random() - 0.5) * 0.7;
            eye._glanceY = (Math.random() - 0.5) * 0.2;
            eye.aim(false);
            glanceBack.interval = 900 + Math.random() * 1600;
            glanceBack.restart();
        }
    }
    Timer {
        id: glanceBack
        onTriggered: {
            eye._glanceX = 0; eye._glanceY = 0;
            eye.aim(false);
            idle.interval = 6000 + Math.random() * 9000;
            idle.restart();
        }
    }
}
