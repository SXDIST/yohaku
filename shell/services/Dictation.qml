pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// Dictation through Voxtype (voxtype.io): what its daemon is doing, the microphone's level while it listens,
// and its settings. Nothing polls: the daemon rewrites small files in its runtime folder
// ($XDG_RUNTIME_DIR/voxtype: state, recording.json, outcome.json), which are watched; the level comes from
// voxtype-audio-bridge (the daemon's audio socket as JSON lines, ~100 a second), run only while it listens and
// something on screen shows the level. Settings → Dictation edits voxtype's own config.toml with
// `voxtype config set` (checked by voxtype, comments kept) and restarts the daemon once the edits settle.
//
// Two things Voxtype does not do are done here while it listens: the words as you speak (a draft, by
// scripts/yohaku-live-text) and music behind a wall (scripts/yohaku-muffle).
//
// A test daemon (dev): YOHAKU_VOXTYPE_RUNTIME is its XDG_RUNTIME_DIR, YOHAKU_VOXTYPE_CONFIG its config,
// YOHAKU_VOXTYPE_DATA its XDG_DATA_HOME (its history). Without them, on the dev stand the real daemon is only
// watched: what would change it is logged.
Singleton {
    id: root

    readonly property string _rtEnv: Quickshell.env("YOHAKU_VOXTYPE_RUNTIME") || ""
    readonly property bool test: _rtEnv !== ""
    readonly property string runtime: (_rtEnv || Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/voxtype"
    // the file the daemon reads: voxtype.service runs outside the Yohaku session's config home, so name it
    readonly property string config: Quickshell.env("YOHAKU_VOXTYPE_CONFIG") || Quickshell.env("HOME") + "/.config/voxtype/config.toml"
    readonly property bool live: test || Ui.live
    readonly property string _dataEnv: Quickshell.env("YOHAKU_VOXTYPE_DATA") || ""
    function argv(args) {
        const a = ["voxtype", "-c", config].concat(args);
        return test ? ["env", "XDG_RUNTIME_DIR=" + _rtEnv].concat(_dataEnv ? ["XDG_DATA_HOME=" + _dataEnv] : []).concat(a) : a;
    }
    readonly property string _scripts: Quickshell.shellDir + "/../scripts/"

    // ── is it there ──────────────────────────────────────────────────────
    property bool has: false                 // voxtype is installed
    property bool checked: false
    function recheck() { which.running = true; }
    Process {
        id: which
        running: true
        command: ["sh", "-c", "command -v voxtype"]
        onExited: code => { root.has = code === 0; root.checked = true; }
    }

    // ── what the daemon does ─────────────────────────────────────────────
    property bool up: false                  // the daemon runs (it removes its state file when it stops)
    property string state: "idle"            // idle · recording · streaming (text typed while you speak) · transcribing
    readonly property bool listening: up && (state === "recording" || state === "streaming")
    readonly property bool busy: up && state === "transcribing"
    readonly property bool active: listening || busy
    property var session: null               // the recording in flight: {started_at_ms, max_duration_secs, engine, model}
    property var outcome: null               // how the last one ended (voxtype's outcome.json)

    function _json(f) { try { const t = f.text().trim(); return t ? JSON.parse(t) : null; } catch (e) { return null; } }
    FileView {
        id: stateFile
        path: root.has ? root.runtime + "/state" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { root.up = true; root.state = text().trim() || "idle"; }
        onLoadFailed: { root.up = false; root.state = "idle"; }
    }
    // a daemon not started yet: its folder is looked at every few seconds until the file is there
    Timer { running: root.has && !root.up; interval: 3000; repeat: true; onTriggered: stateFile.reload() }
    FileView {
        path: root.has ? root.runtime + "/recording.json" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.session = root._json(this)
        onLoadFailed: root.session = null
    }
    FileView {
        path: root.has ? root.runtime + "/outcome.json" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.outcome = root._json(this)
        onLoadFailed: root.outcome = null
    }

    // seconds since it started listening, and the limit (Settings → Dictation → Longest recording)
    property real now: Date.now()
    Timer { running: root.listening; interval: 250; repeat: true; triggeredOnStart: true; onTriggered: root.now = Date.now() }
    readonly property real started: session && session.started_at_ms ? session.started_at_ms : 0
    property int heard: 0                    // how long it listened, kept while it writes
    readonly property int elapsed: listening && started ? Math.max(0, Math.floor((now - started) / 1000)) : heard
    onElapsedChanged: if (listening) heard = elapsed
    onListeningChanged: if (listening) { heard = 0; liveLine = ""; typedText = ""; }
    readonly property int limit: session && session.max_duration_secs > 0 ? session.max_duration_secs : 0
    readonly property int left: limit ? Math.max(0, limit - elapsed) : -1
    function clock(s) { return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0"); }

    // ── how it ended: shown a moment after (the card and the bar) ────────
    // {kind: ok · no_speech · no_input · empty · error · output_failed · off, chars, limit}
    property var result: null
    property real _lastAt: 0
    Timer { id: resultTimer; onTriggered: root.result = null }
    function _flash(r, ms) { result = r; resultTimer.interval = ms; resultTimer.restart(); }
    onOutcomeChanged: _ended()
    onUpChanged: { again("info"); again("svc"); }
    onStateChanged: { if (state === "idle") _ended(); else if (listening) { result = null; resultTimer.stop(); } }
    function _ended() {
        const o = outcome;
        if (!o || !o.at_ms || o.suppressed || o.at_ms === _lastAt || Date.now() - o.at_ms > 4000) return;
        if (listening || (started && o.session_started_at_ms && o.session_started_at_ms < started)) return;
        _lastAt = o.at_ms;
        if (o.outcome === "cancelled") { result = null; return; }      // cancelled on purpose: just go
        const r = { kind: o.outcome, chars: o.chars || 0, limit: !!o.limit_reached };
        if (o.outcome !== "ok" || !liveLang) { _flash(r, o.outcome === "ok" && !o.limit_reached ? 1400 : 3200); return; }
        // with the words shown as you speak, it ends on what was typed: the last dictation in Voxtype's history
        // (the draft gives way to it; with History off, to the count)
        const at = o.session_started_at_ms;
        _read(argv(["history", "list", "--json", "-n", "1"]), out => {
            let e = null;
            try { e = JSON.parse(out).entries[0]; } catch (err) {}
            const mine = e && e.text && Math.abs(Date.parse(e.ts_start) - at) < 2000;
            root.typedText = mine ? String(e.text).trim() : "";
            root._flash(r, root.typedText ? 2600 + Math.min(3000, root.typedText.length * 20) : 1400);
        });
    }
    readonly property string resultText: {
        const r = result;
        if (!r) return "";
        const t = r.kind === "ok" ? (r.chars === 1 ? "1 character" : r.chars + " characters")
            : r.kind === "no_speech" ? "No speech heard"
            : r.kind === "no_input" ? "The microphone is silent"
            : r.kind === "empty" ? "Nothing to type"
            : r.kind === "output_failed" ? "Could not type it: copied instead"
            : r.kind === "off" ? (has ? "Voice typing is off: click to see why" : "Voxtype is not installed: click for how")
            : "Could not transcribe";
        return r.limit ? "Time limit · " + t : t;
    }
    readonly property bool resultBad: !!result && result.kind !== "ok"

    // ── the keys (niri → yohaku dictate → here) ──────────────────────────
    function toggle() { _record("toggle"); }
    function stop() { _record("stop"); }
    function cancel() { _record("cancel"); }
    function _record(what) {
        if (!up) { if (what === "toggle") _flash({ kind: "off" }, 3200); return; }
        if (!live) { console.log("dev, not done: voxtype record " + what); return; }
        Quickshell.execDetached(argv(["record", what]));
    }
    // the last dictation again, into the focused window (needs History on)
    function typeLast() {
        if (!live) { console.log("dev, not done: voxtype paste-last"); return; }
        Quickshell.execDetached(argv(["paste-last"]));
    }

    // ── the microphone's level while it listens ──────────────────────────
    // `wave`: the last 64 levels (0..1), oldest first, one every 40 ms: 2.5 s of voice
    property int levelWatchers: 0
    function watchLevel() { levelWatchers++; }
    function unwatchLevel() { levelWatchers = Math.max(0, levelWatchers - 1); }
    readonly property bool _wantLevel: listening && levelWatchers > 0
    property var wave: _flat()
    property real _rms: 0
    function _flat() { const a = []; for (let i = 0; i < 64; i++) a.push(0); return a; }
    on_WantLevelChanged: if (_wantLevel) wave = _flat()
    Process {
        id: bridge
        running: root._wantLevel
        command: ["setpriv", "--pdeathsig", "TERM", "--"].concat(root.test ? ["env", "XDG_RUNTIME_DIR=" + root._rtEnv] : []).concat(["voxtype-audio-bridge"])
        stdout: SplitParser {
            onRead: line => {
                // {"peak":0.421,"rms":0.180,"vad":1,"ts_ms":…}; {"status":…} lines are left alone
                const i = line.indexOf("\"rms\":");
                if (i < 0) return;
                const r = parseFloat(line.slice(i + 6));
                if (r > root._rms) root._rms = r;
            }
        }
    }
    Timer {
        running: root._wantLevel
        interval: 40
        repeat: true
        onTriggered: {
            // loudness on a dB scale: −52 dBFS (a quiet room) is nothing, −8 (close and loud) is full
            const db = 20 * Math.log10(Math.max(root._rms, 1e-6));
            const v = Math.max(0, Math.min(1, (db + 52) / 44));
            root._rms = 0;
            const w = root.wave.slice(1);
            w.push(v);
            root.wave = w;
        }
    }

    // ── the words as you speak (Settings → Dictation → Words as you speak) ──
    // Voxtype says nothing of the text until it has typed it, so scripts/yohaku-live-text hears the default
    // microphone itself with a small streaming recogniser (sherpa-onnx, on the CPU: ~20 % of one core while
    // it listens) and prints its guess as it changes. A draft only; what is typed stays Voxtype's (`typedText`).
    readonly property string liveLang: Prefs.data.dictLive === "ru" || Prefs.data.dictLive === "en" ? Prefs.data.dictLive : ""
    property string liveLine: ""             // the phrase being said, or the last one (a pause of ~1 s ends one)
    property string typedText: ""            // what was typed, from History, shown a moment after
    property string liveMissing: ""          // what the draft still needs: "" · sherpa-onnx · model · pw-record
    property bool liveChecked: false
    function liveCheck() {
        if (!liveLang) return;
        _read(["python3", "-I", _scripts + "yohaku-live-text", "check", "--lang", liveLang], out => {
            root.liveMissing = out.trim() === "ok" ? "" : (out.trim() || "sherpa-onnx");
            root.liveChecked = true;
        });
    }
    onLiveLangChanged: { liveChecked = false; liveCheck(); }
    // Settings → Install: the venv and the model in a terminal (its progress shows there); looked at again
    // every few seconds for ten minutes, so the row goes once it is done
    function liveSetupArgv() {
        return ["sh", "-c", 'python3 -I "$1" setup --lang "$2"; printf "\\nPress Enter to close. "; read _', "sh", _scripts + "yohaku-live-text", liveLang];
    }
    function liveWatch() { livePoll.left = 150; livePoll.restart(); }
    Timer {
        id: livePoll
        property int left: 0
        interval: 4000; repeat: true
        onTriggered: { if (--left <= 0 || (root.liveChecked && !root.liveMissing)) stop(); else root.liveCheck(); }
    }
    Component.onCompleted: liveCheck()
    readonly property bool _wantLive: listening && liveLang !== "" && liveChecked && liveMissing === "" && Prefs.data.dictCard && !Ui.locked
    Process {
        running: root._wantLive
        command: ["setpriv", "--pdeathsig", "TERM", "--", "python3", "-I", root._scripts + "yohaku-live-text", "run", "--lang", root.liveLang]
        stdout: SplitParser {
            onRead: line => {
                let o = null;
                try { o = JSON.parse(line); } catch (e) { return; }
                if (o.error) root.liveMissing = o.error;
                else root.liveLine = o.line || "";
            }
        }
    }

    // ── music behind a wall while it listens (Settings → Dictation → Music while you speak) ──
    // scripts/yohaku-muffle: each music stream carries a small filter graph of its own, inside its own node (no
    // stream moved, no default changed: EasyEffects and the apps never notice), transparent until it listens;
    // then the stream crossfades into the wall (bass up, the rest cut) and back when it stops, sample-smooth.
    // Putting the graph on a stream that plays clicks once, so a stream gets it as it appears (`prep`, its
    // node id from the shell's PipeWire view), and keeps it while it lives. The run is stopped with TERM; a
    // reload kills it outright, so --restore runs at the start (only when a run left its mark file).
    readonly property bool _wantMuffle: listening && Prefs.data.dictMuffle
    on_WantMuffleChanged: if (_wantMuffle && !Ui.live) console.log("dev, not done: music behind a wall")
    Process {
        running: root._wantMuffle && Ui.live
        command: ["setpriv", "--pdeathsig", "TERM", "--", "python3", "-I", root._scripts + "yohaku-muffle"]
    }
    Process {
        running: Ui.live
        command: ["sh", "-c", '[ -e "${XDG_RUNTIME_DIR:-/tmp}/yohaku-muffle.on" ] && exec python3 -I "$1" --restore; exit 0', "sh", root._scripts + "yohaku-muffle"]
    }
    // the streams that play (output streams), watched only while the wall is chosen
    readonly property bool _prepOn: Prefs.data.dictMuffle && Ui.live && Pipewire.ready
    readonly property var _playing: _prepOn ? Pipewire.nodes.values.filter(n => n.isStream && n.isSink && n.audio).map(n => n.id) : []
    property var _seen: null                 // the ids already there; null until the first look
    on_PlayingChanged: {
        const fresh = _seen ? _playing.filter(id => !_seen[id]) : [];   // the first look only notes them
        const s = {};
        for (const id of _playing) s[id] = true;
        _seen = _prepOn ? s : null;
        if (fresh.length) Quickshell.execDetached(["python3", "-I", _scripts + "yohaku-muffle", "prep"].concat(fresh.map(String)));
    }
    // chosen (or the shell starting with it): the streams there now get it while they do not play, the ones
    // playing at the start of a dictation; unchosen: it comes off them
    on_PrepOnChanged: if (Ui.live && Pipewire.ready) Quickshell.execDetached(["python3", "-I", _scripts + "yohaku-muffle", _prepOn ? "prep" : "unprep"])
    // the music choice is two places: Voxtype's pause (its own), or the wall (Yohaku's); never both
    readonly property string music: cfg["audio.pause_media"] ? "pause" : Prefs.data.dictMuffle ? "muffle" : "play"
    function setMusic(v, setPref) {
        setPref("dictMuffle", v === "muffle", "Music while you speak");
        setMany([["audio.pause_media", v === "pause"], ["audio.duck_media", false]]);
    }

    // ── Settings → Dictation: voxtype's settings, read when the page asks ──
    property var cfg: ({})                   // `voxtype config get --json`: every key → its value
    property var engines: []                 // compiled engines
    property var models: []                  // [{engine, name, installed}] of compiled engines
    property var devices: []                 // ALSA capture names
    property var svc: ({ unit: false, enabled: false, active: false, failed: false })
    property var tools: ({})                 // wtype, dotool, ydotool, eitype, wl-copy, input (the group): installed / a member;
                                             // wtypeVersion (packaged, "" unknown), wtypeOld (below 0.5: loses letters)
    property var drivers: []                 // [output] driver_order from config.toml; [] = voxtype's own order
    property var info: ({})                  // the running daemon: {model, backend} (`voxtype status --extended`)
    property string error: ""                // the last refused change, said under the page

    readonly property var _asked: ({})
    property bool _fileWanted: false         // config.toml is watched once the page has asked for its values
    function need(what) {
        if (_asked[what] || !has) return;
        _asked[what] = true;
        if (what === "cfg" || what === "drivers") _fileWanted = true;
        _readAll(what);
    }
    function again(what) { if (_asked[what]) _readAll(what); }
    function _readAll(what) {
        if (what === "cfg") _read(argv(["config", "get", "--json"]), out => { try { root.cfg = JSON.parse(out); } catch (e) {} });
        else if (what === "models") {
            _read(argv(["info", "engines", "--json"]), out => {
                try { root.engines = JSON.parse(out).filter(e => e.compiled).map(e => e.name); } catch (e) {}
                root._read(root.argv(["info", "models", "--json"]), out2 => {
                    try {
                        const all = JSON.parse(out2).engines, l = [];
                        for (const e of root.engines) for (const m of ((all[e] || {}).models || [])) l.push({ engine: e, name: m.name, installed: !!m.installed, arg: m.download_arg || m.name });
                        root.models = l;
                    } catch (e) {}
                });
            });
        }
        else if (what === "devices") _read(argv(["info", "devices", "--json"]), out => { try { root.devices = JSON.parse(out).map(d => d.name); } catch (e) {} });
        else if (what === "svc") _read(["sh", "-c", "systemctl --user cat voxtype.service >/dev/null 2>&1 && echo unit; systemctl --user is-enabled voxtype.service 2>/dev/null; systemctl --user is-active voxtype.service 2>/dev/null"],
            out => { const w = out.split(/\s+/); root.svc = { unit: w.includes("unit"), enabled: w.includes("enabled"), active: w.includes("active"), failed: w.includes("failed") }; });
        else if (what === "tools") _read(["sh", "-c", "for c in wtype dotool ydotool eitype wl-copy; do command -v $c >/dev/null && echo $c; done; id -nG | tr ' ' '\\n' | grep -qx input && echo input; echo \"wtypev=$($1)\"",
                                          "sh", _scripts + "yohaku-wtype-version"],
            out => {
                const o = {};
                for (let l of out.split("\n")) {
                    l = l.trim();
                    if (l.startsWith("wtypev=")) o.wtypeVersion = l.slice(7);   // "0.4"; "" when no package owns it
                    else if (l) o[l] = true;
                }
                // before 0.5 wtype loses letters of longer or non-Latin text (scripts/yohaku-wtype-version)
                const v = (o.wtypeVersion || "").split(".").map(Number);
                o.wtypeOld = v.length === 2 && v[0] === 0 && v[1] < 5;
                root.tools = o;
            });
        else if (what === "drivers" && cfgFile.path) cfgFile.reload();
        else if (what === "info") _read(argv(["status", "--format", "json", "--extended"]), out => { try { root.info = JSON.parse(out); } catch (e) { root.info = {}; } });
    }
    // config.toml itself: for driver_order (an array `config set` does not take), and to notice edits made elsewhere
    FileView {
        id: cfgFile
        path: root._fileWanted ? root.config : ""
        watchChanges: true
        printErrors: false
        onFileChanged: { reload(); root.again("cfg"); root.again("models"); }
        onLoaded: {
            // driver_order = ["wtype", "dotool"] inside [output] (one line or several)
            const t = text(), sec = t.split(/^\s*\[/m).find(s => /^output\]/.test(s)) || "";
            const m = sec.match(/^\s*driver_order\s*=\s*\[([^\]]*)\]/m);
            root.drivers = m ? (m[1].match(/"[^"]*"/g) || []).map(s => s.slice(1, -1)) : [];
        }
        onLoadFailed: root.drivers = []
    }

    // one value of voxtype's config; "" or null puts the key back to voxtype's default
    function set(key, value) { setMany([[key, value]]); }
    // several, one after another (two writers at once could lose one)
    function setMany(pairs) {
        const c = Object.assign({}, cfg);
        for (const [k, v] of pairs) c[k] = v;
        cfg = c;                                                        // shown at once; read back after
        const cmds = pairs.map(([k, v]) => v === null || v === "" ? ["config", "unset", k] : ["config", "set", k, String(v)]);
        const next = () => {
            const args = cmds.shift();
            if (args) _change(argv(args), "voxtype " + args.slice(0, 3).join(" "), next);
            else root.again("cfg");
        };
        next();
    }
    // a model that is already on disk: engine and model in one write
    function pick(engine, model) { _change(argv(["config", "select-model", engine, model]), "Model " + model); }
    // the typing tool tried first: the rest stay behind it in voxtype's order, the clipboard last
    function setDriver(first) {
        const order = first ? [first].concat(["wtype", "eitype", "dotool", "ydotool", "clipboard"].filter(d => d !== first)) : [];
        drivers = order;
        _change(["python3", "-I", _scripts + "yohaku-voxtype-drivers", config, JSON.stringify(order)], "Typing tool");
    }
    function _change(cmd, label, then) {
        if (!live) { console.log("dev, not done: " + cmd.join(" ")); if (then) then(); return; }
        _read(cmd, (out, err, code) => {
            if (code !== 0) root.error = label + ": " + ((err || out).trim().split("\n").filter(l => l.trim())[0] || "exit " + code);
            else { root.error = ""; root._restartSoon(); }
            if (then) then(); else root.again("cfg");
        });
    }

    // every voxtype setting is read at the daemon's start: one restart after the edits settle, never mid-sentence
    property bool pending: false             // a restart is waiting
    function _restartSoon() { pending = true; restartTimer.restart(); }
    Timer {
        id: restartTimer
        interval: 1200
        onTriggered: {
            if (root.active) { restart(); return; }
            root.pending = false;
            if (root.test) { console.log("test daemon: restart it by hand to apply"); return; }
            // a restart is a start to systemd: a few settings changed within minutes would hit the unit's start
            // limit (StartLimitBurst) and leave voice typing dead, so the count is cleared first; one that
            // failed is started again, one stopped on purpose stays stopped
            root._read(["sh", "-c", "systemctl --user reset-failed voxtype.service 2>/dev/null; "
                + "if systemctl --user is-active -q voxtype.service || systemctl --user is-failed -q voxtype.service; "
                + "then systemctl --user restart voxtype.service; fi"], (out, err, code) => {
                root.error = code === 0 ? "" : "voxtype.service: " + (err.trim().split("\n").pop() || "exit " + code);
                root.again("svc");
            });
        }
    }
    // voice typing on or off: the user service, now and at login
    function setService(on) {
        if (!Ui.live) { console.log("dev, not done: voxtype.service " + (on ? "on" : "off")); return; }   // the real service, even beside a test daemon
        _read(["sh", "-c", "systemctl --user reset-failed voxtype.service 2>/dev/null; systemctl --user " + (on ? "enable" : "disable") + " --now voxtype.service"], (out, err, code) => {
            root.error = code === 0 ? "" : "voxtype.service: " + (err.trim().split("\n").pop() || "exit " + code);
            root.again("svc");
        });
    }

    function _read(cmd, done) { job.createObject(root, { command: cmd, done: done }); }
    Component {
        id: job
        Process {
            id: p
            property var done: null
            running: true
            property int code: -1
            property int parts: 0
            stdout: StdioCollector { id: out; onStreamFinished: p.part() }
            stderr: StdioCollector { id: err; onStreamFinished: p.part() }
            onExited: c => { p.code = c; p.part(); }
            function part() {
                if (++parts < 3) return;
                if (p.done) { try { p.done(out.text, err.text, p.code); } catch (e) { console.warn("Dictation: " + e); } }
                p.destroy();
            }
        }
    }
}
