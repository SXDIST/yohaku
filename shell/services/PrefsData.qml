import Quickshell.Io

// Every setting with its default value. Prefs keeps one of these in prefs.json and a second, untouched one
// as `Prefs.defaults` (Settings' "back to default").
JsonAdapter {
    property real uiScale: 1
    property string motion: "full"
    property bool grain: true
    property bool clock24: true
    property bool clockSeconds: false
    property bool superTap: true             // Super alone opens the start panel (services/SuperTap)
    property string dateFormat: "short"

    property string barHeight: "default"
    property bool barTitle: true
    property string barWorkspaces: "numbers"
    property string barLayout: "several"
    property bool barTray: true
    property string trayTint: "bone"
    property string barText: "title"
    property string barViz: "small"
    property bool barEdge: false
    property bool barWeather: true
    property string weatherPlace: ""
    property string weatherUnits: "c"

    property bool dnd: false
    property int notifTimeout: 6
    property int notifMax: 4
    property bool notifCritical: true
    property string notifPos: "top-right"
    property bool osd: true
    property int osdMs: 1500

    property int lockAfter: 10
    property int screenOffAfter: 1
    property int suspendAfter: 0
    property bool lockTrack: true
    property bool powerConfirm: true
    property bool lockOnSleep: true
    property bool dimFirst: true

    property string webSearch: "duckduckgo"
    property string launcherSort: "used"
    property string terminal: "kitty"
    property string browser: ""
    property string files: ""

    // the clipboard's history (Super+V, services/Clip)
    property bool clipHistory: true          // keep what is copied
    property int clipKeep: 100               // entries besides the pinned ones
    property bool clipImages: true           // pictures too
    property bool clipPaste: true            // choosing one pastes it into the window (else it is only copied)

    property bool lyricsAlign: true
    property string playerTab: "lyrics"
    property int seekStep: 5
    property int barVizFps: 20

    property int volStep: 5
    property int volMax: 100

    property string wallSource: ""
    property string wallMode: "dots"
    property string wallPlace: "right"
    property real wallInk: 0.48
    property string wallInvert: "auto"
    property string wallFile: ""
    property int wallStamp: 0
    property string wallDir: ""

    property bool nightLight: false
    property string nightFrom: "21:00"
    property string nightTo: "07:00"
    property int nightTemp: 3400

    property string kbLayouts: "us,ru"
    property string kbSwitch: "grp:alt_shift_toggle"
    property string kbCaps: "caps"
    property int kbRepeatDelay: 600
    property int kbRepeatRate: 25
    property bool kbNumlock: false
    property real mouseSpeed: 0
    property string mouseAccel: "adaptive"
    property bool mouseNatural: false
    property real mouseScroll: 1
    property bool tpTap: true
    property bool tpNatural: true
    property real tpSpeed: 0
    property real tpScroll: 1
    property string tpClick: "areas"
    property bool tpDrag: true
    property bool tpMouseOff: false
    property bool tpDwt: true
    property bool focusFollows: true
    property bool warpMouse: false
    property string cursorTheme: "phinger-cursors-light"
    property int cursorSize: 24
    property bool cursorHide: true
    property int gaps: 16
    property real columnWidth: 0.33333
    property string centerColumn: "never"
    property int focusRing: 1
    property string presetWidths: "thirds"
    property bool noCsd: true
    property string screenshotDir: "~/Pictures/Screenshots"
    property var outputs: ({})            // {name: {mode, scale, transform, vrr, off, x, y, primary}}; empty: as niri picks
    property var binds: ({})

    property string barPosition: "top"
    property bool barVolume: true
    property bool barNetLost: true
    property bool barRec: true
    property bool barMic: true
    property bool barDisk: true
    property bool barUpdates: false
    property bool barBattery: true
    property bool barCpu: false
    property bool barGpu: false
    property bool barMem: false
    property string barMeter: "both"
    property bool barStorage: false         // the disk meter: space in use, the graph how busy it is

    // ── added for the full Settings (2026-11-30) ────────────────────────
    // keyboard
    property string kbVariants: ""           // xkb variants, one per layout: ",phonetic"
    property string kbCompose: ""            // the Compose key: "" · "ralt" · "rwin" · "menu" · "rctrl" · "caps" · "prsc"
    property bool kbSwapAltWin: false
    property string kbTrack: "global"        // the layout is "global" or remembered per "window"
    // mouse, touchpad, trackpoint, tablet, touch screen
    property bool mouseLeft: false
    property bool mouseMiddle: false         // left + right together click the middle button
    property bool tpOff: false
    property bool tpLeft: false
    property bool tpMiddle: false
    property string tpTapMap: "lrm"          // one, two, three fingers: "lrm" left-right-middle · "lmr"
    property string tpScrollMethod: "two-finger"   // "two-finger" · "edge"
    property string tpAccel: "adaptive"
    property bool tpDragLock: false
    property real tkSpeed: 0
    property bool tkNatural: false
    property string tabletOutput: ""         // "" every screen, or one output's name
    property bool tabletLeft: false
    property string touchOutput: ""
    property int cursorIdleHide: 0           // ms without moving before the pointer hides; 0 never
    // windows
    property string frameKind: "ring"        // "ring" (over the window) · "border" (takes room)
    property bool frameInactive: false       // a faint frame around the other windows too
    property bool shadows: false
    property int corners: 0                  // px
    property int strutsH: 0                  // px kept free at the left and right
    property int strutsV: 0                  // at the top and bottom
    property bool centerSingle: false        // a window alone on a workspace sits in the middle
    property string columnDisplay: "normal"  // "normal" · "tabbed": a new column shows its windows as tabs
    property real inactiveOpacity: 1
    property string inactiveDots: "off"      // dots over windows without focus (dots/WindowDots): "off" · "edges" · "even"
    property string inactiveDotsTone: "matrix" // "matrix" (the window as dots of itself) · "bone" · "dark"
    property real inactiveDotsAmount: 0.66   // matrix: how dim; bone, dark: share of the cells with a dot
    property real overviewZoom: 0.5
    property string hotCorner: "top-left"    // "top-left" · "top-right" · "bottom-left" · "bottom-right" · "off"
    property bool backForth: false           // Mod 2 on workspace 2 goes back to the one before
    property bool emptyAbove: false          // an empty workspace above the first one too
    property bool primaryPaste: true         // select to copy, middle-click to paste
    property bool xwayland: true             // X11 apps through xwayland-satellite
    property var rules: []                   // [{app, title, float, max, full, width, ws, output, opacity, noShare}]
    property var workspaces: []              // [{name, output}]
    property real motionSpeed: 1             // niri's animations: 2 = twice as slow
    // screenshots (shell/capture)
    property bool shotPointer: false         // the pointer in the shot (P switches it in the overlay)
    property bool shotDisk: true             // kept in the screenshots folder
    property bool shotCopy: true             // put on the clipboard
    property string shotFormat: "png"        // "png" · "jpg"
    property bool shotCard: true             // the shot's thumbnail in the corner a few seconds
    property bool shotRead: true             // the words on the frozen screen are read at once (Text mode)
    property string shotTranslate: ""        // translate into: "" = the system's language
    // screen recording (Super Shift R)
    property string recordDir: "~/Videos"
    property string recAudio: "none"         // "none" · "system" (what you hear) · "mic" · "both"
    property int recFps: 60
    property string recCodec: "auto"         // "auto" (the GPU's encoder) · "cpu" (x264)
    // power
    property string powerKey: "sleep"        // what the power button does: "sleep" (niri) · "system" (logind)
    property bool lidLock: true
    property int lockAfterBat: -1            // on battery; −1: the same as on mains
    property int screenOffBat: -2            // −2: the same as on mains
    property int suspendAfterBat: -1
    property int batLow: 15                  // % that turns the battery red and warns once
    property int batCritical: 5
    property string batAction: "suspend"     // at critical: "suspend" · "hibernate" · "poweroff" · "nothing"
    // lock screen
    property bool lockDate: true
    property string lockNotifs: "count"      // "off" · "count" · "full"
    property int lockGrace: 0                // s after locking when any key unlocks; 0 never
    property bool lockUser: true             // the user's name and picture above the field
    property bool lockFinger: false          // fingerprint too (fprintd)
    property real lockDim: 0.45              // how dark the wallpaper is behind the clock
    // notifications
    property string notifScreen: ""          // "" the focused one, or an output's name
    property string notifSound: ""           // a sound theme event ("message-new-instant"), "" none
    property int notifHistory: 100
    property var notifApps: ({})             // {app name: "mute" (straight to the list) · "off" (dropped)}
    // fonts and text; "" is Yohaku's own (Inter, Literata, JetBrains Mono)
    property string fontUi: ""
    property string fontDisplay: ""
    property string fontMono: ""
    property string appFont: ""
    property string appMono: ""
    property string appDoc: ""
    property real appFontSize: 10.5
    property real appTextScale: 1
    property string fontAa: "grayscale"      // "grayscale" · "rgba" · "none"
    property string fontHint: "slight"       // "none" · "slight" · "medium" · "full"
    property string iconTheme: "Yohaku"
    property bool themeApps: true            // GTK and Qt apps in the Yohaku look
    // accessibility
    property bool highContrast: false        // stronger secondary text and hairlines
    property bool barScreensAll: true        // the bar on every screen, or only on the main one
    // apps
    property var autostart: []               // [{cmd, name}] started with the session (niri spawn-at-startup)
    property bool xdgAutostart: false        // also ~/.config/autostart (the freedesktop entries)
    // dictation (Voxtype; its own settings stay in its config.toml)
    property bool dictCard: true             // the card while it listens and writes
    property string dictPlace: "bottom"      // "bottom" (above the edge, where the OSD is) · "top" (under the bar)
    property bool barDictation: true         // the bar: a mark and the time while it listens
    property string dictLive: "off"          // words in the card as you speak: "off" · "ru" · "en" (the draft's language)
    property bool dictMuffle: false          // music behind a wall while it listens (Voxtype's own pause off then)
    // games (Settings → Games, services/Games): their windows (NiriConf), the shell while one plays, and how
    // Steam games start (games.json, read by scripts/yohaku-game)
    property bool gameFullscreen: true       // game windows open full screen
    property string gameOutput: ""           // on this screen; "" where they start
    property string gameWorkspace: ""        // on this named workspace; "" where they start
    property bool gameVrr: true              // adaptive sync while a game is on screen (screens set to "When asked")
    property string gameMatch: ""            // more app ids that are games, a regular expression (Lutris, Heroic…)
    property bool gameQuiet: true            // notification cards wait in the list while a game has focus
    property bool gameNoSuper: true          // Super alone does nothing while a game has focus
    property bool gameAwake: true            // nothing locks or sleeps while a game is open (a gamepad is no input to niri)
    property bool gamePerf: true             // power-profiles-daemon holds "performance" while a game is open
    property bool gameCalm: true             // the bar's visualizer rests while a game has focus
    property bool gameTear: false            // angel-niri: a full-screen game may tear, for less lag
    property int gameBgFps: 0                // angel-niri: the other screens draw at most this often; 0 as usual
    property bool gameWrap: false            // Steam games start through `yohaku game` (each game's launch options)
    property bool gameMode: true             // GameMode (gamemoderun)
    property bool gameMango: false           // the MangoHud overlay
    property int gameFps: 0                  // a frame limit (DXVK, vkd3d; gamescope's own); 0 none
    property bool gameWayland: false         // Proton's own Wayland driver (GE-Proton, proton-cachyos)
    property bool gameDlss: false            // the newest DLSS files (NGX updater; GE-Proton's and proton-cachyos' own swap)
    property string gameDlssPreset: ""       // NVIDIA's driver picks this DLSS model: "" the game's, "latest", "k", "m", "l", "j", "e"
    property string gameDlssMode: ""         // DLSS quality forced: "" the game's · "dlaa" · "quality" · "balanced" · "performance" · "ultra" · "custom"
    property int gameDlssScale: 67           // "custom": the share of the screen DLSS renders at, 33-100 %
    property int gameDlssFg: 0               // DLSS frame generation forced to 2, 3 or 4 frames per rendered one; 0 the game's
    property bool gameDlssHud: false         // DLSS's own corner note: which version and model run
    property bool gameSmooth: false          // NVIDIA Smooth Motion: the driver adds a frame between each two (RTX 40 and newer)
    property bool gameShaderCache: true      // NVIDIA's shader cache may grow to 12 GB and is never trimmed (less stutter)
    property bool gamePrime: true            // a laptop with two graphics cards: games on the NVIDIA one
    property string gameMangoShow: "compact" // the overlay shows: "fps" · "compact" · "full" · "own" (your MangoHud.conf)
    property string gameMangoPos: "tl"       // its corner: "tl" · "tr" · "bl" · "br" · "tc"
    property string gameMangoSize: "m"       // its text: "s" · "m" · "l"
    property bool gameMangoHidden: false     // it starts hidden (Right Shift F12 shows it)
    property bool gameFsr: false             // FSR 4 swapped in (GE-Proton, proton-cachyos; AMD)
    property bool gameScope: false           // in gamescope
    property real gameScopeScale: 1          // gamescope renders at this share of the screen and upscales
    property string gameScopeFilter: "fsr"   // "fsr" · "nis" · "linear" · "pixel"
    property string gameEnv: ""              // more variables for every game: "DXVK_HUD=fps PROTON_LOG=1"
    property var games: ({})                 // per Steam app id: {window, gamemode, mangohud, fps, wayland, dlss, fsr, scope, env, args}; missing: as every game
    property var gameOwn: ({})               // games added by hand: {id: {name, exe, runner "proton"|"wine"|"native", proton, icon, appId}}
    property var gamePending: ({})           // Proton choices waiting for Steam to close: {"0" (every game) or app id: name, "" Steam's own}
}
