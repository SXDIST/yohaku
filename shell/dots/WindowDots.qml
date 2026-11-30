pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.services

// Dots over the windows without focus (Settings → Windows → Dots over the others), on stock niri.
//
// niri draws no pattern over a window, so the shell does it from above: a click-through layer on the top layer
// (under fullscreen windows, over the others), the size of the area windows tile in (it keeps out of the
// bar's exclusive zone like a window would). niri tells where floating windows are, but not tiled ones, so
// those are laid out here the way niri does it (layout/scrolling.rs): columns side by side with the gaps,
// the view put by "Centre focus" (Always: exact; Never / When needed follow niri's rules from where the
// view was, so they can drift after a touchpad swipe or a shell restart). A niri that reports tiled
// positions too (angel-niri) is used as it is.
//
// Motion: every niri movement here is one critically damped spring (stiffness 800: horizontal view,
// window movement and resize; niri/config.kdl and niri's defaults), so each rect follows its target on the
// same spring, slowed by niri's slowdown. It still starts a frame after niri; the dots fade with speed, so
// what lags is not seen. They dissolve in (240 ms) when a window loses focus and out (140 ms) when it gets it.
// Nothing runs while nothing moves: one layer texture niri blends, no redraws, no timers.
PanelWindow {
    id: w
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    color: "transparent"
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "yohaku-dots"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    readonly property string output: screen ? screen.name : ""
    readonly property real dpr: screen ? screen.devicePixelRatio : 1
    // the layer starts below a bar at the top: niri's positions are the output's
    readonly property real offY: !Theme.barBottom && screen ? screen.height - height : 0

    // the look, from Settings: dots of 2 px with 1 px between, like the covers and the dot wallpaper.
    // "matrix": dark gaps and lightly dimmed dots, so the window shows as a dot matrix of itself (How many
    // dots = how dim); "bone" / "dark": a screen of such dots over it (How many dots = how many).
    readonly property string tone: Prefs.data.inactiveDotsTone
    readonly property bool even: Prefs.data.inactiveDots === "even"
    readonly property real amount: Prefs.data.inactiveDotsAmount
    readonly property real dot: Math.max(1, Math.round(2 * dpr)) / dpr
    readonly property real gap: Math.max(1, Math.round(dpr)) / dpr
    function _pm(r, g, b, a) { return Qt.rgba(r * a, g * a, b * a, a); }   // premultiplied
    readonly property color dotColor: tone === "bone" ? _pm(0.804, 0.769, 0.729, 0.42)
                                    : tone === "dark" ? _pm(0, 0, 0, 0.85) : _pm(0, 0, 0, 0.12 + 0.5 * amount)
    readonly property color gapColor: tone === "matrix" ? _pm(0, 0, 0, 0.92) : "transparent"
    readonly property real coverage: tone === "matrix" ? 1 : amount
    // niri's clock: "reduced" runs at half length, Duration stretches it; "off" stops every animation
    readonly property real slowdown: Prefs.motion === "reduced" ? 0.5 * (Prefs.data.motionSpeed || 1) : (Prefs.data.motionSpeed || 1)
    readonly property bool still: Prefs.motion === "off"

    // ── where the windows are ─────────────────────────────────────────────
    readonly property var ws: Niri.workspaces.find(x => x.output === output && x.active) || null
    readonly property int wsId: ws ? ws.id : -1
    property int shownWs: -1                 // the workspace the dots are drawn for
    property var _views: ({})                // wsId → {win: active tiled window, pos: view x}

    // niri's compute_new_view_offset: keep the view if the column is visible, else the nearer edge
    function _fitRaw(cur, vw, colX, colW, gaps) {
        if (vw <= colW) return 0;
        const pad = Math.max(0, Math.min((vw - colW) / 2, gaps));
        const nx = colX - pad, nrx = colX + colW + pad;
        if (cur <= nx && nrx <= cur + vw) return -(colX - cur);
        return Math.abs(cur - nx) <= Math.abs(cur + vw - nrx) ? -pad : -(vw - pad - colW);
    }

    function layout() {
        const D = Prefs.data, gaps = D.gaps;
        const ax = D.strutsH, ay = D.strutsV, aw = Math.max(0, width - 2 * D.strutsH), ah = Math.max(0, height - 2 * D.strutsV);
        const wins = wsId < 0 ? [] : Niri.windowsOn(wsId);
        const out = [];
        const fit = (target, colX, colW) => _fitRaw(target + ax, aw, colX, colW, gaps) - ax;
        const centred = (target, colX, colW) => aw <= colW ? fit(target, colX, colW) : -(aw - colW) / 2 - ax;

        // columns, as niri numbers them (1-based)
        const cols = [];
        let exact = true;
        for (const win of wins) {
            const L = win.layout;
            if (!L || !L.pos_in_scrolling_layout) continue;
            const ci = L.pos_in_scrolling_layout[0] - 1;
            if (!cols[ci]) cols[ci] = { w: 0, tiles: [] };
            cols[ci].w = Math.max(cols[ci].w, L.tile_size[0]);
            cols[ci].tiles.push({ win: win, ti: L.pos_in_scrolling_layout[1], tw: L.tile_size[0], th: L.tile_size[1] });
            if (!L.tile_pos_in_workspace_view) exact = false;
        }
        for (let i = 0; i < cols.length; i++) if (!cols[i]) cols[i] = { w: 0, tiles: [] };

        if (exact) {
            for (const c of cols) for (const t of c.tiles) {
                const p = t.win.layout.tile_pos_in_workspace_view;
                out.push({ win: t.win, x: p[0], y: p[1] - offY, w: t.tw, h: t.th });
            }
        } else if (cols.length) {
            const xs = [];
            let x = 0;
            for (const c of cols) { xs.push(x); x += c.w + gaps; }
            const colOf = id => cols.findIndex(c => c.tiles.some(t => t.win.id === id));
            const v = _views[wsId] || null;
            const activeId = Niri.activeWindowOf(wsId);
            let a = activeId !== null ? colOf(activeId) : -1;
            const activeWin = a >= 0 ? activeId : (v && colOf(v.win) >= 0 ? v.win : cols[0].tiles[0].win.id);
            if (a < 0) a = colOf(activeWin);
            const centre = D.centerColumn === "always" || (D.centerSingle && cols.length <= 1);
            const cw = cols[a].w;
            let off;
            if (centre) off = centred(0, xs[a], cw);
            // never seen (a shell start): as if the view began at the first column and niri moved it as little
            // as it does, which is where columns opened one after another end up
            else if (!v) off = fit(-gaps - ax, xs[a], cw);
            else if (v.win === activeWin) {
                off = v.off;                                               // same column: niri keeps the offset…
                const pos = xs[a] + off;
                if (xs[a] < pos + ax || xs[a] + cw > pos + ax + aw) off = fit(pos, xs[a], cw);   // …while it fits
            } else {
                const prev = colOf(v.win);
                if (D.centerColumn === "on-overflow" && prev >= 0 && prev !== a) {
                    const src = prev > a ? Math.min(a + 1, cols.length - 1) : Math.max(a - 1, 0);
                    const total = (xs[src] < xs[a] ? xs[a] - xs[src] + cw : xs[src] - xs[a] + cols[src].w) + gaps * 2;
                    off = total <= aw ? fit(v.pos, xs[a], cw) : centred(v.pos, xs[a], cw);
                } else off = fit(v.pos, xs[a], cw);
            }
            const pos = xs[a] + off;
            _views[wsId] = { win: activeWin, off: off, pos: pos };

            for (let i = 0; i < cols.length; i++) {
                const c = cols[i];
                c.tiles.sort((p, q) => p.ti - q.ti);
                const sum = c.tiles.reduce((s, t) => s + t.th, 0) + gaps * (c.tiles.length - 1);
                const tabbed = c.tiles.length > 1 && sum > ah - 2 * gaps + 1;
                let y = ay + gaps;
                for (const t of c.tiles) {
                    const full = t.th >= height - 0.5;                     // maximized to the edges: no gaps
                    out.push({ win: t.win, x: xs[i] - pos + (centre ? (c.w - t.tw) / 2 : 0), y: full ? 0 : y, w: t.tw, h: t.th });
                    if (!tabbed) y += t.th + gaps;
                }
            }
        }

        // floating windows: niri says where they are
        let hole = null;
        for (const win of wins) {
            const L = win.layout;
            if (!L || L.pos_in_scrolling_layout || !L.tile_pos_in_workspace_view) continue;
            const r = { win: win, x: L.tile_pos_in_workspace_view[0], y: L.tile_pos_in_workspace_view[1] - offY, w: L.tile_size[0], h: L.tile_size[1], floating: true };
            out.push(r);
            if (win.is_focused) hole = r;
        }
        return out.map(r => ({
            wid: r.win.id, tx: r.x, ty: r.y, tw: r.w, th: r.h,
            dim: !r.win.is_focused && !(r.w >= width && r.h >= height),
            // the focused window floats above: no dots over it (floating windows are above tiled ones)
            hx: hole && r !== hole ? hole.x - r.x : 0, hy: hole && r !== hole ? hole.y - r.y : 0,
            hw: hole && r !== hole ? hole.w : 0, hh: hole && r !== hole ? hole.h : 0
        }));
    }

    // keyed rows: a window keeps its delegate (and its spring) while it moves; a Repeater over a fresh JS
    // array would rebuild them all
    ListModel { id: rows }
    // the layer has its size from niri only after its first configure (before that Qt says 500×500): a
    // layout from that would be remembered as where the view is
    readonly property bool sized: !!screen && width === screen.width && height > 0 && height <= screen.height
    function sync() {
        if (!sized) return;
        const fresh = shownWs !== wsId;
        if (fresh) { rows.clear(); shownWs = wsId; }
        const want = layout(), seen = {};
        for (const r of want) seen[r.wid] = r;
        for (let i = rows.count - 1; i >= 0; i--) if (!seen[rows.get(i).wid]) rows.remove(i);
        const have = {};
        for (let i = 0; i < rows.count; i++) have[rows.get(i).wid] = i;
        for (const r of want) {
            if (have[r.wid] === undefined) rows.append(Object.assign({ late: fresh }, r));
            else { const i = have[r.wid]; for (const k in r) if (rows.get(i)[k] !== r[k]) rows.setProperty(i, k, r[k]); }
        }
    }
    // events come in bursts (a focus change is three or four): one layout per frame
    property bool _queued: false
    function queue() { if (_queued) return; _queued = true; Qt.callLater(() => { _queued = false; sync(); }); }
    Connections {
        target: Niri
        function onGeometryChanged() { w.queue(); }
        function onWorkspacesChanged() { w.queue(); }
    }
    Connections {
        target: Prefs.data
        function onGapsChanged() { w.queue(); }
        function onStrutsHChanged() { w.queue(); }
        function onStrutsVChanged() { w.queue(); }
        function onCenterColumnChanged() { w.queue(); }
        function onCenterSingleChanged() { w.queue(); }
    }
    onWidthChanged: queue()
    onHeightChanged: queue()
    Component.onCompleted: queue()

    Item {
        anchors.fill: parent
        // the overview shows every workspace small: no dots there
        opacity: Niri.overview ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Niri.overview ? Theme.mFast : Theme.mBase; easing.type: Easing.OutCubic } }

        Repeater {
            model: rows
            delegate: Item {
                id: d
                required property int wid
                required property real tx
                required property real ty
                required property real tw
                required property real th
                required property bool dim
                required property bool late
                required property real hx
                required property real hy
                required property real hw
                required property real hh

                // ── the spring: x, y, width, height after their targets ──
                property real cx: tx
                property real cy: ty
                property real cw: tw
                property real ch: th
                property var vel: [0, 0, 0, 0]
                property real speed: 0
                property bool moving: false
                // a target moved: follow it (bindings above are only the start; the spring owns them now)
                Component.onCompleted: { cx = tx; cy = ty; cw = tw; ch = th; }
                onTxChanged: kick()
                onTyChanged: kick()
                onTwChanged: kick()
                onThChanged: kick()
                function kick() {
                    if (w.still) { cx = tx; cy = ty; cw = tw; ch = th; return; }
                    moving = true;
                }
                readonly property real omega: Math.sqrt(800)
                FrameAnimation {
                    running: d.moving
                    onTriggered: {
                        const dt = Math.min(frameTime, 0.05) / w.slowdown, o = d.omega, e = Math.exp(-o * dt);
                        const cur = [d.cx, d.cy, d.cw, d.ch], to = [d.tx, d.ty, d.tw, d.th], v = d.vel;
                        let done = true, sp = 0;
                        for (let i = 0; i < 4; i++) {
                            const A = cur[i] - to[i], B = v[i] + o * A;
                            cur[i] = to[i] + (A + B * dt) * e;
                            v[i] = (B - o * (A + B * dt)) * e;
                            if (Math.abs(cur[i] - to[i]) > 0.25 || Math.abs(v[i]) > 4) done = false;
                            sp = Math.max(sp, Math.abs(v[i]));
                        }
                        if (done) { d.cx = d.tx; d.cy = d.ty; d.cw = d.tw; d.ch = d.th; d.vel = [0, 0, 0, 0]; d.speed = 0; d.moving = false; return; }
                        d.cx = cur[0]; d.cy = cur[1]; d.cw = cur[2]; d.ch = cur[3]; d.vel = v; d.speed = sp;
                    }
                }

                // on whole physical pixels, so the dots stay square
                x: Math.round(cx * w.dpr) / w.dpr
                y: Math.round(cy * w.dpr) / w.dpr
                width: Math.round(cw * w.dpr) / w.dpr
                height: Math.round(ch * w.dpr) / w.dpr

                // ── the dissolve ──
                property bool arrived: !late
                Timer { running: d.late; interval: Math.round(200 * w.slowdown); onTriggered: d.arrived = true }   // after a workspace slides in
                property real prog: dim && arrived ? 1 : 0
                Behavior on prog { NumberAnimation { duration: d.dim ? Theme.mBase : Theme.mFast; easing.type: Easing.OutCubic } }

                visible: prog > 0.001 && width > 0 && height > 0
                ShaderEffect {
                    anchors.fill: parent
                    // what lags behind niri while it moves fast is faded out
                    opacity: 1 / (1 + Math.pow(d.speed / 600, 2))
                    readonly property size size: Qt.size(width, height)
                    readonly property real dotSize: w.dot
                    readonly property real gapSize: w.gap
                    readonly property real density: w.coverage
                    readonly property real even: w.even ? 1 : 0
                    readonly property real progress: d.prog
                    readonly property real radius: Prefs.data.corners
                    readonly property color dotColor: w.dotColor
                    readonly property color gapColor: w.gapColor
                    readonly property rect hole: Qt.rect(d.hx, d.hy, d.hw, d.hh)
                    fragmentShader: Qt.resolvedUrl("../shaders/windowdots.frag.qsb")
                }
            }
        }
    }
}
