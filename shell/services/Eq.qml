pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Easy Effects output presets, read and edited from the shell. Edits never touch a preset you made:
// they go to "<preset> · edited" (a working copy Easy Effects loads, so you hear each change on release)
// until SAVE copies it over the original. The original is backed up to the shell's cache first.
//
// Dev stand: YOHAKU_EE_DIR points at a scratch preset folder, and nothing is sent to the running Easy
// Effects unless YOHAKU_LIVE=1 (see Ui.live). Commands go to the log instead.
Singleton {
    id: root
    readonly property string dir: Quickshell.env("YOHAKU_EE_DIR") || (Quickshell.env("HOME") + "/.local/share/easyeffects/output")
    readonly property string suffix: " · edited"

    property bool running: false
    property bool bypassed: false
    property var presets: []            // names, working copies left out
    property string loaded: ""          // what Easy Effects has loaded (may be a working copy)
    readonly property bool edited: loaded.endsWith(suffix)
    readonly property string base: edited ? loaded.slice(0, -suffix.length) : loaded

    property var doc: null              // the loaded preset, parsed
    property var bands: []              // active bands of equalizer#0: [{i, f, g, q, type}]
    property real preamp: 0
    property var chain: []              // [{key, name, on, sub}]
    property var curve: []              // dB at `points` log-spaced frequencies, 20 Hz–20 kHz
    readonly property int points: 160

    property int watchers: 0
    function watch() { watchers++; refresh(); }
    function unwatch() { watchers = Math.max(0, watchers - 1); }

    function refresh() {
        // demo stand: the presets in dev/demo/easyeffects, "Warm" loaded, no Easy Effects asked
        if (Ui.demo) { running = true; presets = ["Flat", "Voice", "Warm"]; if (!loaded) loaded = "Warm"; else _read(); return; }
        _run(["sh", "-c", 'pgrep -x easyeffects >/dev/null && echo run; cd "$1" 2>/dev/null && for f in *.json; do [ -e "$f" ] && echo "p:${f%.json}"; done', "sh", dir], out => {
            const lines = out.split("\n");
            running = lines.indexOf("run") >= 0;
            presets = lines.filter(l => l.startsWith("p:")).map(l => l.slice(2)).filter(n => !n.endsWith(suffix));
            if (running) _run(["sh", "-c", "easyeffects -a output; easyeffects -b 3"], o => {
                const r = o.trim().split("\n");
                bypassed = r[1] === "1";
                if (r[0] && r[0] !== loaded) loaded = r[0];
                else _read();
            });
            else _read();
        });
    }
    onLoadedChanged: _read()
    function _read() { file.path = loaded ? dir + "/" + loaded + ".json" : ""; if (loaded) file.reload(); else _parse(null); }

    FileView {
        id: file
        blockLoading: false
        printErrors: false
        onLoaded: { try { root._parse(JSON.parse(text())); } catch (e) { root._parse(null); } }
        onLoadFailed: root._parse(null)
    }

    readonly property var _names: ({ "equalizer": "Equalizer", "limiter": "Limiter", "bass_enhancer": "Bass enhancer", "compressor": "Compressor",
        "autogain": "Autogain", "crystalizer": "Crystalizer", "exciter": "Exciter", "loudness": "Loudness", "stereo_tools": "Stereo tools",
        "convolver": "Convolver", "crossfeed": "Crossfeed", "reverb": "Reverb", "filter": "Filter", "gate": "Gate", "maximizer": "Maximizer",
        "multiband_compressor": "Multiband compressor", "deesser": "De-esser", "bass_loudness": "Bass loudness", "delay": "Delay" })

    function _parse(d) {
        doc = d;
        const o = d && d.output ? d.output : null;
        const eq = o ? o["equalizer#0"] : null;
        const b = [];
        if (eq && eq.left) for (let i = 0; i < (eq["num-bands"] || 0); i++) {
            const x = eq.left["band" + i];
            if (x && x.type !== "Off" && !x.mute) b.push({ i: i, f: x.frequency, g: x.gain, q: x.q, type: x.type });
        }
        bands = b;
        preamp = eq ? (eq["input-gain"] || 0) : 0;
        chain = o ? (o.plugins_order || []).map(k => {
            const p = o[k] || {}, kind = k.split("#")[0];
            let sub = p.bypass ? "Off" : "On";
            if (!p.bypass && kind === "equalizer") sub = (p["num-bands"] || 0) + " bands · " + (p.mode || "IIR");
            if (!p.bypass && kind === "limiter" && p.threshold !== undefined) sub = _db(p.threshold) + " ceiling";
            return { key: k, name: _names[kind] || kind, on: !p.bypass, sub: sub };
        }) : [];
        _curve();
    }
    function _db(v) { return (v > 0 ? "+" : v < 0 ? "−" : "") + Math.abs(v).toFixed(1) + " dB"; }

    // ---- response: RBJ cookbook biquads at 48 kHz, summed in dB
    function freqAt(k) { return 20 * Math.pow(1000, k); }          // k ∈ [0, 1] → 20 Hz … 20 kHz
    function posOf(f) { return Math.log(f / 20) / Math.log(1000); }
    function _curve() {
        const out = new Array(points);
        for (let n = 0; n < points; n++) {
            const f = freqAt(n / (points - 1));
            let db = 0;
            for (const b of bands) db += _mag(b, f);
            out[n] = db;
        }
        curve = out;
    }
    function at(f) { let db = 0; for (const b of bands) db += _mag(b, f); return db; }   // the curve at f
    function _mag(b, f) {
        const fs = 48000, w0 = 2 * Math.PI * Math.min(b.f, fs / 2.1) / fs, w = 2 * Math.PI * f / fs;
        const A = Math.pow(10, b.g / 40), cs = Math.cos(w0), al = Math.sin(w0) / (2 * Math.max(0.05, b.q));
        let b0, b1, b2, a0, a1, a2;
        switch (b.type) {
        case "Bell": b0 = 1 + al * A; b1 = -2 * cs; b2 = 1 - al * A; a0 = 1 + al / A; a1 = -2 * cs; a2 = 1 - al / A; break;
        case "Lo-shelf": case "Hi-shelf": {
            const s = b.type === "Lo-shelf" ? 1 : -1, sq = 2 * Math.sqrt(A) * al;
            b0 = A * ((A + 1) - s * (A - 1) * cs + sq); b1 = s * 2 * A * ((A - 1) - s * (A + 1) * cs); b2 = A * ((A + 1) - s * (A - 1) * cs - sq);
            a0 = (A + 1) + s * (A - 1) * cs + sq; a1 = -s * 2 * ((A - 1) + s * (A + 1) * cs); a2 = (A + 1) + s * (A - 1) * cs - sq; break; }
        case "Lo-pass": b0 = (1 - cs) / 2; b1 = 1 - cs; b2 = b0; a0 = 1 + al; a1 = -2 * cs; a2 = 1 - al; break;
        case "Hi-pass": b0 = (1 + cs) / 2; b1 = -(1 + cs); b2 = b0; a0 = 1 + al; a1 = -2 * cs; a2 = 1 - al; break;
        case "Notch": b0 = 1; b1 = -2 * cs; b2 = 1; a0 = 1 + al; a1 = -2 * cs; a2 = 1 - al; break;
        default: return 0;
        }
        const c1 = Math.cos(w), s1 = Math.sin(w), c2 = Math.cos(2 * w), s2 = Math.sin(2 * w);
        const nr = b0 + b1 * c1 + b2 * c2, ni = -(b1 * s1 + b2 * s2);
        const dr = a0 + a1 * c1 + a2 * c2, di = -(a1 * s1 + a2 * s2);
        return 10 * Math.log10(Math.max(1e-12, (nr * nr + ni * ni) / (dr * dr + di * di)));
    }

    // ---- edits: change the parsed preset in place (both channels), redraw at once, write on commit()
    function setBand(i, f, g) {
        const eq = doc && doc.output && doc.output["equalizer#0"];
        if (!eq) return;
        for (const side of ["left", "right"]) {
            const x = eq[side] && eq[side]["band" + i];
            if (x) { x.frequency = Math.round(Math.max(20, Math.min(20000, f))); x.gain = Math.round(Math.max(-24, Math.min(24, g)) * 10) / 10; }
        }
        _parse(doc);
    }
    function setPreamp(g) {
        const eq = doc && doc.output && doc.output["equalizer#0"];
        if (eq) { eq["input-gain"] = Math.round(Math.max(-24, Math.min(24, g)) * 10) / 10; _parse(doc); }
    }
    function setPlugin(key, on) {
        const p = doc && doc.output && doc.output[key];
        if (p) { p.bypass = !on; _parse(doc); commit(); }
    }
    // a Bell in the first free slot, where the pointer double-clicked
    function addBand(f, g) {
        const eq = doc && doc.output && doc.output["equalizer#0"];
        if (!eq) return -1;
        for (let i = 0; i < (eq["num-bands"] || 0); i++) {
            const x = eq.left["band" + i];
            if (x && x.type === "Off") {
                for (const side of ["left", "right"]) Object.assign(eq[side]["band" + i], { type: "Bell", q: 1.0, mute: false });
                setBand(i, f, g);
                commit();
                return i;
            }
        }
        return -1;
    }
    function removeBand(i) {
        const eq = doc && doc.output && doc.output["equalizer#0"];
        if (!eq) return;
        for (const side of ["left", "right"]) if (eq[side]["band" + i]) eq[side]["band" + i].type = "Off";
        _parse(doc); commit();
    }

    // write the working copy and have Easy Effects load it
    function commit() {
        if (!doc || !base) return;
        const name = base + suffix;
        _run(["sh", "-c", 'printf "%s" "$1" > "$2/$3.json"', "sh", JSON.stringify(doc, null, 4), dir, name], () => {
            _load(name, false);
        });
    }
    // SAVE: back up the original, put the working copy in its place, drop the copy
    function save() {
        if (!edited) return;
        const b = base;
        _run(["sh", "-c", 'mkdir -p "$3" && cp -- "$1/$2.json" "$3/$2-$(date +%Y%m%d-%H%M%S).json" && mv -- "$1/$2$4.json" "$1/$2.json"',
              "sh", dir, b, Quickshell.cachePath("eq-backup"), suffix], () => _load(b, true));
    }
    // pick a preset; an unsaved working copy is dropped
    function select(name) {
        const drop = edited ? base + suffix : "";
        if (drop) _run(["rm", "-f", "--", dir + "/" + drop + ".json"], () => {});
        _load(name, true);
    }
    function setBypass(on) {
        bypassed = on;
        _ee(["-b", on ? "1" : "2"]);
    }

    function _load(name, reread) {
        _ee(["-l", name]);
        if (loaded === name) { if (reread) _read(); } else loaded = name;
    }
    function _ee(args) {
        if (!running) return;
        Ui.act("easyeffects " + args.join(" "), () => _run(["easyeffects"].concat(args), () => {}));
    }

    // one command at a time, in order
    property var _queue: []
    property bool _busy: false
    function _run(cmd, done) { _queue.push({ cmd: cmd, done: done }); _next(); }
    function _next() {
        if (_busy || !_queue.length) return;
        _busy = true;
        const j = _queue[0];
        proc.command = j.cmd;
        proc.running = true;
    }
    // a job is done when the process exited and its stdout reached EOF (in either order)
    property bool _exited: false
    property bool _drained: false
    function _settle() {
        if (!_exited || !_drained) return;
        _exited = _drained = false;
        _busy = false;
        const j = _queue.shift();
        if (j) j.done(out.text);
        _next();
    }
    Process {
        id: proc
        onStarted: { root._exited = false; root._drained = false; }
        stdout: StdioCollector { id: out; onStreamFinished: { root._drained = true; root._settle(); } }
        onExited: { root._exited = true; root._settle(); }
    }
}
