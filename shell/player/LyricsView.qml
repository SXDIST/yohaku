pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import qs.services

// Lyrics, time-synced where a source has them (services/Lyrics.qml). The lines drift up without a seam: the
// view follows a smooth curve through the moments the lines begin, so its speed never jumps. The sung line is
// larger (a scale, so nothing below it moves) and is lit word by word: the word being sung fills from left
// to right with a soft front, glows for a moment and settles; sung words stay lit, the rest wait dim. Past
// lines fall back. Click a line to jump there. Plain (unsynced) lyrics scroll as text.
Item {
    id: root
    clip: true

    // ── the clock: the polled position, run on between polls frame by frame (only while shown and synced).
    // Small differences to the player are eased out, a seek is followed at once.
    property real clock: Media.position
    property bool still: false            // paused and settled: no frames
    readonly property bool running: visible && Lyrics.synced && !still
    readonly property int cur: Lyrics.indexAt(clock + 0.1)
    Connections {
        target: Media
        function onPositionChanged() { root.still = false; }
        function onPlayingChanged() { root.still = false; }
    }
    Connections { target: Lyrics; function onLinesChanged() { root.still = false; } }
    FrameAnimation {
        running: root.running
        onTriggered: root.step(Math.min(0.1, frameTime))
    }
    // back from the equalizer: the song went on meanwhile, so the lines start where they are now, not glide there
    onVisibleChanged: {
        if (!visible || !Lyrics.synced) return;
        clock = Media.now();
        const p = path(clock);
        if (!isNaN(p)) list.contentY = p - list.anchorY;
    }

    // where the view's anchor should be at time c: a monotone cubic through each line's middle at the time it
    // begins (tangents by harmonic mean), so the drift is continuous in place and in speed
    function knot(j) { const it = list.itemAtIndex(j); return it ? it.y + it.height / 2 : NaN; }
    function slope(a, b) { return a > 0 && b > 0 ? 2 / (1 / a + 1 / b) : 0; }
    function path(c) {
        const L = Lyrics.lines, n = L.length;
        let i = Lyrics.indexAt(c);
        if (i < 0) return knot(0);
        if (i >= n - 1) return knot(n - 1);
        const t0 = L[i].t, t1 = L[i + 1].t, p0 = knot(i), p1 = knot(i + 1);
        if (isNaN(p0) || isNaN(p1)) return NaN;
        const h = Math.max(0.05, t1 - t0), s = (p1 - p0) / h;
        const pa = i > 0 ? knot(i - 1) : NaN, pb = i + 2 < n ? knot(i + 2) : NaN;
        const sa = isNaN(pa) ? s : (p0 - pa) / Math.max(0.05, t0 - L[i - 1].t);
        const sb = isNaN(pb) ? s : (pb - p1) / Math.max(0.05, L[i + 2].t - t1);
        const m0 = slope(sa, s), m1 = slope(s, sb);
        const u = Math.min(1, (c - t0) / h), u2 = u * u, u3 = u2 * u;
        return (2 * u3 - 3 * u2 + 1) * p0 + (u3 - 2 * u2 + u) * h * m0 + (3 * u2 - 2 * u3) * p1 + (u3 - u2) * h * m1;
    }
    signal tick(real dt)                  // each frame, after the clock moved: the sung lines' fills follow
    function step(dt) {
        const told = Media.now();
        const guess = clock + (Media.playing ? dt : 0);
        clock = Math.abs(told - guess) > 0.5 ? told : guess + (told - guess) * Math.min(1, dt * 3);
        tick(dt);
        const p = path(clock);
        if (isNaN(p)) { list.positionViewAtIndex(Math.max(0, cur), ListView.Center); return; }   // a far seek
        const want = p - list.anchorY, d = want - list.contentY;
        // a seek glides over in a moment; the drift itself is followed closely
        list.contentY += Math.abs(d) < 0.05 ? d : d * (1 - Math.exp(-dt * (Math.abs(d) > 40 ? 7 : 14)));
        if (!Media.playing && Math.abs(d) < 0.05) still = true;
    }

    // ── synced
    ListView {   // wheel: none — follows the song, never scrolled by hand
        id: list
        visible: Lyrics.synced
        anchors { fill: parent; leftMargin: Theme.px(56); rightMargin: Theme.px(56) }
        model: Lyrics.synced ? Lyrics.lines : []
        interactive: false
        readonly property real anchorY: height * 0.42      // where the sung line's middle rides
        topMargin: height; bottomMargin: height
        cacheBuffer: height
        delegate: Item {
            id: ln
            required property var modelData
            required property int index
            readonly property bool current: index === root.cur
            readonly property bool past: index < root.cur
            // the line's emphasis, 0..1: scale, tone and the timecode follow it together
            property real grow: current ? 1 : 0
            Behavior on grow { NumberAnimation { duration: Theme.mSlow * 1.5; easing.type: Easing.InOutCubic } }
            readonly property real s: 0.8 + 0.2 * grow
            width: ListView.view.width
            height: tx.implicitHeight + Theme.px(16)      // fixed: the layout never moves under the scroll

            Text {   // timecode, on the first row of the scaled line
                readonly property real row: tx.font.pixelSize * tx.lineHeight
                y: body.y + body.height / 2 * (1 - ln.s) + row * ln.s / 2 - height / 2
                width: Theme.px(52)
                text: Media.fmt(ln.modelData.t)
                color: Theme.ink
                opacity: 0.16 + 0.5 * ln.grow
                font.family: Theme.fMono; font.pixelSize: Theme.px(11)
            }
            Item {
                id: body
                x: Theme.px(52); y: Theme.px(8)
                width: parent.width - x; height: tx.implicitHeight
                scale: ln.s; transformOrigin: Item.Left
                opacity: ln.past ? 0.2 : 1
                Behavior on opacity { NumberAnimation { duration: Theme.mSlow * 2.5; easing.type: Easing.InOutCubic } }
                // the line as one text: shown when not sung (the sung line is laid over it word by word)
                Text {
                    id: tx
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: ln.modelData.text || "♪"
                    color: Theme.ink
                    visible: words.status !== Loader.Ready
                    opacity: ln.past || ln.current ? 1 : 0.42       // a past line is dimmed as a whole (body)
                    Behavior on opacity { NumberAnimation { duration: Theme.mSlow * 2; easing.type: Easing.OutCubic } }
                    font.family: Theme.fDisplay; font.weight: Font.Light; font.pixelSize: Theme.px(36)
                    lineHeight: 1.15
                }
                // the sung line word by word; the line before stays so until its last word has filled and faded
                Loader {
                    id: words
                    readonly property var ws: ln.modelData.words
                    readonly property real end: ws.length ? ws[ws.length - 1].e : 0
                    active: ws.length > 0 && (ln.current || (ln.index === root.cur - 1 && root.clock < end + 1.5))
                    width: parent.width
                    sourceComponent: Flow {
                        id: flow
                        width: tx.width
                        spacing: space.advanceWidth
                        TextMetrics { id: space; font: tx.font; text: " " }
                        // one fill runs through the line, in letters: where the singing is (each word spread over
                        // its time, at least a short sweep so none flips at once), followed by a critically damped
                        // spring — continuous in place and speed whatever the source's times or the clock do
                        readonly property var at: {
                            let c = 0;
                            return words.ws.map(w => {
                                const n = Math.max(1, w.text.length), o = { c, n, t: w.t, e: Math.max(w.e, w.t + Math.min(0.35, 0.05 * n + 0.08)) };
                                c += n; return o;
                            });
                        }
                        function want(t) {
                            let p = 0;
                            for (const a of at) p += a.n * Math.max(0, Math.min(1, (t - a.t) / (a.e - a.t)));
                            return p;
                        }
                        property real p: want(root.clock + 0.12)    // until the first frame: where the singing is
                        property real v: 0
                        Connections {
                            target: root
                            function onTick(dt) {
                                const goal = flow.want(root.clock + 0.12), w = 16;   // 0.12 s lead ≈ the spring's lag
                                let p = flow.p, v = flow.v;
                                for (let k = Math.ceil(dt / 0.008), h = dt / k; k > 0; k--) {
                                    v += (w * w * (goal - p) - 2 * w * v) * h;
                                    p += v * h;
                                }
                                if (Math.abs(goal - p) < 0.02 && Math.abs(v) < 0.2) { p = goal; v = 0; }   // arrived: a word ends sung
                                flow.v = v; flow.p = p;
                            }
                        }
                        Repeater {
                            model: words.ws
                            LyricWord {
                                required property int index
                                clock: root.clock
                                k: Math.max(0, Math.min(1, (flow.p - flow.at[index].c) / flow.at[index].n))
                                font: tx.font; lineHeight: tx.lineHeight
                            }
                        }
                    }
                }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.seek(ln.modelData.t) }
        }
    }

    // ── plain
    Scroll {
        visible: Lyrics.status === "plain"
        anchors { fill: parent; leftMargin: Theme.px(56); rightMargin: Theme.px(56); topMargin: Theme.px(44) }
        contentHeight: plain.implicitHeight + Theme.px(60)
        clip: true
        Text {
            id: plain
            width: parent.width
            text: Lyrics.status === "plain" ? Lyrics.lines.map(l => l.text).join("\n") : ""
            wrapMode: Text.Wrap; lineHeight: 1.5
            color: Theme.ink2; font.family: Theme.fDisplay; font.weight: Font.Light; font.pixelSize: Theme.px(20)
        }
    }

    // ── no lyrics: say why, offer a wider search
    Column {
        visible: !Lyrics.synced && Lyrics.status !== "plain"
        anchors { left: parent.left; leftMargin: Theme.px(56 + 52); verticalCenter: parent.verticalCenter }
        spacing: Theme.px(18)
        Text {
            text: !Media.has ? "Play something." : Lyrics.status === "loading" ? "Looking for the words…" : Lyrics.status === "instrumental" ? "Instrumental."
                : Lyrics.status === "error" ? "No source answered." : "No lyrics for this one."
            color: Theme.ink2; font.family: Theme.fDisplay; font.weight: Font.Light; font.italic: true; font.pixelSize: Theme.px(30)
        }
        Rectangle {
            visible: Media.has && (Lyrics.status === "none" || Lyrics.status === "error")
            width: wl.implicitWidth + Theme.px(20); height: Theme.px(28)
            color: wh.containsMouse ? Theme.ink : "transparent"; border.width: 1; border.color: Theme.ink3
            Label { id: wl; anchors.centerIn: parent; text: "Search again"; color: wh.containsMouse ? Theme.base : Theme.ink }
            MouseArea { id: wh; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Lyrics.searchLoose() }
        }
    }

    // the edges fade into the panel
    Rectangle { width: parent.width; height: parent.height * 0.3; gradient: Gradient { GradientStop { position: 0; color: Theme.base } GradientStop { position: 1; color: "transparent" } } }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: parent.height * 0.28; gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: Theme.base } } }

    Label {
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: Theme.px(24); bottomMargin: Theme.px(18) }
        visible: Lyrics.synced || Lyrics.status === "plain"
        text: (Lyrics.byWord ? "Word by word" : Lyrics.synced ? "Synced" : "Plain") + (Lyrics.source ? " · " + Lyrics.source : "") + (Lyrics.heard ? " · timed from the audio" : "")
    }
}
