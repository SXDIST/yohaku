pragma Singleton
import QtQuick
import Quickshell

// Shell-wide UI state: which popup is open, whether the session is locked, where popups appear.
Singleton {
    id: root
    readonly property bool dev: Quickshell.env("YOHAKU_DEV") === "1"
    // The dev stand shares this machine's PipeWire, BlueZ, NetworkManager and Easy Effects. There, changes
    // to them are logged instead of done, unless YOHAKU_LIVE=1.
    readonly property bool live: !dev || Quickshell.env("YOHAKU_LIVE") === "1"
    // YOHAKU_DEMO=1 (stand only): a made-up computer and person in place of this one's, for screenshots
    // and recordings (dev/nested.sh demo)
    readonly property bool demo: dev && Quickshell.env("YOHAKU_DEMO") === "1"
    function act(what, fn) {
        if (live) fn();
        else console.log("dev, not done: " + what);
    }

    // what niri's Mod is: Super, but Alt when niri runs in a window on another desktop (its winit output).
    // The demo stand is such a window too, but its pictures show the keys of a real session
    readonly property string modKey: {
        if (demo) return "Super";
        const l = Quickshell.screens;
        for (let i = 0; i < l.length; i++) if (l[i].name === "winit") return "Alt";
        return "Super";
    }

    property string open: ""            // the one popup that is open: "launcher", "control", "mixer", "notifs", "player", "calendar", "load", "keys", "walls", "share", "start", "clipboard"
    property string page: ""            // drill-in page of the control centre: "network", "bluetooth", "sound"
    property string load: "cpu"         // the Load panel's page: "cpu", "gpu", "mem", "disk" (kept while closed)
    property bool locked: false
    // the Settings sheet (over the dimmed screen, as the popups are; a popup opening closes it)
    property bool settings: false
    // a file dialog (zenity) of Settings or the wallpaper chooser is open: they step aside so it is not under them
    property bool picking: false
    // the scrim under the sheets: Settings, the wallpaper chooser, the shortcuts (walls/Dim): on while any wants it
    property var dims: ({})
    readonly property bool dimmed: Object.keys(dims).some(k => dims[k])
    function dim(name, on) {
        if (!!dims[name] === on) return;
        const d = Object.assign({}, dims);
        d[name] = on;
        dims = d;
    }
    // Settings, the wallpaper chooser and the shortcuts hand over to each other (components/SheetSwap). A plain store: a sheet
    // reads it once as it is made, so nothing rebinds; sheetsRev tells a sheet that another took over from it.
    readonly property var _sheets: ({})
    property int sheetsRev: 0
    property int sheetCovered: 0        // the sheet (its id) whose place another has taken: it goes at once
    property int _sheetId: 0
    function sheetPut(name, r, from) {
        const id = ++_sheetId;
        _sheets[id] = { name: name, r: r, open: true, left: 0, from: from || 0 };
        sheetsRev++;
        return id;
    }
    function sheetSet(id, key, v) {
        const e = _sheets[id];
        if (!e) return;
        e[key] = v;
        if (key === "open") e.left = v ? 0 : Date.now();
    }
    function sheetDrop(id) {
        if (!_sheets[id]) return;
        delete _sheets[id];
        if (sheetCovered === id) sheetCovered = 0;
        sheetsRev++;
    }
    // another sheet that is open, or was closed just now for this one: where it is
    function sheetFrom(name) {
        for (const id in _sheets) {
            const e = _sheets[id];
            if (e.name !== name && (e.open || Date.now() - e.left < 250))
                return { id: Number(id), name: e.name, x: e.r.x, y: e.r.y, w: e.r.width, h: e.r.height };
        }
        return null;
    }
    function sheetHeld(id) {
        for (const k in _sheets) if (_sheets[k].from === id) return true;
        return false;
    }
    property string settingsPage: "appearance"
    property string settingsQuery: ""   // "/words" instead of a page: open with that search
    signal settingsSearch(string q)
    function showSettings(page) {       // never closes it
        if (page && page[0] === "/") { settingsQuery = page.slice(1); settingsSearch(settingsQuery); page = ""; }
        if (page) settingsPage = page;
        open = ""; settings = true;
    }
    function settingsAt(page) {
        if (page && page[0] === "/") { showSettings(page); return; }
        if (settings && (!page || page === settingsPage)) { settings = false; return; }
        if (page) settingsPage = page;
        open = ""; settings = true;
    }
    onOpenChanged: { if (open !== "control") page = ""; if (open !== "") settings = false; }

    // typed into the start panel, on its way to the launcher's query line: the launcher takes it when it opens
    // and whatever comes while its window is still on the way (the start panel keeps the keyboard till then)
    property string launcherQuery: ""
    function launch(q) { launcherQuery += q; open = "launcher"; }

    function toggle(name) { open = open === name ? "" : name; }
    // a bar meter (or the control centre's numbers): the Load panel at that page; the same meter again closes it
    function toggleLoad(kind) {
        if (open === "load" && load === kind) { open = ""; return; }
        load = kind; open = "load";
    }
    function show(name) { open = name; }
    function close() { open = ""; }
    // byIdle: the idle timer locked it; then Settings → Lock screen's grace lets any key back in for a while
    property real lockedAt: 0
    property bool lockedByIdle: false
    function lock(byIdle) { open = ""; lockedAt = Date.now(); lockedByIdle = !!byIdle; locked = true; }
    // Settings → Power → Stay awake now: the idle timers wait until it is turned off (not kept across restarts)
    property bool awake: false
    // sleep, locked first when Settings → Lock & power says so: the lock gets half a second to cover the
    // screens, so waking never shows the desktop for a frame
    function suspend() {
        if (Prefs.lockOnSleep && !locked) lock();
        if (dev) { console.log("dev, not done: systemctl suspend"); return; }   // never, even with YOHAKU_LIVE
        _suspend.restart();
    }
    property Timer _suspend: Timer { interval: 500; onTriggered: Quickshell.execDetached(["systemctl", "suspend"]) }
    // the session's actions, for the control centre and the start panel: lock · suspend · logout · reboot ·
    // poweroff. On the dev stand only lock and suspend's lock run; the rest goes to the log, even with YOHAKU_LIVE
    function session(key) {
        if (key === "lock") { lock(); return; }
        open = "";
        if (key === "suspend") { suspend(); return; }
        if (dev) { console.log("dev, not done: " + key); return; }
        if (key === "logout") Niri.action("Quit", { "skip_confirmation": true });
        else if (key === "reboot" || key === "poweroff") Quickshell.execDetached(["systemctl", key]);
    }

    // the main screen: the one Settings → Displays marks, else the first one
    readonly property string mainScreen: {
        const outs = Prefs.outputs || {}, all = Quickshell.screens;
        for (const n in outs) if (outs[n].primary) for (let i = 0; i < all.length; i++) if (all[i].name === n) return n;
        return all.length ? all[0].name : "";
    }
    // popups go to the output niri has focused
    readonly property var screen: {
        const name = Niri.focusedOutput, all = Quickshell.screens;
        for (let i = 0; i < all.length; i++) if (all[i].name === name) return all[i];
        return all.length ? all[0] : null;
    }
}
