pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

// Displays: the screens as niri reports them (`niri msg -j outputs`), with what Settings asked for on top
// (Prefs.outputs, written into niri.kdl by NiriConf). On top, the arrangement: drag a screen to where it
// stands on the desk, it snaps to the others' edges. Then one group per screen: mode, scale, rotation,
// mirroring, variable refresh, main screen, brightness.
//
// A change of mode, scale, rotation or turning one off asks to be kept: without an answer it goes back
// after 15 seconds, in case the screen went dark. Brightness is the screen's own: the backlight
// (brightnessctl) on a laptop, DDC/CI (ddcutil) on a monitor that speaks it.
Column {
    id: root
    width: parent ? parent.width : 0
    spacing: 0

    readonly property var live: NiriConf.outputsNow
    Component.onCompleted: { NiriConf.readOutputs(); Probe.need("has"); findDials(); }
    // niri applies the file a moment after it is written; then read what it really did
    Connections { target: Prefs; function onOutputsChanged() { reread.restart(); } }
    Timer { id: reread; interval: 1200; onTriggered: NiriConf.readOutputs() }

    // what an output is set to: Settings' choice over the live state
    function want(name) {
        const o = live.find(x => x.name === name) || {}, p = (Prefs.outputs || {})[name] || {};
        const vrr = p.vrr === undefined ? (o.vrr ? "on" : "off") : p.vrr === true ? "on" : p.vrr === false ? "off" : p.vrr;
        return { mode: p.mode || o.current || "", scale: p.scale || o.scale || 1, transform: p.transform || o.transform || "normal",
                 vrr: vrr, off: !!p.off, primary: !!p.primary,
                 x: p.x !== undefined ? p.x : o.x || 0, y: p.y !== undefined ? p.y : o.y || 0 };
    }
    // its size on the desk (logical pixels): the mode over the scale, turned with the rotation
    function deskSize(name) {
        const o = live.find(x => x.name === name), w = want(name);
        const m = (w.mode || "").match(/^(\d+)x(\d+)/);
        let pw = m ? +m[1] : o ? o.lw * (o.scale || 1) : 1920, ph = m ? +m[2] : o ? o.lh * (o.scale || 1) : 1080;
        if (/90|270/.test(w.transform)) { const t = pw; pw = ph; ph = t; }
        return { w: pw / w.scale, h: ph / w.scale };
    }
    property var before: null              // the outputs before a change that must be confirmed
    property int secondsLeft: 0
    function setOut(name, patch, risky) {
        const all = JSON.parse(JSON.stringify(Prefs.outputs || {}));
        if (risky && before === null) before = JSON.parse(JSON.stringify(Prefs.outputs || {}));
        all[name] = Object.assign(all[name] || {}, patch);
        if (!all[name].off) delete all[name].off;
        if (!all[name].primary) delete all[name].primary;
        Edits.set("outputs", all, "Display");
        if (risky) { secondsLeft = 15; countdown.restart(); }
    }
    function setMany(patches) {            // {name: patch}, one step
        const all = JSON.parse(JSON.stringify(Prefs.outputs || {}));
        for (const n in patches) all[n] = Object.assign(all[n] || {}, patches[n]);
        Edits.set("outputs", all, "Arrangement");
    }
    function makeMain(name) {
        const p = {};
        for (const o of live) p[o.name] = { primary: o.name === name };
        const all = JSON.parse(JSON.stringify(Prefs.outputs || {}));
        for (const n in p) { all[n] = Object.assign(all[n] || {}, p[n]); if (!all[n].primary) delete all[n].primary; }
        Edits.set("outputs", all, "Main screen");
    }
    function keep() { before = null; countdown.stop(); }
    function revert() { if (before !== null) Edits.set("outputs", before, "Display"); keep(); }
    Timer { id: countdown; interval: 1000; repeat: true; onTriggered: { if (--root.secondsLeft <= 0) root.revert(); } }

    // ── brightness: which screens have a dial, and where each stands ────
    // The rows depend on the dials only; the levels are values the rows read, so a level that arrives (or a
    // slider that moves) never builds the rows anew. DDC is never asked just because the page opened: on
    // NVIDIA each exchange can freeze the whole desktop for a few frames (see NiriConf.dials), so a monitor's
    // bus and level come from the state dir, and DDC is asked only for screens not seen before.
    readonly property var dials: NiriConf.dials
    property var level: Object.assign({}, NiriConf.levels)     // {output: 0..100}
    // the screens as they are plugged in: connector and model (another monitor on the same port is new)
    readonly property string screens: live.map(o => o.name + "=" + (o.make + " " + o.model).trim()).join(";")
    readonly property bool ready: screens !== "" && Object.keys(Probe.has).length > 0
    property string levelsFor: ""
    onReadyChanged: findDials()
    onScreensChanged: findDials()
    function findDials() {
        if (!ready) return;
        if (NiriConf.dialsFor !== screens) { if (detecting !== screens) detectDials(); }
        else if (levelsFor !== screens) readLevels();
    }
    property string detecting: ""
    function detectDials() {
        const want = screens, found = {};
        detecting = want;
        let left = (Probe.has.brightnessctl ? 1 : 0) + (Probe.has.ddcutil ? 1 : 0);
        const done = () => {
            if (--left > 0) return;
            if (JSON.stringify(found) !== JSON.stringify(NiriConf.dials)) NiriConf.dials = found;
            NiriConf.dialsFor = want;
            NiriConf.levels = {};                       // new screens: their levels are read once below
            NiriConf.keepDials();
            root.detecting = "";
            if (root.screens === want) root.readLevels();
        };
        if (!left) { left = 1; done(); return; }
        if (Probe.has.brightnessctl)
            Run.read(["sh", "-c", "ls /sys/class/backlight 2>/dev/null"], (code, out) => {
                // a backlight belongs to the built-in panel: eDP / LVDS / DSI; it wins over DDC there
                const panel = root.live.find(o => /^(eDP|LVDS|DSI)/.test(o.name)), dev = out.split("\n").filter(x => x)[0];
                if (panel && dev) found[panel.name] = { kind: "backlight", dev: dev };
                done();
            });
        if (Probe.has.ddcutil)
            Run.read(["sh", "-c", "ddcutil detect --brief 2>/dev/null | awk '/I2C bus:/ {bus=$3} /DRM connector:/ {print bus, $3}'"], (code, out) => {
                for (const l of out.split("\n").filter(x => x)) {
                    const [bus, conn] = l.split(" "), name = String(conn).replace(/^card\d+-/, "");
                    if (!found[name]) found[name] = { kind: "ddc", dev: bus.replace("/dev/i2c-", "") };
                }
                done();
            });
    }
    // a backlight is read each time (sysfs, free); a DDC monitor only while its level is not known yet
    function readLevels() {
        levelsFor = screens;
        const ds = NiriConf.dials, ns = Object.keys(ds).filter(n => /^[\w.-]+$/.test(n) && /^[\w.-]+$/.test(ds[n].dev)
                                                                && (ds[n].kind === "backlight" || NiriConf.levels[n] === undefined));
        if (!ns.length) return;
        Run.read(["sh", "-c", ns.map(n => ds[n].kind === "backlight"
                    ? "echo " + n + " $(brightnessctl -d " + ds[n].dev + " -m g) $(brightnessctl -d " + ds[n].dev + " -m m)"
                    : "echo " + n + " $(ddcutil --bus " + ds[n].dev + " getvcp 10 --brief 2>/dev/null | awk '{print $4, $5}')").join("; ")], (code, out) => {
            const lv = Object.assign({}, root.level), kept = Object.assign({}, NiriConf.levels);
            for (const l of out.split("\n")) {
                const [n, cur, max] = l.split(" ");
                if (!n || !(+max > 0)) continue;
                lv[n] = Math.round(100 * (+cur) / +max);
                if (ds[n] && ds[n].kind === "ddc") kept[n] = lv[n];
            }
            root.level = lv;
            if (JSON.stringify(kept) !== JSON.stringify(NiriConf.levels)) { NiriConf.levels = kept; NiriConf.keepDials(); }
        });
    }
    // the dial follows the slider at once; the screen is told after the hand rests (DDC is slow)
    property var pending: ({})
    function setBright(name, v) {
        const lv = Object.assign({}, level); lv[name] = v; level = lv;
        const p = Object.assign({}, pending); p[name] = v; pending = p;
        brightTimer.restart();
    }
    Timer {
        id: brightTimer; interval: 250
        onTriggered: {
            const kept = Object.assign({}, NiriConf.levels);
            let ddc = false;
            for (const n in root.pending) {
                const d = root.dials[n], v = root.pending[n];
                if (!d) continue;
                if (d.kind === "backlight") Run.sys(["brightnessctl", "-q", "-d", d.dev, "set", v + "%"], "Brightness");
                else { Run.sys(["ddcutil", "--bus", d.dev, "--noverify", "setvcp", "10", String(v)], "Brightness"); ddc = true; kept[n] = v; }
            }
            root.pending = {};
            if (ddc) { NiriConf.levels = kept; NiriConf.keepDials(); }
        }
    }

    // scales for a mode: N/120 (all the fractional-scale protocol can carry) that split the mode into whole
    // logical pixels, as GNOME offers them; a scale that leaves a fraction makes niri round the logical size and
    // edges blur. A mode with few such divisors (1366×768) also gets the quarter steps. Each keeps a logical
    // area of at least 800×480, niri's own floor.
    function scalesFor(mode) {
        const m = String(mode).match(/^(\d+)x(\d+)/);
        const pw = m ? +m[1] : 1920, ph = m ? +m[2] : 1080;
        const fits = n => pw * ph * 14400 / (n * n) >= 800 * 480;
        const ns = [];
        for (let n = 120; n <= 360; n++) if ((pw * 120) % n === 0 && (ph * 120) % n === 0 && fits(n)) ns.push(n);
        if (ns.length < 4) for (let n = 150; n <= 360; n += 30) if (fits(n) && ns.indexOf(n) < 0) ns.push(n);
        return ns.sort((a, b) => a - b).map(n => n / 120);
    }
    function nearest(list, v) { return list.reduce((a, b) => Math.abs(b - v) < Math.abs(a - v) ? b : a, list[0]); }
    function hz(v) { return (Math.abs(v - Math.round(v)) < 0.02 ? Math.round(v) : v.toFixed(2)) + " Hz"; }
    function groupFor(o) {
        const name = o.name, w = () => root.want(name);
        // resolutions, largest first; each with its highest refresh rate
        const sizes = [];
        for (const m of o.modes) if (!sizes.find(s => s.w === m.w && s.h === m.h)) sizes.push({ w: m.w, h: m.h, preferred: m.preferred });
        sizes.sort((a, b) => b.w * b.h - a.w * a.h);
        const size = mode => mode.split("@")[0];
        const best = res => o.modes.filter(m => m.w + "x" + m.h === res).sort((a, b) => b.hz - a.hz)[0];
        const turn = t => String(t).replace(/^flipped-?/, "") || "normal";
        const flipped = t => /^flipped/.test(String(t));
        const scales = () => root.scalesFor(w().mode);
        // the scale as one of the list when it is one (niri reports it as N/120, Prefs may hold it rounded)
        const scaleNow = () => { const s = w().scale, n = root.nearest(scales(), s); return Math.abs(n - s) < 0.001 ? n : s; };
        const rows = [
            { t: "choice", title: "Resolution", sub: o.make || o.model ? (o.make + " " + o.model).trim() : "",
              opts: sizes.map(s => [s.w + "x" + s.h, s.w + " × " + s.h + (s.preferred ? "  ·  native" : "")]),
              get: () => size(w().mode),
              set: v => {     // a scale that leaves a fraction on the new size moves to the nearest whole one
                  const m = best(v); if (!m) return;
                  const s = w().scale, n = root.nearest(root.scalesFor(m.mode), s);
                  root.setOut(name, Math.abs(n - s) < 0.001 ? { mode: m.mode } : { mode: m.mode, scale: n }, true);
              } },
            { t: "choice", title: "Refresh rate",
              // opts as functions: SetRow reads them in its own binding, so a new mode changes this list, not every row
              opts: () => o.modes.filter(m => m.w + "x" + m.h === size(w().mode)).sort((a, b) => b.hz - a.hz).map(m => [m.mode, root.hz(m.hz)]),
              get: () => w().mode, set: v => root.setOut(name, { mode: v }, true) },
            { t: "choice", title: "Scale", sub: "Larger makes everything bigger and less fits. Only steps that split this resolution into whole pixels",
              opts: () => {
                  const list = scales(), now = scaleNow(), opts = list.map(s => [s, Math.round(s * 100) + "%"]);
                  if (list.indexOf(now) < 0) opts.push([now, Math.round(now * 100) + "%  ·  uneven, edges blur"]);
                  return opts;
              },
              get: scaleNow, set: v => root.setOut(name, { scale: +v }, true) },
            { t: "seg", title: "Rotation",
              opts: [["normal", "None"], ["90", "90°"], ["180", "180°"], ["270", "270°"]],
              get: () => turn(w().transform),
              set: v => root.setOut(name, { transform: flipped(w().transform) ? (v === "normal" ? "flipped" : "flipped-" + v) : v }, true) },
            { t: "switch", title: "Mirrored", sub: "Flipped left to right, for a projector seen from behind or a mirror",
              get: () => flipped(w().transform),
              set: v => { const r = turn(w().transform); root.setOut(name, { transform: v ? (r === "normal" ? "flipped" : "flipped-" + r) : r }, true); } },
        ];
        if (o.vrrOk) rows.push({ t: "seg", title: "Variable refresh rate", sub: "Fewer tears in games. When asked: only while a game or video wants it (some screens flicker with it on all the time)",
                                 opts: [["off", "Off"], ["auto", "When asked"], ["on", "Always"]],
                                 get: () => w().vrr, set: v => root.setOut(name, { vrr: v }, false) });
        if (root.dials[name]) rows.push({ t: "slider", title: "Brightness", min: 1, max: 100, step: 1, fmt: v => Math.round(v) + "%",
                                           sub: root.dials[name].kind === "ddc" ? "The monitor's own, over DDC/CI" : "",
                                           get: () => root.level[name] !== undefined ? root.level[name] : 100, set: v => root.setBright(name, Math.round(v)) });
        if (live.length > 1) {
            rows.push({ t: "switch", title: "Main screen", sub: "Where the session starts, the bar when it is on one screen only, and new windows",
                        get: () => w().primary, set: v => { if (v) root.makeMain(name); else root.setOut(name, { primary: false }, false); } });
            rows.push({ t: "switch", title: "On", get: () => !w().off, set: v => root.setOut(name, { off: !v }, true) });
        }
        return { title: name, rows: rows };
    }

    // ── the window stand: the desktop's screens, read only ───────────────
    Text {
        visible: NiriConf.fromHost
        width: parent.width; wrapMode: Text.WordWrap
        bottomPadding: Theme.px(22)
        text: "In this window Yohaku draws into one pretend screen, so these are your desktop's own screens, read from it. Changes go into Yohaku's niri file only: your desktop keeps its settings."
        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5); lineHeight: 1.15
    }

    // ── the question after a risky change ────────────────────────────────
    Item {
        width: parent.width; height: root.before !== null ? Theme.px(64) : 0
        visible: root.before !== null
        Rectangle {
            width: parent.width; height: Theme.px(48); color: Theme.raised; border.width: 1; border.color: Theme.ink4
            Text {
                x: Theme.px(18); anchors.verticalCenter: parent.verticalCenter
                text: "Keep these display settings? Going back in " + root.secondsLeft + " s."
                color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.px(14)
            }
            Row {
                anchors { right: parent.right; rightMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
                spacing: Theme.px(10)
                TextButton { text: "Go back"; quiet: true; onClicked: root.revert() }
                TextButton { text: "Keep"; onClicked: root.keep() }
            }
        }
    }
    Text {
        visible: !root.live.length
        text: "Asking niri for the displays…"
        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(13)
        bottomPadding: Theme.px(24)
    }

    // ── the arrangement ──────────────────────────────────────────────────
    Item {
        id: desk
        visible: root.live.length > 0
        width: parent.width; height: visible ? Theme.px(240) : 0
        readonly property var ons: root.live.filter(o => !root.want(o.name).off)
        // the desk's bounds in logical pixels, with a margin so a screen can be dragged past the others
        readonly property var box: {
            let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
            for (const o of ons) {
                const w = root.want(o.name), s = root.deskSize(o.name);
                x0 = Math.min(x0, w.x); y0 = Math.min(y0, w.y); x1 = Math.max(x1, w.x + s.w); y1 = Math.max(y1, w.y + s.h);
            }
            if (!isFinite(x0)) return { x: 0, y: 0, w: 1, h: 1 };
            return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 };
        }
        readonly property real k: Math.min((width - Theme.px(40)) / (box.w * 1.6), (height - Theme.px(40)) / (box.h * 1.2))
        readonly property real ox: (width - box.w * k) / 2
        readonly property real oy: (height - box.h * k) / 2
        Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: Theme.ink5 }
        Label { x: Theme.px(14); y: Theme.px(12); text: desk.ons.length > 1 ? "Drag a screen to where it stands" : "Arrangement" }

        // where a dropped screen goes: beside the nearest edge of another, aligned when close
        function place(name, lx, ly) {
            const me = root.deskSize(name);
            let best = null, bestD = Infinity;
            for (const o of ons) {
                if (o.name === name) continue;
                const w = root.want(o.name), s = root.deskSize(o.name);
                const cands = [
                    { x: w.x + s.w, y: ly }, { x: w.x - me.w, y: ly },
                    { x: lx, y: w.y + s.h }, { x: lx, y: w.y - me.h },
                ];
                for (const c of cands) {
                    // keep it touching along the other axis, and align edges within a little
                    if (c.x === w.x + s.w || c.x === w.x - me.w) {
                        c.y = Math.max(w.y - me.h + 1, Math.min(w.y + s.h - 1, c.y));
                        for (const a of [w.y, w.y + s.h - me.h, w.y + (s.h - me.h) / 2]) if (Math.abs(c.y - a) < 80) c.y = a;
                    } else {
                        c.x = Math.max(w.x - me.w + 1, Math.min(w.x + s.w - 1, c.x));
                        for (const a of [w.x, w.x + s.w - me.w, w.x + (s.w - me.w) / 2]) if (Math.abs(c.x - a) < 80) c.x = a;
                    }
                    const d = Math.hypot(c.x - lx, c.y - ly);
                    if (d < bestD && !overlaps(name, c.x, c.y, me)) { bestD = d; best = c; }
                }
            }
            if (!best) return;
            // the arrangement starts at 0,0
            const pos = {};
            for (const o of ons) { const w = root.want(o.name); pos[o.name] = o.name === name ? { x: best.x, y: best.y } : { x: w.x, y: w.y }; }
            const mx = Math.min(...Object.values(pos).map(p => p.x)), my = Math.min(...Object.values(pos).map(p => p.y));
            const patch = {};
            for (const n in pos) patch[n] = { x: Math.round(pos[n].x - mx), y: Math.round(pos[n].y - my) };
            root.setMany(patch);
        }
        function overlaps(name, x, y, me) {
            for (const o of ons) {
                if (o.name === name) continue;
                const w = root.want(o.name), s = root.deskSize(o.name);
                if (x < w.x + s.w - 0.5 && x + me.w > w.x + 0.5 && y < w.y + s.h - 0.5 && y + me.h > w.y + 0.5) return true;
            }
            return false;
        }

        Repeater {
            model: desk.ons
            Rectangle {
                id: scr
                required property var modelData
                readonly property var w: root.want(modelData.name)
                readonly property var sz: root.deskSize(modelData.name)
                readonly property real homeX: desk.ox + (w.x - desk.box.x) * desk.k
                readonly property real homeY: desk.oy + (w.y - desk.box.y) * desk.k
                x: homeX; y: homeY
                width: sz.w * desk.k; height: sz.h * desk.k
                color: drag.active ? Theme.press : hov.hovered ? Theme.hover : Theme.ink5
                border.width: 1; border.color: drag.active || hov.hovered ? Theme.ink : w.primary ? Theme.ink2 : Theme.ink3
                Behavior on x { enabled: !drag.active; NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
                Behavior on y { enabled: !drag.active; NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
                HoverHandler { id: hov }
                Column {
                    anchors.centerIn: parent
                    spacing: Theme.px(4)
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: scr.modelData.name; color: Theme.ink; font.family: Theme.fMono; font.pixelSize: Theme.px(12) }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: Math.round(scr.sz.w) + " × " + Math.round(scr.sz.h) + (scr.w.primary ? "  · main" : "")
                           color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(10.5) }
                }
                DragHandler {
                    id: drag
                    enabled: desk.ons.length > 1
                    target: scr
                    cursorShape: Qt.ClosedHandCursor
                    onActiveChanged: {
                        if (active) return;
                        desk.place(scr.modelData.name, (scr.x - desk.ox) / desk.k + desk.box.x, (scr.y - desk.oy) / desk.k + desk.box.y);
                        // back under the arrangement's rule (the drag broke it); the place it settled in, or where it was
                        scr.x = Qt.binding(() => scr.homeX); scr.y = Qt.binding(() => scr.homeY);
                    }
                }
            }
        }
    }
    Item { width: 1; height: Theme.px(30) }

    Repeater {
        model: root.live
        SetGroup {
            required property var modelData
            required property int index
            width: root.width
            number: index + 1
            group: root.groupFor(modelData)
        }
    }
    Text {
        visible: !!NiriConf.error
        width: parent.width; wrapMode: Text.WordWrap
        text: "niri did not take the last change: " + NiriConf.error
        color: Theme.signal; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
        bottomPadding: Theme.px(20)
    }
    Text {
        visible: root.live.length > 0
        width: parent.width; wrapMode: Text.WordWrap
        bottomPadding: Theme.px(20)
        text: "Showing the same picture on two screens (mirroring) is not something niri does by itself" + (Probe.has["wl-mirror"] ? "; wl-mirror can, from a terminal." : ".")
        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
    }
}
