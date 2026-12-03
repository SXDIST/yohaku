pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Every user choice, kept in the shell's state dir (prefs.json) and written on every change. The Settings
// window (settings/) edits them; what belongs to niri (input, outputs, layout, cursor, shortcuts) is turned
// into a config file by NiriConf. A key missing from an older prefs.json takes its default here.
Singleton {
    id: root
    readonly property var data: adapter            // Prefs.data[key]: the settings window's generic rows
    readonly property PrefsData defaults: PrefsData {}    // every key at its default, never written

    // look
    property alias uiScale: adapter.uiScale              // one knob for the whole UI
    property alias motion: adapter.motion                // "full" · "reduced" · "off" (the shell and niri)
    property alias grain: adapter.grain                  // film grain on panels
    property alias clock24: adapter.clock24
    property alias clockSeconds: adapter.clockSeconds
    property alias dateFormat: adapter.dateFormat        // "short" · "long" · "numeric" · "none"

    // bar
    property alias barHeight: adapter.barHeight          // "compact" · "default" · "roomy"
    property alias barTitle: adapter.barTitle            // the focused window's title after the workspaces
    property alias barWorkspaces: adapter.barWorkspaces  // "numbers" · "dots"
    property alias barLayout: adapter.barLayout          // keyboard layout: "always" · "several" · "never"
    property alias barTray: adapter.barTray
    property alias trayTint: adapter.trayTint            // "bone" · "original"
    property alias barText: adapter.barText              // music: "title" · "lyrics" · "none"
    property alias barViz: adapter.barViz                // "small" · "wide" · "off"
    property alias barEdge: adapter.barEdge              // the bar's bottom hairline becomes the spectrum
    property alias barWeather: adapter.barWeather        // the weather after the clock
    property alias weatherPlace: adapter.weatherPlace    // a city; "" = guessed from the address
    property alias weatherUnits: adapter.weatherUnits    // "c" (and m/s) · "f" (and mph)
    property alias barPosition: adapter.barPosition      // "top" · "bottom"
    property alias barVolume: adapter.barVolume          // the volume icon in the right cluster
    // load meters, always shown (bar/Meters.qml)
    property alias barCpu: adapter.barCpu
    property alias barGpu: adapter.barGpu
    property alias barMem: adapter.barMem
    property alias barStorage: adapter.barStorage        // the system disk: space in use, graph = how busy
    property alias barMeter: adapter.barMeter            // "both" · "number" · "graph"
    // shown only while true, in the signal colour (bar/Alerts.qml)
    property alias barNetLost: adapter.barNetLost
    property alias barRec: adapter.barRec                // screen being recorded or shared (niri casts)
    property alias barMic: adapter.barMic                // an app is listening to the microphone
    property alias barDisk: adapter.barDisk              // under 10 % free on a mounted disk
    property alias barUpdates: adapter.barUpdates        // pacman and Flatpak updates, checked once a day
    property alias barBattery: adapter.barBattery

    // notifications and on-screen display
    property alias dnd: adapter.dnd
    property alias notifTimeout: adapter.notifTimeout    // seconds a card stays; 0: until dismissed
    property alias notifMax: adapter.notifMax            // cards on screen at once
    property alias notifPos: adapter.notifPos            // "top-right" · "top-left" · "bottom-right" · "bottom-left"
    property alias notifCritical: adapter.notifCritical  // critical ones come through Do not disturb
    property alias osd: adapter.osd
    property alias osdMs: adapter.osdMs

    // lock, idle, power
    property alias lockAfter: adapter.lockAfter          // minutes idle; 0: never
    property alias screenOffAfter: adapter.screenOffAfter    // minutes after locking; -1: never
    property alias suspendAfter: adapter.suspendAfter    // minutes idle; 0: never
    property alias lockTrack: adapter.lockTrack          // the playing track on the lock screen
    property alias powerConfirm: adapter.powerConfirm    // restart / shut down / log out ask for a second click
    property alias lockOnSleep: adapter.lockOnSleep      // lock before the computer sleeps
    property alias dimFirst: adapter.dimFirst            // the screen dims 20 s before it locks

    // launcher and apps
    property alias webSearch: adapter.webSearch          // "duckduckgo" · "google" · "startpage" · "brave" · "off"
    property alias launcherSort: adapter.launcherSort    // "used" · "name"
    property alias terminal: adapter.terminal
    property alias browser: adapter.browser              // "" = the system default (xdg-open)
    property alias files: adapter.files

    // music
    property alias lyricsAlign: adapter.lyricsAlign      // word times for line-timed lyrics, from the song's sound
    property alias playerTab: adapter.playerTab          // "lyrics" · "eq"
    property alias seekStep: adapter.seekStep            // seconds, arrow keys in the player
    property alias barVizFps: adapter.barVizFps

    // sound
    property alias volStep: adapter.volStep              // percent, keys and scrolling
    property alias volMax: adapter.volMax                // percent the keys may go up to

    // wallpaper
    property alias wallSource: adapter.wallSource        // the picture it is made from ("" = the bundled one)
    property alias wallMode: adapter.wallMode            // "eye" (live, drawn by the shell) · "dots" · "ascii" · "photo"
    property alias wallPlace: adapter.wallPlace          // "right" · "left" · "fill" · "fit"
    property alias wallInk: adapter.wallInk              // 0..1, how bright the ink is
    property alias wallInvert: adapter.wallInvert        // "auto" · "on" · "off"
    property alias wallFile: adapter.wallFile            // the made wallpaper ("" = the bundled one)
    property alias wallStamp: adapter.wallStamp          // changes with every new one, so the image reloads
    // what the wallpaper and the lock screen show: the picture itself (photo), the one made from it, or ours
    // a command in the chosen terminal ("-e": kitty, foot, alacritty, wezterm and ghostty all take it)
    function termArgv(argv) { return String(terminal || "kitty").split(/\s+/).filter(a => a).concat(["-e"]).concat(argv); }
    // the web search's address for a query, or "" when it is off
    function webUrl(q) {
        const base = { duckduckgo: "https://duckduckgo.com/?q=", google: "https://www.google.com/search?q=",
                       startpage: "https://www.startpage.com/do/search?q=", brave: "https://search.brave.com/search?q=" }[webSearch];
        return base ? base + encodeURIComponent(q) : "";
    }
    readonly property bool wallPhoto: wallMode === "photo" && wallSource !== ""
    readonly property bool wallEye: wallMode === "eye"
    readonly property string wallUrl: wallPhoto ? "file://" + wallSource
        : wallFile ? "file://" + wallFile : Qt.resolvedUrl("../assets/wall.png")

    // night light
    property alias nightLight: adapter.nightLight
    property alias nightFrom: adapter.nightFrom          // "HH:MM"
    property alias nightTo: adapter.nightTo
    property alias nightTemp: adapter.nightTemp          // kelvin

    // niri: keyboard, pointer, windows (NiriConf writes them out)
    property alias kbLayouts: adapter.kbLayouts          // xkb layouts, "us,ru"
    property alias kbSwitch: adapter.kbSwitch            // xkb option that switches them
    property alias kbCaps: adapter.kbCaps                // Caps Lock: "caps" · "ctrl" · "esc" · "off"
    property alias kbRepeatDelay: adapter.kbRepeatDelay
    property alias kbRepeatRate: adapter.kbRepeatRate
    property alias kbNumlock: adapter.kbNumlock
    property alias mouseSpeed: adapter.mouseSpeed        // −1..1
    property alias mouseAccel: adapter.mouseAccel        // "adaptive" · "flat"
    property alias mouseNatural: adapter.mouseNatural
    property alias tpTap: adapter.tpTap
    property alias tpNatural: adapter.tpNatural
    property alias tpSpeed: adapter.tpSpeed
    property alias tpScroll: adapter.tpScroll            // scroll-factor
    property alias tpClick: adapter.tpClick              // "areas" (bottom corners) · "fingers" (two-finger click)
    property alias tpDrag: adapter.tpDrag
    property alias tpMouseOff: adapter.tpMouseOff        // off while a mouse is plugged in
    property alias mouseScroll: adapter.mouseScroll
    property alias tpDwt: adapter.tpDwt                  // off while typing
    property alias focusFollows: adapter.focusFollows    // focus follows the mouse
    property alias warpMouse: adapter.warpMouse          // the pointer jumps to the focused window
    property alias cursorTheme: adapter.cursorTheme
    property alias cursorSize: adapter.cursorSize
    property alias cursorHide: adapter.cursorHide        // hidden while typing
    property alias gaps: adapter.gaps
    property alias columnWidth: adapter.columnWidth      // a new window's width, share of the screen
    property alias centerColumn: adapter.centerColumn    // "never" · "always" · "on-overflow"
    property alias focusRing: adapter.focusRing          // width in px; 0: none
    property alias presetWidths: adapter.presetWidths    // Mod+R steps: "thirds" · "halves" · "quarters"
    property alias noCsd: adapter.noCsd                  // ask apps to leave their title bars to niri (prefer-no-csd)
    property alias screenshotDir: adapter.screenshotDir
    property alias outputs: adapter.outputs              // {name: {mode, scale, vrr, transform}}
    property alias binds: adapter.binds                  // {action id: key or "" for none}, only the changed ones

    FileView {
        path: Quickshell.statePath("prefs.json")
        blockLoading: true
        printErrors: false
        watchChanges: false
        onAdapterUpdated: writeAdapter()
        PrefsData { id: adapter }
    }
}
