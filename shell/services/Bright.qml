pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The screens' own brightness, for the control centre, Settings → Displays and the brightness keys: the backlight
// (brightnessctl) of a built-in panel, DDC/CI (ddcutil) of a monitor that speaks it.
//
// On NVIDIA every DDC/CI exchange can hold the compositor for 65–165 ms (see NiriConf.dials), so DDC is asked only
// for screens not seen before and when a level changes: the dials and the last DDC levels stay in the state dir
// (NiriConf). A slider moves its dial at once; the screen is told when the hand rests, one exchange at a time.
Singleton {
    id: root
    readonly property var dials: NiriConf.dials                  // {output: {kind: "backlight" | "ddc", dev}}
    property var level: Object.assign({}, NiriConf.levels)      // {output: 0..100}, what the sliders show
    // the screens with a dial, in niri's order, as they are plugged in now
    readonly property var screens: NiriConf.outputsNow.filter(o => !!dials[o.name]).map(o => ({ name: o.name, model: (o.make + " " + o.model).trim() }))
    function levelOf(name) { return level[name] !== undefined ? level[name] : 100; }
    signal stepped(int percent)                                  // a key moved one: the OSD shows where it is

    // the screens as they are plugged in: connector and model (another monitor on the same port is new)
    readonly property string plugged: NiriConf.outputsNow.map(o => o.name + "=" + (o.make + " " + o.model).trim()).join(";")
    property bool _wanted: false
    onPluggedChanged: if (_wanted) _check()
    // something shows the dials: read the outputs, find the dials of screens not seen before, read the levels
    // The test stand draws into a pretend screen and shares this computer's monitors and state dir: there nothing
    // is looked for (no DDC, no backlight), and YOHAKU_FAKE_HW=laptop gives its screen a pretend backlight.
    readonly property bool _stand: Ui.dev && !NiriConf.fromHost
    function find() {
        if (_stand) { _fake(); return; }
        _wanted = true;
        if (!NiriConf.outputsNow.length) NiriConf.readOutputs(); else _check();
    }
    property string _detecting: ""
    function _check() {
        if (!plugged) return;
        if (NiriConf.dialsFor !== plugged) { if (_detecting !== plugged) _detect(); }
        else _readLevels();
    }
    function _detect() {
        const want = plugged, live = NiriConf.outputsNow;
        _detecting = want;
        // "bl DEV" for a backlight, "ddc BUS CONNECTOR" for each monitor DDC finds
        _run(["sh", "-c", "command -v brightnessctl >/dev/null && for d in $(ls /sys/class/backlight 2>/dev/null | head -1); do echo bl $d; done; "
                         + "command -v ddcutil >/dev/null && ddcutil detect --brief 2>/dev/null | awk '/I2C bus:/ {bus=$3} /DRM connector:/ {print \"ddc\", bus, $3}'; exit 0"], out => {
            const found = {};
            for (const l of out.split("\n")) {
                const p = l.split(" ");
                // a backlight belongs to the built-in panel: eDP / LVDS / DSI; it wins over DDC there
                if (p[0] === "bl") { const panel = live.find(o => /^(eDP|LVDS|DSI)/.test(o.name)); if (panel) found[panel.name] = { kind: "backlight", dev: p[1] }; }
                else if (p[0] === "ddc" && p[2]) {
                    const name = p[2].replace(/^card\d+-/, "");
                    if (!found[name]) found[name] = { kind: "ddc", dev: p[1].replace("/dev/i2c-", "") };
                }
            }
            if (JSON.stringify(found) !== JSON.stringify(NiriConf.dials)) NiriConf.dials = found;
            NiriConf.dialsFor = want;
            NiriConf.levels = {};                       // new screens: their levels are read once below
            NiriConf.keepDials();
            root.level = {};
            root._detecting = "";
            if (root.plugged === want) root._readLevels();
        });
    }
    function _safe(n) { return /^[\w.-]+$/.test(n) && /^[\w.-]+$/.test(String((dials[n] || {}).dev)); }
    // a backlight is read each time (sysfs, free); a DDC monitor only while its level is not known yet
    function _readLevels() {
        const ns = Object.keys(dials).filter(n => _safe(n) && (dials[n].kind === "backlight" || NiriConf.levels[n] === undefined));
        if (!ns.length) { _known(); return; }
        _run(["sh", "-c", ns.map(n => dials[n].kind === "backlight"
                ? "echo " + n + " $(brightnessctl -d " + dials[n].dev + " -m g) $(brightnessctl -d " + dials[n].dev + " -m m)"
                : "echo " + n + " $(ddcutil --bus " + dials[n].dev + " getvcp 10 --brief 2>/dev/null | awk '{print $4, $5}')").join("; ")], out => {
            const lv = Object.assign({}, root.level), kept = Object.assign({}, NiriConf.levels);
            for (const l of out.split("\n")) {
                const [n, cur, max] = l.split(" ");
                if (!n || !(+max > 0)) continue;
                lv[n] = Math.round(100 * (+cur) / +max);
                if (root.dials[n] && root.dials[n].kind === "ddc") kept[n] = lv[n];
            }
            root.level = lv;
            if (JSON.stringify(kept) !== JSON.stringify(NiriConf.levels)) { NiriConf.levels = kept; NiriConf.keepDials(); }
            root._known();
        });
    }
    // the levels are known: a key pressed before that takes its step now
    function _known() { if (_afterFind) { const d = _afterFind; _afterFind = ""; _looking.stop(); step(d, true); } }

    // ── changes ─────────────────────────────────────────────────────────
    property var _pending: ({})
    function set(name, v) {
        if (!dials[name]) return;
        v = Math.max(1, Math.min(100, Math.round(v)));
        const lv = Object.assign({}, level); lv[name] = v; level = lv;
        const p = Object.assign({}, _pending); p[name] = v; _pending = p;
        _rest.restart();
    }
    Timer { id: _rest; interval: 250; onTriggered: root._tell() }
    function _tell() {
        if (_setter.running) return;                 // when it is done, the rest goes
        const p = _pending, cmds = [], kept = Object.assign({}, NiriConf.levels);
        _pending = {};
        let ddc = false;
        for (const n in p) {
            if (!_safe(n)) continue;
            const d = dials[n];
            if (d.kind === "backlight") cmds.push("brightnessctl -q -d " + d.dev + " set " + p[n] + "%");
            else { cmds.push("ddcutil --bus " + d.dev + " --noverify setvcp 10 " + p[n]); kept[n] = p[n]; ddc = true; }
        }
        if (ddc && !_stand) { NiriConf.levels = kept; NiriConf.keepDials(); }
        if (!cmds.length) return;
        if (!Ui.live) { console.log("dev, not done: " + cmds.join("; ")); return; }
        _setter.command = ["sh", "-c", cmds.join("; ")];
        _setter.running = true;
    }
    Process { id: _setter; onExited: if (Object.keys(root._pending).length) _rest.restart() }

    // a brightness key: the focused screen's dial (else the first), 5 % a press, never quite black
    property string _afterFind: ""
    Timer { id: _looking; interval: 4000; onTriggered: root._afterFind = "" }     // niri or DDC never answered
    function step(dir, looked) {
        if (_afterFind) return;                      // still looking: this press goes
        const names = Object.keys(dials);
        const name = dials[Niri.focusedOutput] ? Niri.focusedOutput : names[0];
        // not looked for yet, or a backlight not read yet (it may have moved on its own): look first
        if (!looked && (_stand ? !names.length : NiriConf.dialsFor !== plugged || !plugged || (name && level[name] === undefined))) { _afterFind = dir; _looking.restart(); find(); return; }
        if (!name) return;
        const to = Math.max(2, Math.min(100, levelOf(name) + (dir === "down" ? -5 : 5)));
        set(name, to);
        stepped(to);
    }

    function _fake() {
        const o = NiriConf.outputsNow[0];
        if (!o) { NiriConf.readOutputs(); _fakeLater.restart(); return; }
        if (Quickshell.env("YOHAKU_FAKE_HW") !== "laptop" || NiriConf.dials[o.name]) { _known(); return; }
        const d = {}; d[o.name] = { kind: "backlight", dev: "stand" };
        NiriConf.dials = d;                          // in memory only: keepDials() is never called for it
        if (level[o.name] === undefined) { const lv = Object.assign({}, level); lv[o.name] = 60; level = lv; }
        _known();
    }
    Timer { id: _fakeLater; interval: 500; onTriggered: root._fake() }

    // short readers: the output in one piece to a callback
    function _run(argv, done) { _reader.createObject(root, { command: argv, done: done }); }
    Component {
        id: _reader
        Process {
            id: p
            property var done: null
            running: true
            stdout: StdioCollector { onStreamFinished: { if (p.done) p.done(this.text); p.destroy(); } }
        }
    }
}
