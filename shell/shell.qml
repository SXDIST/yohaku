//@ pragma UseQApplication
// Memory: Qt Quick gives every window a 2048² texture atlas (16 MB each) for small images. Ours are tray
// icons and a few tiles, so a 256² atlas is plenty: −34 MB measured with the bar and wallpaper.
//@ pragma Env QSG_ATLAS_WIDTH=256
//@ pragma Env QSG_ATLAS_HEIGHT=256
// The threaded render loop stays: QSG_RENDER_LOOP=basic saves ~27 MB more, but frames lose vsync pacing
// and animation costs twice the CPU. Set it in session/yohaku.env if memory matters more than motion.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.auth
import qs.bar
import qs.dots
import qs.capture
import qs.clipboard
import qs.hotkeys
import qs.launcher
import qs.lock
import qs.notifications
import qs.osd
import qs.services
import qs.settings
import qs.share
import qs.wallpaper
import qs.walls

// Always present: wallpaper and bar on each output. Everything else is created when it is needed and
// destroyed when it is done (components/Lazy.qml).
ShellRoot {
    // services that act without anything on screen asking for them
    readonly property bool _nightLight: NightLight.on       // wlsunset follows the preference from login
    readonly property string _niri: NiriConf.path           // niri's part of the settings is written from the start
    readonly property bool _wall: Wall.making               // a changed wallpaper is remade, whoever changed it
    readonly property bool _superTap: SuperTap.wanted       // Super alone opens the start panel
    readonly property bool _clip: Clip.wanted               // what is copied is kept for Super+V (services/Clip)

    // Settings → Appearance and Bar reach the design tokens here (Theme is below the services)
    Binding { target: Theme; property: "scale"; value: Prefs.uiScale }
    Binding { target: Theme; property: "motion"; value: Prefs.motion }
    Binding { target: Theme; property: "grain"; value: Prefs.grain }
    Binding { target: Theme; property: "barSize"; value: Prefs.barHeight }
    Binding { target: Theme; property: "barBottom"; value: Prefs.barPosition === "bottom" }
    Binding { target: Theme; property: "contrast"; value: Prefs.data.highContrast }
    Binding { target: Theme; property: "chosenUi"; value: Prefs.data.fontUi }
    Binding { target: Theme; property: "chosenDisplay"; value: Prefs.data.fontDisplay }
    Binding { target: Theme; property: "chosenMono"; value: Prefs.data.fontMono }
    // the look of other apps (fonts, text, icons) follows Settings → Fonts and Appearance
    readonly property string _look: Look.text

    Variants {
        model: Quickshell.screens
        Scope {
            id: perScreen
            required property var modelData
            Wallpaper { screen: perScreen.modelData }
            // Settings → Windows → Dots over the others: a layer over the windows, only while it is on
            LazyLoader {
                active: Prefs.data.inactiveDots === "edges" || Prefs.data.inactiveDots === "even"
                WindowDots { screen: perScreen.modelData }
            }
            // Settings → Bar → On every screen, or only on the main one (Displays → Main screen, else the first)
            LazyLoader {
                active: Prefs.data.barScreensAll || perScreen.modelData.name === Ui.mainScreen
                Bar { screen: perScreen.modelData }
            }
        }
    }

    Launcher {}
    Clipboard {}    // Super+V: what was copied (shell/clipboard)
    Dim {}          // the scrim under the sheets: the wallpaper chooser, Settings, the shortcuts
    Walls {}
    Share {}
    Hotkeys {}
    // the launcher opens at once: the desktop entries are scanned at idle after start, not on first open
    Timer { interval: 2000; running: true; onTriggered: DesktopEntries.applications.values.length }
    Osd { id: osd; lift: dictation.atBottom ? dictation.cardH + Theme.s3 : 0 }
    Connections { target: Bright; function onStepped(percent) { osd.brightness(percent); } }
    // dictation (Voxtype): the card while it listens and writes (services/Dictation)
    DictationCard { id: dictation }
    Popups {}
    Lock {}
    Auth { id: auth }   // the polkit agent: a program asks for an administrator's password (shell/auth)
    Settings {}
    // screenshots: the frozen screen, the thumbnail in the corner, the editor (shell/capture, services/Shot)
    Capture {}
    ShotCard {}
    Editor {}
    RecFrame {}

    // The quick way in for niri's binds: `yohaku launcher` writes "toggle<TAB>launcher" into this FIFO
    // (bin/yohaku), and the line calls the IpcHandler function of that name below. A `qs ipc` client takes
    // 40-90 ms just to start, which a key press feels; a line through the FIFO arrives at once. One `cat`
    // (~1 MB) reads it, holding the FIFO open for writing too, so it never sees an end.
    Process {
        readonly property string fifo: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/yohaku/"
            + (Quickshell.env("WAYLAND_DISPLAY") || "wayland-0").replace(/^.*\//, "") + ".in"
        running: true
        command: ["setpriv", "--pdeathsig", "TERM", "--", "sh", "-c",
            'mkdir -p "${1%/*}" && rm -f "$1" && mkfifo -m 600 "$1" && exec cat 3<>"$1" <"$1"', "sh", fifo]
        stdout: SplitParser {
            onRead: line => {
                const a = line.split("\t"), fn = a.shift();
                if (typeof ipc[fn] === "function") ipc[fn](...a);
            }
        }
    }

    // qs -p <shell> ipc call yohaku <function> [arg]   (niri binds call these, through the FIFO above)
    IpcHandler {
        id: ipc
        target: "yohaku"
        function toggle(name: string): void { Ui.toggle(name); }
        function close(): void { Ui.close(); }
        function lock(): void { Ui.lock(); }
        function dnd(): void { Prefs.dnd = !Prefs.dnd; }
        function osd(kind: string): void { osd.show(kind); }    // show without changing anything (tests)
        function brightness(percent: int): void { osd.brightness(percent); }   // show a level the backlight keys set
        // yohaku brightness up|down: the focused screen's dial 5 % (a monitor over DDC/CI too), shown on screen
        function brightStep(dir: string): void { Bright.step(dir); }
        function control(): void { Ui.toggle("control"); }
        function mixer(): void { Ui.toggle("mixer"); }
        function notifs(): void { Ui.toggle("notifs"); }
        function page(name: string): void { Ui.show("control"); Ui.page = name; }
        function player(): void { Ui.toggle("player"); }
        function calendar(): void { Ui.toggle("calendar"); }
        // the Load panel at a page: cpu · gpu · mem · disk (the same page again closes it)
        function load(page: string): void { Ui.toggleLoad(page || Ui.load); }
        function walls(): void { Ui.toggle("walls"); }
        function clipboard(): void { Ui.toggle("clipboard"); }
        function start(): void { Ui.toggle("start"); }
        // dev stand with YOHAKU_POLKIT_TEST=permit|deny: a pretend password request (shell/auth)
        function authTest(message: string): void { auth.pretend(message); }
        // screen sharing (scripts/yohaku-screencast, the session's portal): a request's folder, its thumbnails
        // being ready, the portal giving up on it
        function cast(dir: string): void { Cast.open(dir); }
        function castThumbs(id: string): void { Cast.thumbsReady(id); }
        function castClose(id: string): void { Cast.closed(id); }
        // yohaku dictate [toggle|stop|cancel|again]: Voxtype starts or stops listening, throws it away, or types the last one again
        function dictate(what: string): void {
            if (what === "cancel") Dictation.cancel(); else if (what === "stop") Dictation.stop();
            else if (what === "again") Dictation.typeLast(); else Dictation.toggle();
        }
        // yohaku shot [screen|window|edit FILE]: the overlay, or the whole screen / the focused window at once
        function shot(kind: string, arg: string): void { Shot.take(kind, arg); }
        // yohaku record [pause|stop]: Video on the frozen screen, or stop the running recording; pause / go on
        function record(what: string): void { if (what === "pause") Shot.recPause(); else if (what === "stop") Shot.recStop(); else Shot.take("record", ""); }
        // Settings, at a page ("" = the last one; "bar", "keyboard"…); a second call closes it.
        // "/words" opens it searching for them
        function settings(page: string): void { Ui.settingsAt(page); }
        // one setting, as Settings stores it: pref gaps 8 · pref kbLayouts '"us,de"' (the value is JSON;
        // a bare word is taken as text). An empty value prints the current one.
        function pref(key: string, value: string): string {
            if (!(key in Prefs.data) || typeof Prefs.data[key] === "function") return "no such setting: " + key;
            if (value !== "") { let v; try { v = JSON.parse(value); } catch (e) { v = value; } Edits.set(key, v, key); }
            return JSON.stringify(Prefs.data[key]);
        }
        // run the JS garbage collector now (memory measurements)
        function collect(): void { gc(); }
        // what is open and who keeps which service awake (tests, and "why is this using CPU")
        function state(): string {
            return JSON.stringify({ open: Ui.open, page: Ui.page, locked: Ui.locked, settings: Ui.settings ? Ui.settingsPage : "",
                watchers: { media: Media.watchers, cava: Cava.watchers, cavaFast: Cava.fastWatchers,
                            lyrics: Lyrics.watchers, eq: Eq.watchers, sys: Sys.watchers, sysDetail: Sys.detail, weather: Weather.watchers, dictation: Dictation.levelWatchers },
                dictation: { up: Dictation.up, state: Dictation.state },
                polkit: { agent: auth.registered, asking: !!auth.flow, tries: auth.tries },
                games: { running: Games.running, playing: Games.playing, output: Games.gameOutput, quiet: Games.quiet, awake: Games.holdAwake,
                         calm: Games.calm, angel: Games.angel, pending: Games.pending, needsWrite: Games.needsWrite } });
        }
    }
}
