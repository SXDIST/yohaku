import QtQuick
import qs

// Writes Texts away the way Typer backspaces a word, for any Text (wrapped, elided): a hairline caret stands
// after what is left and eats it back, one Text after another in the order of `texts` (put what was written
// last first), each from where it visibly ends (an elided one from its ellipsis). A character every `perChar` ms,
// but all of them in `most` ms at most, so a long body goes quicker, not longer. It takes the Texts' `text`
// over (their bindings break), so it is for what is about to go. start(delay); `done` when the last is gone.
Item {
    id: root
    property list<Item> texts
    property real perChar: 20
    property real most: 600
    readonly property bool running: wait.running || tick.running
    signal done()

    property var _todo: []                      // [{t, s}] still to go, the current one first
    property real _ms: 20                       // ms a character, this run
    property real _owed: 0
    property Item cur: null                     // the Text the caret stands in
    property Item last: null                    // … or stood in last (the caret fades there)
    property real _ex: 0                        // where the current Text's last line ends, in its own coordinates
    property real _ey: 0
    property real _eh: 0

    // whatever goes wrong in measuring, the Texts still go and `done` still comes (what waits for it never hangs)
    function start(delay) {
        if (running || _todo.length) return;
        const todo = [];
        let n = 0;
        try {
            for (const t of texts) {
                if (!t || !t.visible || !t.text) continue;
                const s = shown(t);
                todo.push({ t: t, s: s });
                n += s.length;
            }
        } catch (e) {
            console.warn("Unwrite:", e);
            for (const t of texts) if (t) t.text = "";
            done();
            return;
        }
        if (Theme._m === 0 || !n) { for (const x of todo) x.t.text = ""; done(); return; }
        _todo = todo;
        _ms = Math.min(perChar, most / n) * Theme._m;
        _owed = 0;
        wait.interval = Math.max(1, Math.round(delay * Theme._m));
        wait.restart();
    }
    // what a Text shows of its text: all of it, or up to where it elides with the ellipsis as one more character
    function shown(t) {
        const full = t.text;
        t.text = full;                          // the binding's value, now held
        if (!t.truncated) return full;
        let lo = 0, hi = full.length;
        while (lo < hi) {
            const m = (lo + hi + 1) >> 1;
            t.text = full.slice(0, m) + "…";
            if (t.truncated) hi = m - 1; else lo = m;
        }
        const s = full.slice(0, lo).replace(/\s+$/, "") + "…";     // (QML's JS has no trimEnd)
        t.text = s;
        return s;
    }
    function place() {
        const t = cur;
        if (!t) return;
        const p = t.text ? mapFromItem(t, _ex, _ey + _eh / 2) : mapFromItem(t, 0, t.height / 2);
        caret.x = Math.round(p.x + (t.text ? Math.max(2, Math.round(t.font.pixelSize * 0.13)) : 0));
        caret.y = Math.round(p.y - caret.height / 2);
    }

    // the end of the current Text's last line, as it lays out each shorter text. Listening moves Qt onto another
    // layout path that puts a line's extra height (lineHeight) above it instead of below: put the line back
    Connections {
        target: root.cur
        function onLineLaidOut(line) {
            const t = root.cur;
            line.y = line.number * line.height;
            root._ex = line.x + line.implicitWidth;
            root._ey = line.y;
            root._eh = t.lineHeightMode === Text.ProportionalHeight && t.lineHeight > 0 ? line.height / t.lineHeight : line.height;
        }
    }
    Timer { id: wait; onTriggered: tick.start() }
    Timer {
        id: tick
        interval: 16
        repeat: true
        onTriggered: {
            root._owed += interval / root._ms;
            let k = Math.floor(root._owed);
            root._owed -= k;
            while (k > 0 && root._todo.length) {
                const x = root._todo[0];
                if (root.cur !== x.t) { root.cur = x.t; root.last = x.t; }
                const cut = Math.min(k, x.s.length);
                x.s = x.s.slice(0, x.s.length - cut);
                k -= cut;
                x.t.text = x.s;
                if (!x.s.length) root._todo.shift();
            }
            root.place();
            if (!root._todo.length) { stop(); root.cur = null; root.done(); }
        }
    }
    Rectangle {
        id: caret
        width: 1
        height: root.last ? Math.round(root.last.font.pixelSize * 0.8) : 0
        color: root.last ? root.last.color : Theme.ink
        opacity: root.cur ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } }
    }
}
