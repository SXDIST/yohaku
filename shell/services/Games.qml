pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Games (Settings → Games). Three parts:
//
// - Which windows are games: Steam's (app id steam_app_<id>, the tools among them left out), gamescope's,
//   and what Settings → Games → Other games adds. While one has focus the shell keeps out of the way
//   (`quiet`: notification cards wait; `keepSuper`: Super alone does nothing; `calm`: the bar's visualizer
//   rests), and while one is open nothing locks or sleeps (`holdAwake`) and power-profiles-daemon holds the
//   performance profile (`powerprofilesctl launch`, released when the game closes or the shell dies). On
//   angel-niri a game's screen may tear and the other screens draw less (its set-tearing and
//   set-background-fps, found by asking niri once).
// - Steam (scripts/yohaku-games): its Proton versions and installed games, read 4 s after start and when the
//   page opens, kept in the state dir (steam.json) so NiriConf knows the tools at once. Proton choices wait
//   in Prefs.gamePending until Steam is closed (it writes its files back as it quits): a waiting helper
//   writes them then, or "Restart Steam" closes it, writes and starts it again.
// - How a game starts: games.json beside niri.kdl, read by scripts/yohaku-game at every start (its launch
//   options say `yohaku game %command%`), so nothing in Steam changes when one of these does.
Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")
    readonly property string dir: (Ui.demo ? Quickshell.env("XDG_STATE_HOME") : home + "/.local/state") + "/yohaku"
    readonly property string script: Quickshell.shellDir + "/../scripts/yohaku-games"
    // what goes before %command% in Steam: this clone's bin/yohaku, as a plain path
    readonly property string launcher: Quickshell.shellDir.replace(/\/shell\/?$/, "") + "/bin/yohaku"
    readonly property string wrapPrefix: (/^[\w\/.+-]+$/.test(launcher) ? launcher : JSON.stringify(launcher)) + " game "

    // ── which windows are games ─────────────────────────────────────────
    property var steam: ({})                 // the last scan: {found, running, tools, default, games, notGames}
    readonly property var toolIds: steam.notGames || []
    readonly property var _own: {
        const m = Prefs.data.gameMatch || "";
        try { return m ? new RegExp(m) : null; } catch (e) { return null; }
    }
    function isGame(appId) {
        if (!appId) return false;
        const s = /^steam_app_([1-9][0-9]*)$/.exec(appId);
        if (s) return toolIds.indexOf(s[1]) < 0;
        return appId === "gamescope" || !!(_own && _own.test(appId));
    }
    // the open game windows' outputs, the focused one first
    property string gameOutput: ""
    property bool running: false
    readonly property bool playing: !Ui.locked && isGame(Niri.focusedAppId)
    function _look() {
        let out = "", any = false;
        for (const id in Niri._win) {
            const w = Niri._win[id];
            if (!isGame(w.app_id)) continue;
            const ws = Niri._ws[w.workspace_id];
            if (!any || w.is_focused) out = ws ? ws.output || "" : "";
            any = true;
        }
        if (running !== any) running = any;
        if (gameOutput !== out) gameOutput = out;
    }
    Connections {
        target: Niri
        function onGeometryChanged() { root._look(); }
        function onFocusedAppIdChanged() { root._look(); }
    }
    onToolIdsChanged: _look()
    on_OwnChanged: _look()

    readonly property bool quiet: playing && Prefs.data.gameQuiet
    readonly property bool keepSuper: playing && Prefs.data.gameNoSuper
    readonly property bool calm: playing && Prefs.data.gameCalm && Ui.open === ""
    readonly property bool holdAwake: running && Prefs.data.gameAwake

    // power-profiles-daemon's performance profile, held while a game is open (a hold, not a change: the
    // profile chosen in Settings comes back by itself)
    Process {
        running: root.running && Prefs.data.gamePerf && Ui.live && PowerProfiles.hasPerformanceProfile
        command: ["setpriv", "--pdeathsig", "TERM", "--", "powerprofilesctl", "launch", "-p", "performance", "-r", "A game is open (Yohaku)", "--", "sleep", "infinity"]
    }

    // ── angel-niri: tearing and the other screens' rate ─────────────────
    property bool angel: false               // this niri has set-tearing / set-background-fps
    property bool _askedAngel: false
    function needAngel() { if (!_askedAngel) { _askedAngel = true; angelCheck.running = true; } }
    Process {
        id: angelCheck
        command: ["niri", "msg", "action", "set-tearing", "--help"]
        stdout: StdioCollector {}
        onExited: code => root.angel = code === 0
    }
    onRunningChanged: { if (running) needAngel(); _angelApply(); }
    onGameOutputChanged: _angelApply()
    onAngelChanged: _angelApply()
    readonly property bool _tearWanted: running && angel && Prefs.data.gameTear
    readonly property int _bgWanted: running && angel ? Prefs.data.gameBgFps : 0
    on_TearWantedChanged: _angelApply()
    on_BgWantedChanged: _angelApply()
    property string _tearOn: ""              // the output tearing was allowed on
    property string _bgOn: ""
    function _niri(args) {
        if (!Ui.live) { console.log("dev, not done: niri msg action " + args.join(" ")); return; }
        Quickshell.execDetached(["niri", "msg", "action"].concat(args));
    }
    function _angelApply() {
        const out = _tearWanted ? gameOutput : "";
        if (out !== _tearOn) {
            if (_tearOn) _niri(["set-tearing", "--on", "false", "--output", _tearOn]);
            if (out) _niri(["set-tearing", "--on", "true", "--output", out]);
            _tearOn = out;
        }
        const bg = _bgWanted > 0 ? gameOutput + "@" + _bgWanted : "";
        if (bg !== _bgOn) {
            if (bg) _niri(["set-background-fps", String(_bgWanted), "--output", gameOutput]);
            else _niri(["set-background-fps", "0"]);
            _bgOn = bg;
        }
    }

    // ── Steam ───────────────────────────────────────────────────────────
    readonly property var pending: Prefs.data.gamePending || ({})
    readonly property int pendingCount: Object.keys(pending).length
    // Proton for a game ("0": every game) as Steam has it, and as it will be
    function protonNow(id) { return id === "0" ? steam.default || "" : ((steam.games || []).find(g => g.id === id) || {}).proton || ""; }
    function protonOf(id) { return pending[id] !== undefined ? pending[id] : protonNow(id); }
    // the pending list with one choice more (or less, when it is what Steam has already)
    function withProton(id, name) {
        const p = JSON.parse(JSON.stringify(pending));
        if (name === protonNow(id)) delete p[id]; else p[id] = name;
        return p;
    }
    function toolTitle(name) {
        const t = (steam.tools || []).find(x => x.name === name);
        return t ? t.title : name;
    }
    readonly property bool _wrapOff: (steam.games || []).some(g => g.kind === "game" ? !!g.wrapped !== !!Prefs.data.gameWrap : (!!g.wrapped && !Prefs.data.gameWrap))
    readonly property bool needsWrite: !!steam.found && (pendingCount > 0 || _wrapOff)
    property string applying: ""             // "restart" while Steam is closed, written and started again
    property string lastError: ""

    function scan() { if (!lister.running) lister.running = true; }
    Process {
        id: lister
        command: ["setpriv", "--pdeathsig", "TERM", "--", "python3", "-I", root.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                let d;
                try { d = JSON.parse(text); } catch (e) { return; }
                const json = JSON.stringify(d);
                if (json === root._steamJson) return;
                root._steamJson = json; root.steam = d;
                cache.setText(json);
            }
        }
    }
    property string _steamJson: ""
    FileView {
        id: cache
        path: Quickshell.statePath("steam.json")
        blockLoading: true
        printErrors: false
        onLoaded: { try { root.steam = JSON.parse(text()); root._steamJson = text(); } catch (e) {} }
    }
    // read once after start, while the shell has settled (~0.2 s of one core)
    Timer { running: true; interval: 4000; onTriggered: root.scan() }

    // what was written: the pending choices that were, and are still the same, go
    function _done(text) {
        let r;
        try { r = JSON.parse(text.trim().split("\n").pop()); } catch (e) { r = { ok: false, error: "Steam's files were not written" }; }
        if (!r.ok) {
            // Steam came back before the write: wait for it again
            if (r.error === "Steam is open") arm.restart(); else lastError = r.error || "Steam's files were not written";
            return;
        }
        lastError = "";
        if (r.dry) console.log("dev, not done: Steam " + JSON.stringify({ proton: r.proton, launch: r.launch }));
        const p = JSON.parse(JSON.stringify(pending));
        for (const k in r.proton || {}) if (p[k] === r.proton[k]) delete p[k];
        Prefs.data.gamePending = p;
        scan();
    }
    // waits for Steam to close, then writes (at once when it is closed). It reads games.json as it writes,
    // so it starts after that file has been written (settle) and never needs restarting for a new choice.
    onNeedsWriteChanged: arm.restart()
    Timer { id: arm; interval: 800; onTriggered: root._arm() }
    function _arm() {
        if (needsWrite && applying === "" && !lastError && !waiter.running) waiter.running = true;
    }
    Process {
        id: waiter
        command: ["setpriv", "--pdeathsig", "TERM", "--", "python3", "-I", root.script, "apply", "--wait"].concat(Ui.live ? [] : ["--dry"])
        stdout: StdioCollector { onStreamFinished: root._done(text) }
    }
    function restart() {
        if (applying || running) return;
        lastError = "";
        applying = "restart";
        waiter.running = false;
        restarter.running = true;
    }
    Process {
        id: restarter
        command: ["python3", "-I", root.script, "apply", "--restart"].concat(Ui.live ? [] : ["--dry"])
        stdout: StdioCollector { onStreamFinished: { root.applying = ""; root._done(text); } }
    }
    // a failed write is tried again when something changes
    onPendingChanged: { lastError = ""; arm.restart(); }

    // ── while Settings → Games shows: is Steam open ─────────────────────
    property int watchers: 0
    function watch() { if (watchers++ === 0) { scan(); needAngel(); } }
    function unwatch() { watchers = Math.max(0, watchers - 1); }
    Timer {
        running: root.watchers > 0 && !lister.running
        interval: 3000; repeat: true
        onTriggered: steamCheck.running = true
    }
    Process {
        id: steamCheck
        command: ["pgrep", "-x", "steam"]
        onExited: code => {
            const r = code === 0;
            if (root.steam.found && root.steam.running !== r) root.steam = Object.assign({}, root.steam, { running: r });
        }
    }

    // ── games.json: how each game starts (scripts/yohaku-game) and what Steam is to be told ──
    readonly property string text: {
        const D = Prefs.data;
        return JSON.stringify({
            default: { gamemode: D.gameMode, mangohud: D.gameMango, wayland: D.gameWayland, dlss: D.gameDlss, fsr: D.gameFsr,
                       fps: D.gameFps, scope: D.gameScope, scopeScale: D.gameScopeScale, scopeFilter: D.gameScopeFilter,
                       env: D.gameEnv, vrr: D.gameVrr },
            games: D.games || {},
            steam: { proton: D.gamePending || {}, wrap: D.gameWrap ? root.wrapPrefix : "" }
        }, null, 1) + "\n";
    }
    onTextChanged: settle.restart()
    Timer { id: settle; interval: 300; onTriggered: root._write() }
    Component.onCompleted: { _write(); _look(); arm.restart(); }
    FileView {
        id: file
        path: root.dir + "/games.json"
        printErrors: false
        blockLoading: true
        atomicWrites: true
    }
    function _write() { if (file.text() !== text) mkdir.running = true; }
    Process {
        id: mkdir
        command: ["mkdir", "-p", root.dir]
        onExited: file.setText(root.text)
    }
}
