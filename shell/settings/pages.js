.pragma library
.import "../services/binds.js" as B
// The Settings window's pages. A page is groups of rows; a row edits one key of Prefs (services/Prefs.qml),
// or is a component of its own ({t: "custom", src}). Search reads the same list, so every row is findable
// by its title, its description and its `kw` words.
//
// Row kinds: switch · seg {opts: [[value, text]]} · choice {opts} (a longer list, opens below the row) ·
// slider {min, max, step, fmt(v)} · text {placeholder} · time · note · custom {src, kw} ·
// custom {src, live: true}: a row of its own that also works in search results ·
// custom {src, preview: true, weight}: a picture of what the rows around it do (not found by search;
// `weight` is its height in rows, for splitting the page into columns) ·
// bind {id}: a shortcut from services/binds.js, recorded by clicking it ·
// button {btns: [[label, fn(Run, Probe, Prefs)]]}: a row of buttons, the last one the main one.
// when(P, S): shown only while true (P = Prefs, S = Probe: the hardware, the installed tools); also on a
// group (a touchpad's group only with a touchpad) and on a page. opts may be a function (P, S) => [[v, t]]
// for lists that come from the system (fonts, time zones). A row without a key brings get(D, S) and
// set(v, Run, S) instead: the system's own state (the time zone, a VPN).

const pct = v => Math.round(v * 100) + "%";
const sign = v => (v > 0 ? "+" : "") + v.toFixed(2);
const own = (name, list) => [["", name + " (Yohaku)"]].concat(list);

const PAGES = [
// ═══ Look ════════════════════════════════════════════════════════════════════════════════════════════
{ id: "appearance", group: "Look", icon: "palette", title: "Appearance", sub: "Size and motion. The colours stay bone on black.",
  groups: [
    { title: "Interface", rows: [
        { t: "seg", key: "uiScale", title: "Size", sub: "Everything the shell draws: bar, panels, text",
          opts: [[0.9, "90%"], [1, "100%"], [1.1, "110%"], [1.25, "125%"], [1.5, "150%"], [1.75, "175%"], [2, "200%"]] },
        { t: "seg", key: "motion", title: "Motion", sub: "The shell's animations and niri's windows",
          opts: [["full", "Full"], ["reduced", "Reduced"], ["off", "Off"]] },
        { t: "slider", key: "motionSpeed", title: "Duration", sub: "Of every animation; longer is calmer", min: 0.5, max: 2.5, step: 0.1, fmt: v => v.toFixed(1) + "×",
          when: P => P.motion !== "off", kw: "slowdown speed duration" },
        { t: "switch", key: "grain", title: "Film grain", sub: "A faint texture on panels and the bar" },
    ] },
    { title: "Other apps", rows: [
        { t: "switch", key: "themeApps", title: "Yohaku look in apps", sub: "GTK and Qt apps drawn bone on black, square; off: their plain dark theme. For apps opened from now on", kw: "gtk qt theme kvantum libadwaita" },
        { t: "choice", key: "iconTheme", title: "Icons", sub: "In file managers and apps; the shell keeps its own line icons",
          opts: (P, S) => { S.need("iconThemes"); const l = S.iconThemes.filter(t => t[0] !== "Yohaku"); return [["Yohaku", "Yohaku (line, bone)"]].concat(l); }, kw: "icon theme papirus adwaita" },
        { t: "switch", key: "noCsd", title: "Apps without title bars", sub: "Asks apps to leave out their own title bar and shadow; most listen", kw: "csd decorations prefer-no-csd" },
    ] },
  ] },
{ id: "fonts", group: "Look", icon: "type", title: "Fonts", sub: "The shell's three faces, and the ones other apps use. Text everywhere is drawn the same way.",
  groups: [
    { title: "Shell", rows: [
        { t: "custom", src: "FontPreview.qml", preview: true, weight: 3 },
        { t: "choice", key: "fontUi", title: "Interface", sub: "Bar, panels, this window", opts: (P, S) => { S.need("fonts"); return own("Inter", S.fonts); } },
        { t: "choice", key: "fontDisplay", title: "Titles and the clock", opts: (P, S) => { S.need("fonts"); return own("Literata", S.fonts); } },
        { t: "choice", key: "fontMono", title: "Numbers", sub: "Times, percentages, sizes: a face whose digits line up", opts: (P, S) => { S.need("monoFonts"); return own("JetBrains Mono", S.monoFonts); } },
    ] },
    { title: "Apps", rows: [
        { t: "choice", key: "appFont", title: "Interface", opts: (P, S) => { S.need("fonts"); return own("Inter", S.fonts); }, kw: "gtk qt system font" },
        { t: "choice", key: "appDoc", title: "Documents", sub: "Serif text in readers and editors", opts: (P, S) => { S.need("fonts"); return own("Literata", S.fonts); } },
        { t: "choice", key: "appMono", title: "Monospace", sub: "Terminals and code", opts: (P, S) => { S.need("monoFonts"); return own("JetBrains Mono", S.monoFonts); } },
        { t: "seg", key: "appFontSize", title: "Size", opts: [[9, "9"], [10, "10"], [10.5, "10.5"], [11, "11"], [12, "12"], [13, "13"]] },
        { t: "slider", key: "appTextScale", title: "Text scale", sub: "Apps only, not the shell", min: 0.8, max: 2, step: 0.05, fmt: v => Math.round(v * 100) + "%", kw: "dpi zoom larger" },
        { t: "note", title: "Apps take the change when they open next." },
    ] },
    { title: "Rendering", rows: [
        { t: "seg", key: "fontAa", title: "Smoothing", sub: "Subpixel is sharper on most flat screens, with faint colour at the edges", opts: [["grayscale", "Grayscale"], ["rgba", "Subpixel"], ["none", "None"]], kw: "antialiasing" },
        { t: "seg", key: "fontHint", title: "Hinting", sub: "Fits letters to the pixel grid: sharper, a little less true to the face", opts: [["none", "None"], ["slight", "Slight"], ["medium", "Medium"], ["full", "Full"]] },
    ] },
  ] },
{ id: "wallpaper", group: "Look", icon: "image", title: "Wallpaper", sub: "Any picture, drawn the Yohaku way: dots or letters in bone, or as it is.",
  groups: [ { title: "", rows: [ { t: "custom", src: "WallpaperPage.qml", kw: "wallpaper background picture image dots ascii photo ink invert placement" } ] } ] },
{ id: "bar", group: "Look", icon: "panel-top", title: "Bar", sub: "What the bar shows, and when. Quiet by default: things appear only while they matter.",
  top: "BarPreview.qml",
  groups: [
    { title: "Layout", rows: [
        { t: "seg", key: "barPosition", title: "Position", sub: "Panels open from the bar, on either edge", opts: [["top", "Top"], ["bottom", "Bottom"]] },
        { t: "seg", key: "barHeight", title: "Height", opts: [["compact", "Compact"], ["default", "Default"], ["roomy", "Roomy"]] },
        { t: "seg", key: "barScreensAll", title: "Screens", sub: "The main one is set in Displays", opts: [[true, "Every screen"], [false, "Main only"]], kw: "monitor multi" },
        { t: "switch", key: "barTitle", title: "Window title", sub: "Title of the focused window, after the workspaces" },
        { t: "seg", key: "barWorkspaces", title: "Workspaces", sub: "Empty ones fade; urgent ones turn the signal colour", opts: [["numbers", "Numbers"], ["dots", "Dots"]] },
    ] },
    { title: "Clock", rows: [
        { t: "custom", src: "ClockPreview.qml", preview: true, weight: 1 },
        { t: "switch", key: "clock24", title: "24-hour time" },
        { t: "switch", key: "clockSeconds", title: "Seconds", sub: "The bar wakes every second while shown" },
        { t: "seg", key: "dateFormat", title: "Date", opts: [["short", "Short"], ["long", "Long"], ["numeric", "29.11"], ["none", "None"]] },
        { t: "note", title: "Click the clock for the calendar and the weather." },
    ] },
    { title: "Weather", rows: [
        { t: "switch", key: "barWeather", title: "Weather", sub: "After the clock: the sky and the temperature", kw: "forecast temperature" },
        { t: "text", key: "weatherPlace", title: "City", sub: "Empty: guessed from this computer's address", placeholder: "Automatic", kw: "location place town weather" },
        { t: "seg", key: "weatherUnits", title: "Units", opts: [["c", "°C, m/s"], ["f", "°F, mph"]], kw: "celsius fahrenheit metric imperial" },
        { t: "note", title: "From Open-Meteo, every 30 minutes while shown; only the place is sent. With no city set, GeoJS sees this computer\'s address to find it." },
    ] },
    { title: "Music", rows: [
        { t: "seg", key: "barText", title: "Text", sub: "Lyrics fall back to the title when a track has none", opts: [["title", "Title"], ["lyrics", "Lyrics"], ["none", "None"]] },
        { t: "seg", key: "barViz", title: "Visualizer", opts: [["small", "Small"], ["wide", "Wide"], ["off", "Off"]] },
        { t: "switch", key: "barEdge", title: "Bar edge", sub: "The bar's hairline becomes the spectrum" },
        { t: "note", title: "Shown only while something plays. Right-click the track in the bar for the same switches." },
    ] },
    { title: "When it matters", rows: [
        { t: "switch", key: "barNetLost", title: "Network lost", sub: "Appears offline, in the signal colour", kw: "offline internet connection" },
        { t: "switch", key: "barRec", title: "Recording", sub: "Screen being recorded or shared, with elapsed time", kw: "rec screencast share obs" },
        { t: "switch", key: "barMic", title: "Microphone in use", sub: "Which app is listening", kw: "mic privacy" },
        { t: "switch", key: "barDisk", title: "Low disk space", sub: "Under 10% free on any local disk", kw: "storage full" },
        { t: "switch", key: "barUpdates", title: "Updates", sub: "System packages and Flatpak, once a day; a click updates in a terminal", kw: "pacman apt dnf flatpak upgrade" },
        { t: "switch", key: "barBattery", title: "Battery", sub: "Charge, in the signal colour when low", kw: "power charge",
          off: (P, A) => A.hasBattery ? "" : "No battery on this machine" },
    ] },
    { title: "Always", rows: [
        { t: "switch", key: "barTray", title: "Tray", sub: "App icons, drawn in one ink" },
        { t: "seg", key: "trayTint", title: "Tray icons", sub: "Drawn in bone, or in the apps' own colours", opts: [["bone", "Bone"], ["original", "Own colours"]], kw: "tray color colour tint monochrome" },
        { t: "seg", key: "barLayout", title: "Keyboard layout", opts: [["always", "Always"], ["several", "If several"], ["never", "Never"]] },
        { t: "switch", key: "barVolume", title: "Volume", sub: "Muted shows either way" },
    ] },
  ] },
{ id: "lockscreen", group: "Look", icon: "lock", title: "Lock screen", sub: "What the locked screen shows, and how to get back in.",
  groups: [
    { title: "Shows", rows: [
        { t: "switch", key: "lockDate", title: "Date", sub: "Under the clock" },
        { t: "switch", key: "lockTrack", title: "Playing track", sub: "Title and artist" },
        { t: "seg", key: "lockNotifs", title: "Notifications", sub: "Full shows who wrote and the subject, to anyone at the screen", opts: [["off", "Off"], ["count", "How many"], ["full", "Full"]], kw: "privacy" },
        { t: "switch", key: "lockUser", title: "Name and picture", sub: "The picture is set in Account" },
        { t: "slider", key: "lockDim", title: "Darken", sub: "The wallpaper behind", min: 0, max: 0.9, step: 0.05, fmt: pct },
    ] },
    { title: "Getting back in", rows: [
        { t: "seg", key: "lockGrace", title: "No password just after", sub: "When it locked by itself: any key within this time lets you back in", opts: [[0, "Never"], [5, "5 s"], [15, "15 s"], [30, "30 s"], [60, "1 min"]], kw: "grace delay" },
        { t: "switch", key: "lockFinger", title: "Fingerprint", sub: "Beside the password; needs fprintd and an enrolled finger", when: (P, S) => !!S.has["fprintd-list"] || S.fake, kw: "fprint biometric" },
        { t: "button", title: "Enroll a finger", btns: () => [["Enroll", R => R.inTerminal(["sh", "-c", "fprintd-enroll; printf '\\nPress Enter to close. '; read _"])]],
          when: (P, S) => P.data.lockFinger && (!!S.has["fprintd-list"] || S.fake) },
        { t: "switch", key: "lockOnSleep", title: "Lock before sleep", sub: "Waking up asks for the password", kw: "suspend password" },
    ] },
  ] },
{ id: "notifications", group: "Look", icon: "bell", title: "Notifications", sub: "Cards in a corner of the screen; everything stays in the control centre's list.",
  groups: [
    { title: "Cards", rows: [
        { t: "custom", src: "NotifPreview.qml", preview: true, weight: 5 },
        { t: "switch", key: "dnd", title: "Do not disturb", sub: "Cards wait in the list; the bell shows a dot", kw: "dnd quiet silence" },
        { t: "switch", key: "notifCritical", title: "Urgent ones come through", sub: "Critical notifications show even under Do not disturb" },
        { t: "seg", key: "notifTimeout", title: "Stay on screen", opts: [[4, "4 s"], [6, "6 s"], [10, "10 s"], [0, "Until closed"]] },
        { t: "seg", key: "notifMax", title: "At once", sub: "More wait in the list", opts: [[2, "2"], [3, "3"], [4, "4"], [6, "6"]] },
        { t: "choice", key: "notifPos", title: "Corner", sub: "Or click a corner of the picture", opts: [["top-right", "Top right"], ["top-left", "Top left"], ["bottom-right", "Bottom right"], ["bottom-left", "Bottom left"]], kw: "position place where" },
        { t: "choice", key: "notifScreen", title: "Screen", opts: (P, S) => { S.readOutputs(); return [["", "The focused one"]].concat(S.outputOpts); }, kw: "monitor output" },
        { t: "choice", key: "notifSound", title: "Sound", opts: (P, S) => { S.need("sounds"); return [["", "None"]].concat(S.sounds); }, kw: "chime ding audio",
          when: (P, S) => !!S.has["pw-play"] || !!S.has["canberra-gtk-play"] },
        { t: "custom", src: "NotifActions.qml", live: true, kw: "test send clear history" },
    ] },
    { title: "History", rows: [
        { t: "seg", key: "notifHistory", title: "Keep in the list", sub: "The oldest go first", opts: [[20, "20"], [50, "50"], [100, "100"], [250, "250"]] },
    ] },
    { title: "Per app", rows: [ { t: "custom", src: "NotifApps.qml", kw: "app mute block quiet rule" } ] },
    { title: "On-screen display", rows: [
        { t: "switch", key: "osd", title: "Show changes", sub: "Volume, output, microphone, layout and Do not disturb", kw: "osd popup volume" },
        { t: "seg", key: "osdMs", title: "For", opts: [[1000, "1 s"], [1500, "1.5 s"], [2500, "2.5 s"]], when: P => P.osd },
    ] },
  ] },

// ═══ Devices ═════════════════════════════════════════════════════════════════════════════════════════
{ id: "displays", group: "Devices", icon: "monitor", title: "Displays", sub: "Where the screens stand, their resolution, refresh rate, scale and brightness; a warmer screen at night.",
  groups: [
    { title: "", rows: [ { t: "custom", src: "DisplaysPage.qml", embed: true, kw: "monitor resolution refresh rate hz scale rotation vrr output arrangement position brightness mirror primary main" } ] },
    { title: "Night light", rows: [
        { t: "switch", key: "nightLight", title: "Night light", sub: "Warmer colours on a schedule", kw: "warm blue light wlsunset" },
        { t: "custom", src: "NightPreview.qml", preview: true, weight: 2, when: P => P.nightLight },
        { t: "time", key: "nightFrom", title: "From", when: P => P.nightLight },
        { t: "time", key: "nightTo", title: "Until", when: P => P.nightLight },
        { t: "slider", key: "nightTemp", title: "Warmth", min: 2500, max: 5500, step: 100, invert: true, fmt: v => v + " K", when: P => P.nightLight },
    ] },
  ] },
{ id: "sound", group: "Devices", icon: "volume-2", title: "Sound", sub: "Where sound goes, where it comes from, and each app's level.",
  groups: [
    { title: "", rows: [ { t: "custom", src: "../control/SoundPage.qml", embed: true, kw: "output input speakers headphones microphone volume apps" } ] },
    { title: "Keys", rows: [
        { t: "seg", key: "volStep", title: "Volume step", sub: "Volume keys and scrolling over the bar", opts: [[2, "2%"], [5, "5%"], [10, "10%"]] },
        { t: "seg", key: "volMax", title: "Keys go up to", opts: [[100, "100%"], [150, "150%"]] },
    ] },
  ] },
{ id: "keyboard", group: "Devices", icon: "keyboard", title: "Keyboard", sub: "Layouts and how they switch, special keys, and how keys repeat.",
  groups: [
    { title: "Layouts", rows: [
        { t: "custom", src: "LayoutsRow.qml", kw: "language layout xkb input source variant" },
        { t: "choice", key: "kbSwitch", title: "Switch with", opts: [["grp:alt_shift_toggle", "Alt + Shift"], ["grp:ctrl_shift_toggle", "Ctrl + Shift"], ["grp:win_space_toggle", "Super + Space"], ["grp:caps_toggle", "Caps Lock"], ["grp:alt_caps_toggle", "Alt + Caps Lock"], ["grp:alt_space_toggle", "Alt + Space"], ["grp:rctrl_toggle", "Right Ctrl"], ["grp:ralt_toggle", "Right Alt"], ["", "Nothing"]] },
        { t: "seg", key: "kbTrack", title: "Remember", sub: "One layout for everything, or each window keeps its own", opts: [["global", "Everywhere"], ["window", "Per window"]], kw: "track layout per app" },
    ] },
    { title: "Special keys", rows: [
        { t: "choice", key: "kbCaps", title: "Caps Lock", opts: [["caps", "Caps Lock"], ["ctrl", "Another Ctrl"], ["esc", "Escape"], ["off", "Nothing"]] },
        { t: "choice", key: "kbCompose", title: "Compose key", sub: "Then two keys make one letter: ' e is é, o c is ©", opts: [["", "None"], ["ralt", "Right Alt"], ["rwin", "Right Super"], ["menu", "Menu"], ["rctrl", "Right Ctrl"], ["caps", "Caps Lock"], ["prsc", "Print Screen"]], kw: "accent dead key" },
        { t: "switch", key: "kbSwapAltWin", title: "Swap Alt and Super", sub: "For a Mac keyboard" },
        { t: "switch", key: "kbNumlock", title: "Num Lock on at start" },
    ] },
    { title: "Repeat", rows: [
        { t: "slider", key: "kbRepeatDelay", title: "Repeat after", min: 150, max: 1000, step: 25, fmt: v => v + " ms" },
        { t: "slider", key: "kbRepeatRate", title: "Repeat speed", min: 5, max: 60, step: 1, fmt: v => v + " / s" },
        { t: "custom", src: "RepeatTry.qml", preview: true, weight: 1 },
    ] },
  ] },
{ id: "pointer", group: "Devices", icon: "mouse-pointer-2", title: "Mouse & touchpad", sub: "Speed, scrolling, buttons, and where focus goes.",
  groups: [
    { title: "Mouse", rows: [
        { t: "slider", key: "mouseSpeed", title: "Speed", min: -1, max: 1, step: 0.05, fmt: sign },
        { t: "seg", key: "mouseAccel", title: "Acceleration", sub: "Flat: the same hand movement always goes the same distance", opts: [["adaptive", "Adaptive"], ["flat", "Flat"]] },
        { t: "switch", key: "mouseNatural", title: "Natural scrolling", sub: "Content follows the wheel" },
        { t: "slider", key: "mouseScroll", title: "Scroll speed", min: 0.25, max: 3, step: 0.05, fmt: v => v.toFixed(2) + "×", kw: "wheel" },
        { t: "switch", key: "mouseLeft", title: "Left-handed", sub: "The buttons swap" },
        { t: "switch", key: "mouseMiddle", title: "Middle click with two buttons", sub: "Left and right together", kw: "emulation" },
    ] },
    { title: "Touchpad", when: (P, S) => S.dev.touchpad, rows: [
        { t: "switch", key: "tpOff", not: true, title: "Touchpad", sub: "Off: only a mouse moves the pointer" },
        { t: "switch", key: "tpTap", title: "Tap to click" },
        { t: "seg", key: "tpTapMap", title: "Two and three fingers", sub: "What a tap with them clicks", opts: [["lrm", "Right · middle"], ["lmr", "Middle · right"]], when: P => P.tpTap, kw: "tap button map" },
        { t: "switch", key: "tpDrag", title: "Tap and drag", sub: "Tap, then slide the finger to drag", when: P => P.tpTap },
        { t: "switch", key: "tpDragLock", title: "Drag lock", sub: "Lifting the finger mid-drag does not drop it", when: P => P.tpTap && P.tpDrag },
        { t: "seg", key: "tpClick", title: "Right click", opts: [["areas", "Corner"], ["fingers", "Two fingers"]], kw: "click method clickfinger button areas" },
        { t: "switch", key: "tpNatural", title: "Natural scrolling" },
        { t: "seg", key: "tpScrollMethod", title: "Scroll with", opts: [["two-finger", "Two fingers"], ["edge", "The edge"]] },
        { t: "slider", key: "tpSpeed", title: "Speed", min: -1, max: 1, step: 0.05, fmt: sign },
        { t: "seg", key: "tpAccel", title: "Acceleration", opts: [["adaptive", "Adaptive"], ["flat", "Flat"]] },
        { t: "slider", key: "tpScroll", title: "Scroll speed", min: 0.25, max: 3, step: 0.05, fmt: v => v.toFixed(2) + "×", kw: "two finger" },
        { t: "switch", key: "tpDwt", title: "Off while typing" },
        { t: "switch", key: "tpMouseOff", title: "Off while a mouse is in", sub: "Comes back when the mouse is unplugged", kw: "disable external" },
        { t: "switch", key: "tpLeft", title: "Left-handed" },
        { t: "switch", key: "tpMiddle", title: "Middle click with two buttons" },
    ] },
    { title: "Trackpoint", when: (P, S) => S.dev.trackpoint, rows: [
        { t: "slider", key: "tkSpeed", title: "Speed", min: -1, max: 1, step: 0.05, fmt: sign },
        { t: "switch", key: "tkNatural", title: "Natural scrolling" },
    ] },
    { title: "Pointer", rows: [
        { t: "switch", key: "focusFollows", title: "Focus follows the mouse", sub: "A window takes the keyboard when the pointer enters it" },
        { t: "switch", key: "warpMouse", title: "Pointer jumps to focus", sub: "When focus moves by keyboard" },
        { t: "custom", src: "CursorRow.qml", live: true, kw: "cursor theme" },
        { t: "seg", key: "cursorSize", title: "Cursor size", opts: [[24, "24"], [32, "32"], [48, "48"], [64, "64"]] },
        { t: "switch", key: "cursorHide", title: "Hide while typing" },
        { t: "seg", key: "cursorIdleHide", title: "Hide when still", opts: [[0, "Never"], [3000, "3 s"], [5000, "5 s"], [10000, "10 s"]], kw: "inactive" },
    ] },
  ] },
{ id: "tablet", group: "Devices", icon: "pen-tool", title: "Tablet & touch", sub: "Which screen a drawing tablet or a touch screen reaches.",
  when: (P, S) => S.dev.tablet || S.dev.touch,
  groups: [
    { title: "Drawing tablet", when: (P, S) => S.dev.tablet, rows: [
        { t: "choice", key: "tabletOutput", title: "Screen", sub: "The tablet's area maps to this screen", opts: (P, S) => { S.readOutputs(); return [["", "All of them"]].concat(S.outputOpts); }, kw: "wacom pen stylus map" },
        { t: "switch", key: "tabletLeft", title: "Left-handed", sub: "The tablet turned around" },
    ] },
    { title: "Touch screen", when: (P, S) => S.dev.touch, rows: [
        { t: "choice", key: "touchOutput", title: "Screen", sub: "Which screen the touches belong to", opts: (P, S) => { S.readOutputs(); return [["", "Its own"]].concat(S.outputOpts); }, kw: "touchscreen map" },
    ] },
  ] },
{ id: "network", group: "Devices", icon: "wifi", title: "Network", sub: "Wi-Fi and wired connections, VPN, airplane mode and sharing.",
  groups: [ { title: "", rows: [
      { t: "custom", src: "../control/NetworkPage.qml", embed: true, kw: "wifi wi-fi wired ethernet internet" },
      { t: "custom", src: "NetExtras.qml", kw: "vpn wireguard airplane flight hotspot hidden dns proxy static ip" } ] } ] },
{ id: "bluetooth", group: "Devices", icon: "bluetooth", title: "Bluetooth", sub: "Headphones, keyboards and the rest.",
  groups: [ { title: "", rows: [
      { t: "custom", src: "../control/BluetoothPage.qml", embed: true, kw: "pair devices headphones" },
      { t: "custom", src: "BtExtras.qml", kw: "name alias discoverable visible trusted" } ] } ] },
{ id: "power", group: "Devices", icon: "power", title: "Power", sub: "When the screen locks and sleeps, the battery, and the power button. Video and games that ask to stay awake are respected.",
  groups: [
    { title: "When idle", rows: [
        { t: "custom", src: "IdlePreview.qml", preview: true, weight: 2 },
        { t: "seg", key: "lockAfter", title: "Lock after", opts: [[0, "Never"], [5, "5 min"], [10, "10 min"], [15, "15 min"], [30, "30 min"]], kw: "idle timeout" },
        { t: "seg", key: "screenOffAfter", title: "Screen off", sub: "After it locks", opts: [[-1, "Never"], [0, "At once"], [1, "1 min"], [5, "5 min"]], when: P => P.lockAfter > 0, kw: "dpms monitor blank" },
        { t: "seg", key: "suspendAfter", title: "Sleep after", sub: "Idle this long, the computer suspends", opts: [[0, "Never"], [30, "30 min"], [60, "1 h"], [120, "2 h"]], kw: "suspend" },
        { t: "switch", key: "dimFirst", title: "Dim first", sub: "The screens darken 20 s before the lock; touch anything to stop it", when: P => P.lockAfter > 0, kw: "fade dark" },
        { t: "switch", title: "Stay awake now", sub: "Until you turn it off or log out: nothing locks or sleeps by itself", get: (D, S) => S.ui.awake, set: (v, R, S) => S.ui.awake = v, kw: "caffeine inhibit presentation" },
    ] },
    { title: "On battery", when: (P, S) => S.battery, rows: [
        { t: "seg", key: "lockAfterBat", title: "Lock after", opts: [[-1, "As plugged in"], [2, "2 min"], [5, "5 min"], [10, "10 min"]] },
        { t: "seg", key: "screenOffBat", title: "Screen off", opts: [[-2, "As plugged in"], [0, "At once"], [1, "1 min"]] },
        { t: "seg", key: "suspendAfterBat", title: "Sleep after", opts: [[-1, "As plugged in"], [0, "Never"], [10, "10 min"], [20, "20 min"], [30, "30 min"]] },
    ] },
    { title: "Battery", when: (P, S) => S.battery, rows: [
        { t: "seg", key: "batLow", title: "Low at", sub: "A warning, and the bar's battery turns the signal colour", opts: [[10, "10%"], [15, "15%"], [20, "20%"], [30, "30%"]] },
        { t: "seg", key: "batCritical", title: "Critical at", opts: [[3, "3%"], [5, "5%"], [8, "8%"], [10, "10%"]] },
        { t: "choice", key: "batAction", title: "Then", sub: "A minute after the critical warning, still unplugged", opts: [["suspend", "Sleep"], ["hibernate", "Hibernate"], ["poweroff", "Shut down"], ["nothing", "Nothing"]] },
        { t: "custom", src: "ChargeLimit.qml", live: true, kw: "charge limit threshold health 80" },
    ] },
    { title: "Power", rows: [
        { t: "custom", src: "PowerRow.qml", live: true, kw: "power profile performance balanced saver fan" },
        { t: "seg", key: "powerKey", title: "Power button", sub: "Sleep, or whatever the system is set to (usually shut down)", opts: [["sleep", "Sleep"], ["system", "System decides"]], kw: "power key logind" },
        { t: "switch", key: "lidLock", title: "Lock when the lid closes", when: (P, S) => S.dev.lid, kw: "laptop" },
        { t: "switch", key: "powerConfirm", title: "Ask twice", sub: "Restart, shut down and log out need a second click", kw: "confirm reboot shutdown" },
    ] },
  ] },

// ═══ Windows ═════════════════════════════════════════════════════════════════════════════════════════
{ id: "windows", group: "Windows", icon: "columns-3", title: "Windows", sub: "How niri lays windows out in columns, and how they look.",
  groups: [
    { title: "Layout", rows: [
        { t: "custom", src: "WindowsPreview.qml", preview: true, weight: 5 },
        { t: "slider", key: "gaps", title: "Gaps", min: 0, max: 48, step: 2, fmt: v => v + " px" },
        { t: "seg", key: "columnWidth", title: "New window width", opts: [[0.33333, "1/3"], [0.5, "1/2"], [0.66667, "2/3"], [1, "Full"]] },
        { t: "choice", key: "presetWidths", title: "Mod R steps through", sub: "The widths a column takes in turn", opts: [["thirds", "1/3 · 1/2 · 2/3"], ["halves", "1/2 · Full"], ["quarters", "1/4 · 1/2 · 3/4"]], kw: "preset column width resize" },
        { t: "seg", key: "centerColumn", title: "Centre focus", sub: "Keep the focused column in the middle", opts: [["never", "Never"], ["on-overflow", "When needed"], ["always", "Always"]] },
        { t: "switch", key: "centerSingle", title: "Centre a lone window", sub: "One window on a workspace sits in the middle, not at the left" },
        { t: "seg", key: "columnDisplay", title: "Windows in a column", sub: "Stacked one above the other, or as tabs", opts: [["normal", "Stacked"], ["tabbed", "Tabs"]] },
        { t: "slider", key: "strutsH", title: "Side margins", sub: "Room kept free at the left and right edges", min: 0, max: 240, step: 8, fmt: v => v + " px", kw: "struts padding" },
        { t: "slider", key: "strutsV", title: "Top and bottom margins", min: 0, max: 120, step: 4, fmt: v => v + " px", kw: "struts padding" },
    ] },
    { title: "Look", rows: [
        { t: "seg", key: "focusRing", title: "Frame", sub: "A hairline around the focused window", opts: [[0, "Off"], [1, "1 px"], [2, "2 px"], [3, "3 px"], [4, "4 px"]], kw: "focus ring border" },
        { t: "seg", key: "frameKind", title: "Frame sits", sub: "Over the window's edge, or around it, taking room", opts: [["ring", "Over"], ["border", "Around"]], when: P => P.focusRing > 0 },
        { t: "switch", key: "frameInactive", title: "Frame the others too", sub: "A fainter one around windows without focus", when: P => P.focusRing > 0 },
        { t: "seg", key: "corners", title: "Corners", sub: "Yohaku is square; rounded for those who like them", opts: [[0, "Square"], [4, "4 px"], [8, "8 px"], [12, "12 px"]], kw: "radius rounded" },
        { t: "switch", key: "shadows", title: "Shadows", sub: "Soft, under every window" },
        { t: "slider", key: "inactiveOpacity", title: "Windows without focus", sub: "See-through a little, so the focused one stands out", min: 0.6, max: 1, step: 0.05, fmt: pct, kw: "opacity transparent dim inactive" },
    ] },
    { title: "Behaviour", rows: [
        { t: "choice", key: "hotCorner", title: "Hot corner", sub: "Pushing the pointer into it opens the overview", opts: [["top-left", "Top left"], ["top-right", "Top right"], ["bottom-left", "Bottom left"], ["bottom-right", "Bottom right"], ["off", "Off"]] },
        { t: "slider", key: "overviewZoom", title: "Overview size", sub: "How small workspaces get in the overview", min: 0.25, max: 0.75, step: 0.05, fmt: pct, kw: "zoom expose" },
        { t: "switch", key: "primaryPaste", title: "Middle-click paste", sub: "Selected text pastes with the middle button", kw: "primary selection clipboard" },
        { t: "switch", key: "xwayland", title: "Older X11 apps", sub: "Through xwayland-satellite: some games and older programs need it", kw: "xwayland x11 steam wine" },
    ] },
  ] },
{ id: "workspaces", group: "Windows", icon: "layout-grid", title: "Workspaces", sub: "niri makes workspaces as you need them; named ones always exist, on the screen you choose.",
  groups: [
    { title: "Named", rows: [ { t: "custom", src: "ListRows.qml", key: "workspaces", title: "Workspaces", add: "Add a workspace",
        empty: "None. Named workspaces stay even when empty, come first, and window rules can open apps on them.",
        fields: [{ k: "name", placeholder: "name: web, chat, music", width: 0.6 }, { k: "output", width: 0.4, opts: S => [["", "Any screen"]].concat(S.outputOpts) }],
        kw: "named workspace output pin" } ] },
    { title: "Moving", rows: [
        { t: "switch", key: "backForth", title: "Back and forth", sub: "Going to the workspace you are on returns to the one before", kw: "toggle previous" },
        { t: "switch", key: "emptyAbove", title: "An empty one on top", sub: "Also above the first workspace, not only below the last" },
    ] },
  ] },
{ id: "rules", group: "Windows", icon: "app-window", title: "Window rules", sub: "How a given app's windows open: floating, maximized, on which workspace or screen, how wide, hidden from sharing.",
  groups: [ { title: "", rows: [ { t: "custom", src: "RulesPage.qml", kw: "window rule app float floating maximize workspace screen opacity screencast block" } ] } ] },
{ id: "shortcuts", group: "Windows", icon: "command", title: "Shortcuts", sub: "A letter opens what starts with it; with Shift the window goes along. Click a shortcut and press new keys: Esc cancels, Backspace clears it, a key another action had moves here.",
  groups: B.ALL.map(g => ({ title: g.group, rows: g.items.map(it => ({ t: "bind", id: it.id, title: it.title, sub: it.fixed ? "The key on the keyboard" : it.sub,
                                                                       kw: "shortcut keybind hotkey " + B.pretty(it.def).join(" ") })) })) },
{ id: "screenshots", group: "Windows", icon: "camera", title: "Screenshots and recording", sub: "Super Shift S or Print freezes the screen: drag a region, click a window, or pick its text. Shift Print keeps the whole screen, Alt Print the window. Super Shift R records; again stops.",
  groups: [
    { title: "Keeping", rows: [
        { t: "switch", key: "shotCopy", title: "Copy to the clipboard", sub: "Ready to paste", kw: "clipboard paste" },
        { t: "switch", key: "shotDisk", title: "Save to the folder", sub: "Off: only copied; the thumbnail still saves it", kw: "save disk file" },
        { t: "text", key: "screenshotDir", title: "Folder", placeholder: "~/Pictures/Screenshots", kw: "screenshot folder path directory" },
        { t: "seg", key: "shotFormat", title: "Format", sub: "PNG is exact, JPG is smaller. The whole screen and windows stay PNG", opts: [["png", "PNG"], ["jpg", "JPG"]], kw: "jpeg png file type" },
        { t: "button", title: "The folder", btns: (P) => [["Open", R => R.detached(["sh", "-c", 'f=$1; case $f in "~"*) f=$HOME${f#"~"};; esac; mkdir -p -- "$f" && exec xdg-open "$f"', "sh", P.screenshotDir || "~/Pictures/Screenshots"])]] },
    ] },
    { title: "The shot", rows: [
        { t: "switch", key: "shotPointer", title: "Include the pointer", sub: "As the shot starts; P switches it on the frozen screen", kw: "cursor mouse" },
        { t: "switch", key: "shotCard", title: "Thumbnail in the corner", sub: "A few seconds: click to edit, drag it into an app, copy it again or throw it away", kw: "preview thumbnail corner drag" },
        { t: "switch", key: "shotRead", title: "Read the text at once", sub: "The words on the frozen screen are found in the background, so Text mode is ready. Off: only when it is chosen. Needs tesseract", kw: "ocr text recognition tesseract" },
        { t: "choice", key: "shotTranslate", title: "Translate into", sub: "Text mode's translation (translate-shell)", kw: "translate language trans",
          opts: [["", "The system's language"], ["en", "English"], ["ru", "Russian"], ["uk", "Ukrainian"], ["de", "German"], ["fr", "French"], ["es", "Spanish"],
                 ["it", "Italian"], ["pt", "Portuguese"], ["pl", "Polish"], ["tr", "Turkish"], ["ja", "Japanese"], ["ko", "Korean"], ["zh-CN", "Chinese"]] },
        { t: "note", title: "In the editor (E on the frozen screen, or a click on the thumbnail): pen, marker, arrows, boxes, numbers, text, pixelate, crop, turn. Its eye hides mail addresses, phone and card numbers and keys by itself." },
    ] },
    { title: "Recording", rows: [
        { t: "text", key: "recordDir", title: "Folder", placeholder: "~/Videos", kw: "video recording folder path" },
        { t: "seg", key: "recAudio", title: "Sound", sub: "What you hear, the microphone, or both. On the frozen screen in Video mode S and M switch them, and each shows its level live", opts: [["none", "None"], ["system", "System"], ["mic", "Mic"], ["both", "Both"]], kw: "audio microphone sound" },
        { t: "seg", key: "recFps", title: "Frames per second", opts: [[30, "30"], [60, "60"]], kw: "fps framerate" },
        { t: "seg", key: "recCodec", title: "Encoder", sub: "The graphics card's H.264 costs next to no CPU; the processor's works everywhere", opts: [["auto", "Graphics card"], ["cpu", "Processor"]], kw: "codec nvenc vaapi x264 h264" },
        { t: "button", title: "The folder", btns: (P) => [["Open", R => R.detached(["sh", "-c", 'f=$1; case $f in "~"*) f=$HOME${f#"~"};; esac; mkdir -p -- "$f" && exec xdg-open "$f"', "sh", P.recordDir || "~/Videos"])]] },
        { t: "note", title: "gpu-screen-recorder is used when it is installed (straight from the graphics card), else wf-recorder. While a region records, a frame round it has pause and stop; the bar shows REC, a click on it stops." },
    ] },
  ] },

// ═══ Apps ════════════════════════════════════════════════════════════════════════════════════════════
{ id: "launcher", group: "Apps", icon: "search", title: "Launcher", sub: "Super Space. Apps, windows, a calculator, and the web when nothing fits.",
  groups: [
    { title: "Launcher", rows: [
        { t: "seg", key: "launcherSort", title: "Order before typing", opts: [["used", "Most used"], ["name", "A–Z"]] },
        { t: "choice", key: "webSearch", title: "Web search", sub: "Enter with no match searches the web", opts: [["duckduckgo", "DuckDuckGo"], ["google", "Google"], ["startpage", "Startpage"], ["brave", "Brave Search"], ["off", "Off"]] },
    ] },
  ] },
{ id: "defaults", group: "Apps", icon: "app-window", title: "Default apps", sub: "Which app opens what: the shell's own buttons, and every file and link.",
  groups: [
    { title: "The shell's", rows: [
        { t: "custom", src: "AppRow.qml", key: "terminal", live: true, title: "Terminal", sub: "Also for apps that run in a terminal", category: "TerminalEmulator", kw: "console shell" },
        { t: "custom", src: "AppRow.qml", key: "browser", live: true, title: "Browser", sub: "Web search from the launcher opens here too", category: "WebBrowser", none: "The system's default", kw: "web internet" },
        { t: "custom", src: "AppRow.qml", key: "files", live: true, title: "Files", category: "FileManager", none: "The system's default", kw: "file manager folders" },
    ] },
    { title: "", rows: [ { t: "custom", src: "DefaultApps.qml", kw: "default app mime open with browser mail pictures video music pdf archive folder xdg" } ] },
  ] },
{ id: "autostart", group: "Apps", icon: "rocket", title: "Autostart", sub: "What starts each time you log in.",
  groups: [ { title: "", rows: [ { t: "custom", src: "Autostart.qml", kw: "autostart startup login boot launch" } ] } ] },
{ id: "music", group: "Apps", icon: "music-2", title: "Music", sub: "The player, lyrics and the visualizer.",
  groups: [
    { title: "Player", rows: [
        { t: "seg", key: "playerTab", title: "Opens on", opts: [["lyrics", "Lyrics"], ["eq", "Equalizer"]] },
        { t: "seg", key: "seekStep", title: "Arrow keys seek", opts: [[5, "5 s"], [10, "10 s"], [15, "15 s"]] },
        { t: "seg", key: "barVizFps", title: "Bar visualizer", sub: "Smoother costs more: each frame redraws the bar", opts: [[20, "20 fps"], [30, "30 fps"], [60, "60 fps"]] },
    ] },
    { title: "Lyrics", rows: [
        { t: "switch", key: "lyricsAlign", title: "Time lyrics from the audio", sub: "Lyrics with no word times are aligned to the song's voice after a play. Nothing leaves this computer.", kw: "align sync karaoke words" },
        { t: "custom", src: "AlignState.qml", when: P => P.lyricsAlign, kw: "install setup gpu" },
    ] },
  ] },

// ═══ System ══════════════════════════════════════════════════════════════════════════════════════════
{ id: "datetime", group: "System", icon: "clock", title: "Date & time", sub: "The time zone and where the clock gets its time.",
  groups: [
    { title: "Time", rows: [
        { t: "choice", title: "Time zone", opts: (P, S) => { S.need("timezones"); return S.timezones; },
          get: (D, S) => { S.need("time"); return S.time.Timezone || ""; }, set: (v, R, S) => R.sys(["timedatectl", "set-timezone", v], "Time zone", () => S.again("time")), kw: "timezone region city utc" },
        { t: "switch", title: "Set the time automatically", sub: "From the network (NTP)",
          get: (D, S) => { S.need("time"); return S.time.NTP === "yes"; }, set: (v, R, S) => R.sys(["timedatectl", "set-ntp", v ? "true" : "false"], "Network time", () => S.again("time")), kw: "ntp sync clock" },
        { t: "note", title: "Changing these asks for your password. The clock in the bar is set on the Bar page." },
    ] },
  ] },
{ id: "region", group: "System", icon: "languages", title: "Region & language", sub: "The language apps speak and how they write dates, numbers and money. Yohaku itself stays in English.",
  groups: [
    { title: "System", rows: [
        { t: "choice", title: "Language", sub: "For apps; after logging in again",
          opts: (P, S) => { S.need("locales"); return S.locales; }, get: (D, S) => { S.need("locale"); return S.locale.LANG || ""; },
          set: (v, R, S) => R.sys(["localectl", "set-locale", "LANG=" + v].concat(["LC_TIME", "LC_NUMERIC", "LC_MONETARY", "LC_PAPER", "LC_MEASUREMENT"].filter(k => S.locale[k] && S.locale[k] !== S.locale.LANG).map(k => k + "=" + S.locale[k])), "Language", () => S.again("locale")),
          kw: "locale lang" },
        { t: "choice", title: "Formats", sub: "Dates, numbers, money, paper and units, as in this region",
          opts: (P, S) => { S.need("locales"); return S.locales; }, get: (D, S) => { S.need("locale"); return S.locale.LC_TIME || S.locale.LANG || ""; },
          set: (v, R, S) => R.sys(["localectl", "set-locale", "LANG=" + (S.locale.LANG || v)].concat(["LC_TIME", "LC_NUMERIC", "LC_MONETARY", "LC_PAPER", "LC_MEASUREMENT"].map(k => k + "=" + v)), "Formats", () => S.again("locale")),
          kw: "locale date number currency metric units" },
        { t: "note", title: "Only languages this computer has built are listed (locale-gen). Changing them asks for your password." },
    ] },
  ] },
{ id: "access", group: "System", icon: "accessibility", title: "Accessibility", sub: "Easier to see, easier to follow.",
  groups: [
    { title: "Seeing", rows: [
        { t: "switch", key: "highContrast", title: "More contrast", sub: "Secondary text and hairlines brighter", kw: "contrast visibility" },
        { t: "seg", key: "uiScale", title: "Size", sub: "Everything the shell draws", opts: [[1, "100%"], [1.25, "125%"], [1.5, "150%"], [1.75, "175%"], [2, "200%"]], kw: "zoom larger" },
        { t: "slider", key: "appTextScale", title: "Text in apps", min: 0.8, max: 2, step: 0.05, fmt: v => Math.round(v * 100) + "%", kw: "font larger" },
        { t: "seg", key: "cursorSize", title: "Cursor size", opts: [[24, "24"], [32, "32"], [48, "48"], [64, "64"]], kw: "pointer big" },
        { t: "seg", key: "focusRing", title: "Frame around the focused window", opts: [[0, "Off"], [1, "1 px"], [2, "2 px"], [3, "3 px"], [4, "4 px"]] },
    ] },
    { title: "Motion", rows: [
        { t: "seg", key: "motion", title: "Animations", sub: "Reduced: half as long; off: none at all", opts: [["full", "Full"], ["reduced", "Reduced"], ["off", "Off"]], kw: "reduce motion vestibular" },
        { t: "switch", key: "grain", title: "Film grain", sub: "Off for a perfectly flat surface" },
    ] },
    { title: "Typing", rows: [
        { t: "slider", key: "kbRepeatDelay", title: "Repeat after", sub: "Longer, if keys repeat when you do not mean them to", min: 150, max: 1000, step: 25, fmt: v => v + " ms" },
        { t: "note", title: "Sticky and slow keys are not something niri offers yet." },
    ] },
  ] },
{ id: "account", group: "System", icon: "user-round", title: "Account", sub: "Your picture, name and password.",
  groups: [ { title: "", rows: [ { t: "custom", src: "AccountPage.qml", kw: "user avatar picture face name password" } ] } ] },
{ id: "about", group: "System", icon: "info", title: "About", sub: "余白: the empty space left on a page.",
  groups: [ { title: "", rows: [ { t: "custom", src: "AboutPage.qml", kw: "version memory reload niri quickshell hostname computer name export import backup reset updates" } ] } ] },
];

const BY_ID = {};
for (const p of PAGES) {
    BY_ID[p.id] = p;
    // a page's own part, found by search, reads "Open Sound"
    for (const g of p.groups) for (const r of g.rows) if (r.t === "custom" && !r.title) r.title = p.title;
}
const GROUPS = ["Look", "Devices", "Windows", "Apps", "System"];

// a key's row title ("Repeat after"), for the undo hint
function titleOf(key) {
    for (const p of PAGES) for (const g of p.groups) for (const r of g.rows) if (r.key === key) return r.title || key;
    return key;
}

// typed with the Russian layout on: "ифк" is "bar"
const RU = "йцукенгшщзхъфывапролджэячсмитьбю", EN = "qwertyuiop[]asdfghjkl;'zxcvbnm,.";
function fromRu(q) { return String(q).toLowerCase().split("").map(c => { const i = RU.indexOf(c); return i < 0 ? c : EN[i]; }).join(""); }

// every findable row: [{page, group title, row}] whose words match all of the query's; with nothing found
// and Cyrillic in the query, the same keys read as the English layout
function search(q) {
    const found = find(q);
    return found.length || !/[а-яё]/i.test(q) ? found : find(fromRu(q));
}
function find(q) {
    const words = String(q || "").toLowerCase().split(/\s+/).filter(w => w);
    if (!words.length) return [];
    const out = [];
    for (const p of PAGES) for (const g of p.groups) for (const r of g.rows) {
        if (r.t === "note" || r.preview) continue;
        const hay = [p.title, g.title, r.title || "", r.sub || "", r.kw || "", (Array.isArray(r.opts) ? r.opts : []).map(o => o[1]).join(" ")].join(" ").toLowerCase();
        if (!words.every(w => hay.indexOf(w) >= 0)) continue;
        // a row of a group for hardware this computer may lack keeps the group's condition
        const row = g.when ? Object.assign({}, r, { when: (P, S) => g.when(P, S) && (!r.when || r.when(P, S)) }) : r;
        out.push({ page: p, group: g.title, row: row });
    }
    return out;
}
