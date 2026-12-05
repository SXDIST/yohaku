pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// niri over its IPC socket. One long-lived EventStream connection, no polling, no `niri msg` processes.
// State is kept in plain JS objects; only the few values the UI binds to are properties, and each one is
// reassigned only when it actually changed, so a chatty terminal title never re-evaluates the workspaces.
Singleton {
    id: root

    readonly property string socket: Quickshell.env("NIRI_SOCKET")
    readonly property bool available: socket !== ""

    // ── what the UI binds to ────────────────────────────────────────────
    property var workspaces: []          // [{id, idx, output, active, focused, urgent, occupied}] sorted by output, idx
    property int focusedWindowId: -1
    property string focusedTitle: ""
    property string focusedAppId: ""
    property var layouts: []             // ["English (US)", "Russian"]
    property int layoutIdx: 0
    readonly property string layoutShort: shortName(layouts[layoutIdx] || "")
    property bool overview: false
    property string focusedOutput: ""

    // a password prompt of the polkit agent (hyprpolkitagent, polkit-gnome, -kde, -mate, lxqt, Soteria) is open: it
    // is an ordinary window, so the sheets on the overlay layer step aside while it asks (Ui.aside)
    property bool asking: false
    function _publishAsking() {
        let a = false;
        for (const id in _win) if (/polkit|policykit|soteria/i.test(_win[id].app_id || "")) { a = true; break; }
        if (a !== asking) asking = a;
    }

    function workspacesOn(output) { return workspaces.filter(w => w.output === output); }

    // ── actions ──────────────────────────────────────────────────────────
    function action(name, args) { request({ "Action": { [name]: args || {} } }); }
    function focusWorkspace(id) { action("FocusWorkspace", { "reference": { "Id": id } }); }
    function switchLayout(next) { action("SwitchLayout", { "layout": next ? "Next" : "Prev" }); }
    function focusWindow(id) { action("FocusWindow", { "id": id }); }
    // Apps start as children of niri, not of the shell: they get the session's environment, not ours,
    // and survive a shell restart.
    function spawn(argv) { action("Spawn", { "command": argv }); }

    // Where windows are (dots/WindowDots.qml reads it): bumped when windows open, close, move, resize or
    // change focus, not on a title change.
    property int geometry: 0
    function windowsOn(wsId) { const l = []; for (const id in _win) if (_win[id].workspace_id === wsId) l.push(_win[id]); return l; }
    function activeWindowOf(wsId) { const w = _ws[wsId]; return w ? w.active_window_id : null; }

    // Screens a fullscreen window covers right now: its workspace is shown there, it is that workspace's active
    // window and the overview is closed. niri draws it over the top layer, so the bar on that screen is not seen
    // and stops whatever only moves it (BarBody: the load meters, the visualizer, the lyric line).
    // A fullscreen tile is the whole screen; any other tiled one stays out of the bar's exclusive zone.
    property var covered: []
    function _publishCover() {
        const out = [];
        if (!overview) {
            const screens = Quickshell.screens;
            for (let i = 0; i < screens.length; i++) {
                const s = screens[i];
                let ws = null;
                for (const id in _ws) if (_ws[id].output === s.name && _ws[id].is_active) { ws = _ws[id]; break; }
                const w = ws ? _win[ws.active_window_id] : null;
                const t = w && !w.is_floating && !w.is_minimized && !w.is_shaded && w.layout ? w.layout.tile_size : null;
                if (t && t[0] >= s.width - 1 && t[1] >= s.height - 1) out.push(s.name);
            }
        }
        if (out.join("\n") !== covered.join("\n")) covered = out;
    }
    onGeometryChanged: Qt.callLater(_publishCover)
    onOverviewChanged: _publishCover()
    Connections { target: Quickshell; function onScreensChanged() { Qt.callLater(root._publishCover); } }

    // Windows on demand (the launcher reads this when it opens; nothing binds to it, so title churn is free).
    function windowList() {
        const out = [];
        for (const id in _win) {
            const w = _win[id], ws = _ws[w.workspace_id];
            out.push({ id: w.id, title: w.title || "", appId: w.app_id || "", ws: ws ? ws.idx : 0, focused: !!w.is_focused });
        }
        return out.sort((a, b) => a.ws - b.ws || a.id - b.id);
    }

    // ── internals ─────────────────────────────────────────────────────────
    property var _ws: ({})       // id → workspace from niri
    property var _win: ({})      // id → window from niri

    function shortName(name) {
        const known = { "English": "en", "Russian": "ru", "Ukrainian": "ua", "German": "de", "French": "fr" };
        for (const k in known) if (name.startsWith(k)) return known[k];
        return name.slice(0, 2).toLowerCase();
    }

    function _publishWorkspaces() {
        const occupied = {};
        for (const id in _win) { const w = _win[id]; if (w.workspace_id !== null) occupied[w.workspace_id] = true; }
        const list = Object.values(_ws).map(w => ({
            id: w.id, idx: w.idx, output: w.output || "", active: w.is_active, focused: w.is_focused,
            urgent: !!w.is_urgent, occupied: !!occupied[w.id]
        })).sort((a, b) => a.output === b.output ? a.idx - b.idx : (a.output < b.output ? -1 : 1));
        if (JSON.stringify(list) !== JSON.stringify(workspaces)) workspaces = list;
        const f = list.find(w => w.focused);
        if (f && f.output !== focusedOutput) focusedOutput = f.output;
    }

    function _publishFocus() {
        const w = _win[focusedWindowId];
        const title = w ? (w.title || "") : "", app = w ? (w.app_id || "") : "";
        if (title !== focusedTitle) focusedTitle = title;
        if (app !== focusedAppId) focusedAppId = app;
    }

    property var _casts: ({})
    property var casts: []                 // active screencasts [{stream_id, target, pid, …}]
    function _publishCasts() { const l = []; for (const id in _casts) if (_casts[id].is_active !== false) l.push(_casts[id]); casts = l; }

    function _handle(line) {
        let ev;
        try { ev = JSON.parse(line); } catch (e) { return; }
        if (ev.Ok !== undefined || ev.Err !== undefined) return;
        const kind = Object.keys(ev)[0], d = ev[kind];
        switch (kind) {
        case "WorkspacesChanged":
            _ws = {}; for (const w of d.workspaces) _ws[w.id] = w;
            _publishWorkspaces(); geometry++; break;
        case "WorkspaceActivated": {
            const t = _ws[d.id]; if (!t) break;
            for (const id in _ws) {
                const w = _ws[id];
                if (w.output === t.output) w.is_active = w.id === d.id;
                if (d.focused) w.is_focused = w.id === d.id;
            }
            _publishWorkspaces(); geometry++; break;
        }
        case "WorkspaceActiveWindowChanged":
            if (_ws[d.workspace_id]) { _ws[d.workspace_id].active_window_id = d.active_window_id; geometry++; } break;
        case "WorkspaceUrgencyChanged":
            if (_ws[d.id]) { _ws[d.id].is_urgent = d.urgent; _publishWorkspaces(); } break;
        case "WindowsChanged": {
            _win = {}; let f = -1;
            for (const w of d.windows) { _win[w.id] = w; if (w.is_focused) f = w.id; }
            focusedWindowId = f; _publishWorkspaces(); _publishFocus(); _publishAsking(); geometry++; break;
        }
        case "WindowOpenedOrChanged": {
            const w = d.window, old = _win[w.id];
            _win[w.id] = w;
            if (w.is_focused) { for (const id in _win) if (+id !== w.id) _win[id].is_focused = false; focusedWindowId = w.id; }
            if (!old || old.workspace_id !== w.workspace_id) _publishWorkspaces();
            if (w.id === focusedWindowId) _publishFocus();
            if (!old || old.app_id !== w.app_id) _publishAsking();
            if (!old || old.workspace_id !== w.workspace_id || old.is_focused !== w.is_focused || old.is_floating !== w.is_floating
                || JSON.stringify(old.layout) !== JSON.stringify(w.layout)) geometry++;
            break;
        }
        case "WindowClosed":
            delete _win[d.id];
            if (d.id === focusedWindowId) focusedWindowId = -1;
            _publishWorkspaces(); _publishFocus(); _publishAsking(); geometry++; break;
        case "WindowFocusChanged":
            focusedWindowId = d.id === null ? -1 : d.id;
            for (const id in _win) _win[id].is_focused = +id === focusedWindowId;
            _publishFocus(); geometry++; break;
        case "WindowLayoutsChanged":
            for (const ch of d.changes) if (_win[ch[0]]) _win[ch[0]].layout = ch[1];
            geometry++; break;
        case "WindowUrgencyChanged":
            if (_win[d.id]) _win[d.id].is_urgent = d.urgent; break;
        case "KeyboardLayoutsChanged":
            layouts = d.keyboard_layouts.names; layoutIdx = d.keyboard_layouts.current_idx; break;
        case "KeyboardLayoutSwitched":
            layoutIdx = d.idx; break;
        case "OverviewOpenedOrClosed":
            overview = d.is_open; break;
        // screencasts (portal and wlr-screencopy): the bar's REC
        case "CastsChanged":
            _casts = {}; for (const c of d.casts || []) _casts[c.stream_id] = c;
            _publishCasts(); break;
        case "CastStartedOrChanged":
            _casts[d.cast.stream_id] = d.cast; _publishCasts(); break;
        case "CastStopped":
            delete _casts[d.stream_id]; _publishCasts(); break;
        }
    }

    Socket {
        id: events
        path: root.socket
        connected: root.available
        onConnectedChanged: {
            if (connected) { write('"EventStream"\n'); flush(); }
            else if (root.available) retry.start();
        }
        parser: SplitParser { onRead: line => root._handle(line) }
    }
    Timer { id: retry; interval: 1000; onTriggered: events.connected = true }

    // one request per connection: niri replies once and closes
    property var _queue: []
    property bool _busy: false
    function request(obj) { _queue.push(JSON.stringify(obj)); _pump(); }
    function _pump() {
        if (_busy || !_queue.length || !available) return;
        _busy = true; req.connected = true;
    }
    Socket {
        id: req
        path: root.socket
        onConnectedChanged: {
            if (connected) { write(root._queue.shift() + "\n"); flush(); }
            else { root._busy = false; Qt.callLater(root._pump); }
        }
        parser: SplitParser { onRead: line => { if (line.includes('"Err"')) console.warn("niri:", line); req.connected = false; } }
    }
}
