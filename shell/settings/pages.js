.pragma library
.import "../services/binds.js" as B
// The Settings window's pages. A page is groups of rows; a row edits one key of Prefs (services/Prefs.qml),
// or is a component of its own ({t: "custom", src}). Search reads the same list, so every row is findable
// by its title, its description and its `kw` words.
//
// Row kinds: switch · seg {opts: [[value, text]]} · choice {opts} (a longer list, opens below the row) ·
// slider {min, max, step, fmt(v)} · text {placeholder, long: a sentence, wrapped under the name} · time · note · custom {src, kw} ·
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
// Voxtype's own settings (its config.toml, through services/Dictation): a row brings get and set for one key.
// The value shows as voxtype reports it; "" puts the key back to voxtype's default.
const vx = (key, def) => (D, S) => { S.vox.need("cfg"); const v = S.vox.cfg[key]; return v === undefined || v === null ? def : v; };
const vxSet = key => (v, R, S) => S.vox.set(key, v);
const vxRow = (t, key, def, more) => Object.assign({ t: t, get: vx(key, def), set: vxSet(key) }, more);
const vxIs = (key, val) => (P, S) => { S.vox.need("cfg"); return S.vox.cfg[key] === val; };
const vxEngine = (P, S) => { S.vox.need("cfg"); return S.vox.cfg.engine || "whisper"; };
// the models of the engines this voxtype has, the one in use first; ones not on disk are downloaded when picked
const WHISPER_MB = { "tiny": "75 MB", "tiny.en": "75 MB", "base": "142 MB", "base.en": "142 MB", "small": "466 MB", "small.en": "466 MB",
                     "medium": "1.5 GB", "medium.en": "1.5 GB", "large-v3": "2.9 GB", "large-v3-turbo": "1.6 GB" };
const ENGINE = { whisper: "Whisper", parakeet: "Parakeet", cohere: "Cohere", gguf: "GGUF", moonshine: "Moonshine", sensevoice: "SenseVoice",
                 paraformer: "Paraformer", dolphin: "Dolphin", omnilingual: "Omnilingual", openvino: "OpenVINO" };
function modelOpts(P, S) {
    S.vox.need("models");
    return S.vox.models.map(m => [m.engine + "/" + m.name, m.name.replace(/\.gguf$/, "") + " · " + (ENGINE[m.engine] || m.engine)
        + (m.installed ? "" : " · download" + (m.engine === "whisper" && WHISPER_MB[m.name] ? " " + WHISPER_MB[m.name] : ""))]);
}
function modelSet(v, R, S) {
    const i = v.indexOf("/"), engine = v.slice(0, i), name = v.slice(i + 1);
    const m = S.vox.models.find(x => x.engine === engine && x.name === name);
    if (!m) return;
    if (m.installed) { S.vox.pick(engine, name); return; }
    // not on disk: downloaded in a terminal (its progress shows there), then switched to and the daemon restarted
    R.inTerminal(["sh", "-c", 'voxtype -c "$1" setup --download --model "$2" --activate && systemctl --user try-restart voxtype.service; printf "\\nPress Enter to close. "; read _',
                  "sh", S.vox.config, m.arg]);
}
const LANGS = [["auto", "Detect"], ["ru", "Russian"], ["en", "English"], ["ru,en", "Russian or English"], ["uk", "Ukrainian"], ["de", "German"],
               ["fr", "French"], ["es", "Spanish"], ["it", "Italian"], ["pt", "Portuguese"], ["pl", "Polish"], ["nl", "Dutch"], ["tr", "Turkish"],
               ["zh", "Chinese"], ["ja", "Japanese"], ["ko", "Korean"], ["ar", "Arabic"]];
const KEYS = [["SCROLLLOCK", "Scroll Lock"], ["PAUSE", "Pause"], ["INSERT", "Insert"], ["RIGHTALT", "Right Alt"], ["RIGHTCTRL", "Right Ctrl"],
              ["RIGHTMETA", "Right Super"], ["MENU", "Menu"], ["CAPSLOCK", "Caps Lock"], ["HOME", "Home"], ["F13", "F13"], ["F14", "F14"], ["F15", "F15"], ["F16", "F16"]];
const DRIVER = { wtype: "wtype", eitype: "eitype", dotool: "dotool", ydotool: "ydotool" };

// Settings → Games: the Proton versions Steam has; "" is Steam's own choice (every game) or the one for every
// game (a game). A choice waits for Steam to close (services/Games).
function protonOpts(S, id) {
    const tools = (S.games.steam.tools || []).map(t => [t.name, t.title]);
    const cur = S.games.protonOf(id);
    if (cur && !tools.some(t => t[0] === cur)) tools.push([cur, cur + " · not installed"]);
    return [["", id === "0" ? "Steam's own choice" : "As every game"]].concat(tools);
}
const gpu = (S, re) => { S.need("host"); return re.test(S.host.gpu || ""); };
// what yohaku game applies reaches Steam's games once it starts them, and always the games added by hand
const startsOff = P => P.data.gameWrap || Object.keys(P.data.gameOwn || {}).length ? "" : "Needs “Yohaku starts the games” (Steam, above) or a game added by hand";
const FPS = [[0, "None"], [30, "30"], [60, "60"], [90, "90"], [120, "120"], [144, "144"], [165, "165"]];
// NVIDIA: Ada (RTX 40) and Blackwell (RTX 50) and newer have Smooth Motion; only Blackwell makes more than one frame
const NV = /nvidia|geforce/i, NV40 = /\b(AD|GB)\d{3}|RTX\s*(PRO\s*)?[4-9]0\d0/i, NV50 = /\bGB\d{3}|RTX\s*(PRO\s*)?[5-9]0\d0/i;
const DLSS_MODELS = [["", "The game's"], ["latest", "The newest (recommended)"], ["m", "M · DLSS 4.5, for Performance"],
                     ["l", "L · DLSS 4.5, for Ultra performance"], ["k", "K · DLSS 4, lighter on RTX 20 and 30"],
                     ["j", "J · DLSS 4"], ["e", "E · the older CNN model"]];
const DLSS_MODES = [["", "The game's"], ["dlaa", "DLAA · full resolution"], ["quality", "Quality · 67 %"], ["balanced", "Balanced · 58 %"],
                    ["performance", "Performance · 50 %"], ["ultra", "Ultra performance · 33 %"], ["custom", "A share of my own"]];
const dlssFg = S => [[0, "The game's"], [2, "2×"]].concat(gpu(S, NV50) ? [[3, "3×"], [4, "4×"]] : []);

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
  groups: [ { title: "", rows: [ { t: "custom", src: "WallpaperPage.qml", kw: "wallpaper background picture image dots ascii photo ink invert placement folder chooser super w" } ] } ] },
{ id: "bar", group: "Look", icon: "panel-top", title: "Bar", sub: "What the bar shows, and when. Quiet by default: things appear only while they matter.",
  top: "BarPreview.qml",
  groups: [
    { title: "Layout", rows: [
        { t: "seg", key: "barPosition", title: "Position", sub: "Panels open from the bar, on either edge", opts: [["top", "Top"], ["bottom", "Bottom"]] },
        { t: "seg", key: "barHeight", title: "Height", opts: [["compact", "Compact"], ["default", "Default"], ["roomy", "Roomy"]] },
        { t: "seg", key: "barScreensAll", title: "Screens", sub: "The main one is set in Displays", opts: [[true, "Every screen"], [false, "Main only"]], kw: "monitor multi" },
        { t: "switch", key: "barTitle", title: "Window title", sub: "Title of the focused window, after the workspaces" },
        { t: "seg", key: "barWorkspaces", title: "Workspaces", sub: "Empty ones fade; urgent ones turn the signal colour", opts: [["numbers", "Numbers"], ["dots", "Dots"]] },
        { t: "note", title: "Click 余 (or press Super alone) for the start panel: what is left of the day, what is open, the files of the last days." },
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
        { t: "switch", key: "barDictation", title: "Dictation", sub: "A mark and the time while Voxtype listens", kw: "voxtype voice" },
        { t: "switch", key: "barDisk", title: "Low disk space", sub: "Under 10% free on any local disk", kw: "storage full" },
        { t: "switch", key: "barUpdates", title: "Updates", sub: "System packages and Flatpak, once a day; a click updates in a terminal", kw: "pacman apt dnf flatpak upgrade" },
        { t: "switch", key: "barBattery", title: "Battery", sub: "Charge, in the signal colour when low", kw: "power charge",
          off: (P, A) => A.hasBattery ? "" : "No battery on this machine" },
    ] },
    { title: "Load", rows: [
        { t: "switch", key: "barCpu", title: "Processor", sub: "How busy, over the last 20 seconds", kw: "cpu load usage meter monitor" },
        { t: "switch", key: "barGpu", title: "Graphics", sub: "NVIDIA, or AMD through the kernel; hidden when unknown", kw: "gpu video card load usage meter monitor" },
        { t: "switch", key: "barMem", title: "Memory", sub: "In use, apart from what can be freed", kw: "ram memory usage meter monitor" },
        { t: "switch", key: "barStorage", title: "Disk", sub: "Space in use on the system disk; the graph is how busy the disks are", kw: "disk storage drive ssd nvme space io usage meter monitor" },
        { t: "seg", key: "barMeter", title: "Shown as", opts: [["both", "Graph and number"], ["number", "Number"], ["graph", "Graph"]], kw: "cpu gpu ram disk meter" },
        { t: "note", title: "Read every 2 seconds while shown; at 90% and up for a few seconds a meter turns the signal colour (the disk: when 90% full). Click one for its details: threads, temperatures, the busiest apps, the disks." },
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
{ id: "notifications", group: "Look", icon: "bell", title: "Notifications", sub: "Cards in a corner of the screen; everything stays in the list the bell opens.",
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
        { t: "seg", key: "inactiveDots", title: "Dots over the others", sub: "Windows without focus fade into a dot screen, like the covers and wallpaper", opts: [["off", "Off"], ["edges", "At the edges"], ["even", "All over"]], kw: "dim dither halftone inactive unfocused pattern" },
        { t: "seg", key: "inactiveDotsTone", title: "Dots", sub: "Matrix turns the window into dots of itself, like the covers; bone and dark lay a dot screen over it", opts: [["matrix", "Matrix"], ["bone", "Bone"], ["dark", "Dark"]], when: P => P.data.inactiveDots !== "off", kw: "dim colour color matrix" },
        { t: "slider", key: "inactiveDotsAmount", title: "Strength", sub: "Matrix: how dim the dots are. Bone and dark: how many", min: 0.25, max: 1, step: 0.05, fmt: pct, when: P => P.data.inactiveDots !== "off", kw: "dim density how many dots" },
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
  groups: [{ title: "", rows: [
        { t: "switch", key: "superTap", title: "Super alone", sub: "Pressed and let go on its own, it opens the start panel. Super with another key stays a shortcut", kw: "start menu windows key meta tap" },
    ] }].concat(B.ALL.map(g => ({ title: g.group, rows: g.items.map(it => ({ t: "bind", id: it.id, title: it.title, sub: it.fixed ? "The key on the keyboard" : it.sub,
                                                                       kw: "shortcut keybind hotkey " + B.pretty(it.def).join(" ") })) }))) },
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
{ id: "clipboard", group: "Apps", icon: "copy", title: "Clipboard", sub: "Super V. What you copied, newest first; Enter pastes it into the window you were in. Pinned entries stay until you unpin them.",
  groups: [
    { title: "History", rows: [
        { t: "switch", key: "clipHistory", title: "Keep a history", sub: "Off: nothing new is kept; what is there stays until cleared", kw: "clipboard copy paste cliphist" },
        { t: "seg", key: "clipKeep", title: "Keep", sub: "Besides the pinned ones; the oldest go first", opts: [[25, "25"], [100, "100"], [250, "250"], [500, "500"]], when: P => P.data.clipHistory, kw: "limit entries" },
        { t: "switch", key: "clipImages", title: "Pictures too", sub: "Copied images and screenshots, not only text", when: P => P.data.clipHistory, kw: "images screenshots" },
        { t: "switch", key: "clipPaste", title: "Choosing pastes", sub: "Enter or a click puts it into the window under the menu; off: it is only copied. Shift Enter does the other", kw: "paste insert type ctrl v" },
        { t: "bind", id: "clipboard", title: "Open the history", kw: "shortcut key super v" },
        { t: "custom", src: "ClipActions.qml", live: true, kw: "clear history wipe forget pinned" },
        { t: "note", title: "Passwords a password manager marks as secret are never kept. The history stays on this computer, in Yohaku's state folder." },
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

{ id: "games", group: "Apps", icon: "gamepad-2", title: "Games", sub: "Games open full screen with the Proton and the extras chosen here; while one plays, the shell keeps out of its way.",
  groups: [
    { title: "Steam", rows: [
        { t: "custom", src: "SteamState.qml", live: true, kw: "steam restart open closed write proton launch options" },
        { t: "choice", title: "Proton for every game", sub: "For games without one of their own. Steam takes it when it starts next",
          opts: (P, S) => protonOpts(S, "0"), get: (D, S) => S.games.protonOf("0"),
          set: (v, R, S) => S.setPref("gamePending", S.games.withProton("0", v), "Proton for every game"),
          when: (P, S) => !!S.games.steam.found, kw: "proton default compatibility tool steam play ge cachyos experimental version" },
        { t: "switch", key: "gameWrap", title: "Yohaku starts the games", sub: "Puts yohaku game before %command% in each game's launch options (what you wrote there stays), so what is below applies at every start; off takes it out again",
          when: (P, S) => !!S.games.steam.found, kw: "launch options wrapper command steam" },
        { t: "button", title: "More Proton versions", sub: "GE-Proton, proton-cachyos and others; Steam lists them after it restarts",
          btns: (P, S) => [S.has["protonup-qt"] ? ["ProtonUp-Qt", R => R.detached(["protonup-qt"])] : null, S.has.protonplus ? ["ProtonPlus", R => R.detached(["protonplus"])] : null].filter(b => b),
          when: (P, S) => !!S.games.steam.found && (!!S.has.protonplus || !!S.has["protonup-qt"]), kw: "download install ge proton protonplus protonup" },
    ] },
    { title: "Games", when: (P, S) => !!S.games.steam.found, rows: [
        { t: "custom", src: "GamesList.qml", kw: "game list per game own proton launch options mangohud gamescope play protondb prefix winetricks protontricks folder" } ] },
    { title: "Other games", rows: [
        { t: "custom", src: "OwnGames.qml", kw: "add game exe downloaded internet installer appimage wine umu proton outside steam non-steam gog itch launcher app list" },
        { t: "button", title: "Lutris, Heroic, Bottles", sub: "Give them yohaku game as the command prefix (wrapper) and what is set here applies to their games too",
          btns: (P, S) => [["Copy", R => R.detached(["wl-copy", "--", S.games.wrapPrefix.trim()])]],
          when: (P, S) => !!S.has["wl-copy"], kw: "lutris heroic bottles wrapper command prefix gog epic" },
    ] },
    { title: "How they start", rows: [
        { t: "switch", key: "gameMode", title: "GameMode", sub: "Feral's daemon sets the processor and graphics card for speed while a game runs",
          off: startsOff, when: (P, S) => !!S.has.gamemoderun, kw: "gamemoderun feral performance governor" },
        { t: "seg", key: "gameFps", title: "Frame limit", sub: "DirectX games under Proton and Wine (DXVK, vkd3d-proton); Linux games through MangoHud; in gamescope, any game", opts: FPS,
          off: startsOff, kw: "fps cap limit framerate" },
        { t: "switch", key: "gameFsr", title: "FSR 4", sub: "GE-Proton and proton-cachyos swap in AMD's newest upscaler (Radeon RX 9000)", off: startsOff,
          when: (P, S) => gpu(S, /amd|radeon/i), kw: "fsr amd upscaling proton_fsr4_upgrade" },
        { t: "text", key: "gameEnv", title: "Variables", sub: "More for every game, as NAME=value; they win over what is chosen here", placeholder: "None", off: startsOff, kw: "environment env dxvk proton_log" },
        { t: "note", title: "Each game can differ: open it in a list above. A Steam game's own launch options still apply.", when: P => P.data.gameWrap || Object.keys(P.data.gameOwn || {}).length },
    ] },
    { title: "NVIDIA", when: (P, S) => gpu(S, NV), rows: [
        { t: "switch", key: "gameDlss", title: "The newest DLSS", sub: "The driver brings NVIDIA's newest DLSS files to every game under Proton (GE-Proton and proton-cachyos also swap them in). A few games refuse",
          off: startsOff, kw: "dlss nvidia upscaling proton_dlss_upgrade ngx updater dll swapper" },
        { t: "choice", key: "gameDlssPreset", title: "DLSS model", sub: "Chosen by the driver over the game's own; Ray Reconstruction and frame generation take their newest too. Brings the newest files with it",
          opts: DLSS_MODELS, off: startsOff, kw: "dlss preset model transformer cnn render_preset override 4.5 k m l" },
        { t: "choice", key: "gameDlssMode", title: "DLSS quality", sub: "Over the game's own choice, where the game has DLSS switched on",
          opts: DLSS_MODES, off: startsOff, kw: "dlss mode dlaa quality balanced performance ultra scale resolution" },
        { t: "slider", key: "gameDlssScale", title: "Renders at", sub: "A share of the screen, upscaled by DLSS", min: 33, max: 100, step: 1, fmt: v => Math.round(v) + " %",
          when: P => P.data.gameDlssMode === "custom", off: startsOff, kw: "dlss custom scaling ratio" },
        { t: "choice", key: "gameDlssFg", title: "Frame generation", sub: "In games with DLSS frame generation switched on: frames made per one drawn. More than 2× needs an RTX 50",
          opts: (P, S) => dlssFg(S), off: startsOff, kw: "dlss frame generation multi mfg dlssg 2x 3x 4x" },
        { t: "switch", key: "gameDlssHud", title: "DLSS says what runs", sub: "Its version, model and mode in a corner, while it upscales. Proton keeps the choice in each game's prefix, so off clears it there at the next start",
          off: startsOff, kw: "dlss indicator debug overlay version" },
        { t: "switch", key: "gameSmooth", title: "Smooth Motion", sub: "The driver makes a frame between each two drawn: any Vulkan game, DirectX ones under Proton and Wine, 64-bit only. Not together with DLSS frame generation",
          off: startsOff, when: (P, S) => gpu(S, NV40), kw: "smooth motion frame generation interpolation nvpresent driver doubling" },
        { t: "switch", key: "gameShaderCache", title: "A larger shader cache", sub: "Up to 12 GB and never trimmed: once a game has built its shaders, they do not stutter again",
          off: startsOff, kw: "shader cache stutter __gl_shader_disk_cache size" },
        { t: "switch", key: "gamePrime", title: "On the NVIDIA card", sub: "This computer has two graphics cards: games draw on NVIDIA's",
          off: startsOff, when: (P, S) => gpu(S, NV) && /;/.test(S.host.gpu || ""), kw: "prime offload hybrid optimus laptop dgpu" },
        { t: "note", title: "Reflex needs nothing here: a game's own switch works in DirectX games under Proton, and in Vulkan ones with driver 615 and newer." },
    ] },
    { title: "Performance overlay", when: (P, S) => !!S.has.mangohud, rows: [
        { t: "switch", key: "gameMango", title: "MangoHud", sub: "Frame rate, frame times, loads and temperatures in a corner. Right Shift F12 shows or hides it",
          off: startsOff, kw: "mangohud fps counter hud overlay performance" },
        { t: "choice", key: "gameMangoShow", title: "Shows", opts: (P, S) => [["fps", "The frame rate"], ["compact", "A line: frame rate, loads"],
                                                                           ["full", "Everything: clocks, temperatures, memory, frame times"]]
                                                                           .concat(S.has["mangohud.conf"] ? [["own", "As your MangoHud.conf says"]] : []),
          when: P => P.data.gameMango, off: startsOff, kw: "mangohud layout preset config" },
        { t: "seg", key: "gameMangoPos", title: "Corner", opts: [["tl", "Top left"], ["tr", "Top right"], ["bl", "Bottom left"], ["br", "Bottom right"]],
          when: P => P.data.gameMango && P.data.gameMangoShow !== "own", off: startsOff, kw: "mangohud position" },
        { t: "seg", key: "gameMangoSize", title: "Size", opts: [["s", "Small"], ["m", "Medium"], ["l", "Large"]],
          when: P => P.data.gameMango && P.data.gameMangoShow !== "own", off: startsOff, kw: "mangohud font size" },
        { t: "switch", key: "gameMangoHidden", title: "Starts hidden", sub: "Until Right Shift F12",
          when: P => P.data.gameMango && P.data.gameMangoShow !== "own", off: startsOff, kw: "mangohud hidden toggle" },
    ] },
    { title: "X11 and Wayland", rows: [
        { t: "switch", key: "xwayland", title: "Older X11 apps", sub: "xwayland-satellite: most games under Proton and Wine, and Steam itself, still draw through X11", kw: "xwayland x11 satellite steam wine" },
        { t: "switch", key: "gameWayland", title: "Games draw on Wayland", sub: "Straight through niri, no X11 between: Proton (GE-Proton, proton-cachyos) and Wine take their Wayland driver, SDL games theirs. Smoother; a few games misbehave",
          off: startsOff, kw: "wayland proton_enable_wayland x11 xwayland sdl_videodriver wine" },
    ] },
    { title: "Gamescope", when: (P, S) => !!S.has.gamescope, rows: [
        { t: "switch", key: "gameScope", title: "In gamescope", sub: "Valve's small compositor round the game: its own size and upscaling, the mouse held inside", off: startsOff, kw: "gamescope steam deck nested" },
        { t: "seg", key: "gameScopeScale", title: "Renders at", sub: "A share of the screen, upscaled to fill it", opts: [[1, "100%"], [0.77, "77%"], [0.67, "67%"], [0.59, "59%"], [0.5, "50%"]],
          when: P => P.data.gameScope, off: startsOff, kw: "resolution render scale upscale" },
        { t: "seg", key: "gameScopeFilter", title: "Upscaling", opts: [["fsr", "FSR"], ["nis", "NIS"], ["linear", "Smooth"], ["pixel", "Pixels"]],
          when: P => P.data.gameScope && P.data.gameScopeScale < 1, off: startsOff, kw: "fsr nis filter integer" },
    ] },
    { title: "Windows", rows: [
        { t: "switch", key: "gameFullscreen", title: "Open full screen", sub: "Steam's games and gamescope; Steam's tools (an SDK, a server) open as usual", kw: "fullscreen game window" },
        { t: "choice", key: "gameOutput", title: "Screen", opts: (P, S) => { S.readOutputs(); return [["", "Where it starts"]].concat(S.outputOpts); }, kw: "monitor output game" },
        { t: "choice", key: "gameWorkspace", title: "Workspace", sub: "Named workspaces are made on the Workspaces page",
          opts: P => [["", "Where it starts"]].concat((P.data.workspaces || []).filter(w => w && w.name).map(w => [w.name, w.name])), kw: "workspace game" },
        { t: "switch", key: "gameVrr", title: "Adaptive sync", sub: "While a game is on screen; that screen's Variable refresh rate must be When asked (Displays)", kw: "vrr freesync g-sync variable refresh rate" },
        { t: "switch", key: "gameTear", title: "Tearing for less lag", sub: "A full-screen game's frame shows at once instead of at the next refresh", when: (P, S) => S.games.angel, kw: "tearing latency vsync async" },
        { t: "seg", key: "gameBgFps", title: "Other screens draw", sub: "At most this often while a game runs, leaving the graphics card to it", opts: [[0, "As usual"], [60, "60 fps"], [30, "30 fps"]],
          when: (P, S) => S.games.angel && S.outputs.length > 1, kw: "background fps monitors" },
        { t: "text", key: "gameMatch", title: "More games", sub: "Their app ids, as a regular expression: Lutris, Heroic, itch (games added here are known already)", placeholder: "None", kw: "lutris heroic itch wine exe app id match" },
    ] },
    { title: "While playing", rows: [
        { t: "switch", key: "gameQuiet", title: "Notifications wait", sub: "While a game has focus the cards go to the list; urgent ones still come", kw: "dnd do not disturb quiet" },
        { t: "switch", key: "gameNoSuper", title: "Super alone does nothing", sub: "So a slip of the thumb does not open the start panel over the game", kw: "super key start panel tap" },
        { t: "switch", key: "gameAwake", title: "Never lock or sleep", sub: "While a game is open: a gamepad is no input to niri", kw: "idle lock screen gamepad controller inhibit" },
        { t: "switch", key: "gamePerf", title: "Performance power profile", sub: "Held while a game is open; the profile chosen in Power comes back as it closes",
          when: (P, S) => !!S.has.powerprofilesctl, kw: "power profile performance" },
        { t: "switch", key: "gameCalm", title: "The bar's visualizer rests", sub: "While a game has focus and no panel is open", kw: "cava spectrum cpu" },
    ] },
  ] },

{ id: "dictation", group: "Apps", icon: "mic", title: "Dictation", sub: "Speak instead of typing: Super D, say it, Super D again, and the words are typed into the window you are in. Voxtype hears and writes, on this computer.",
  groups: [
    { title: "Voice typing", rows: [
        { t: "custom", src: "DictationState.qml", live: true, kw: "voxtype install service status doctor check speech voice" },
        { t: "switch", title: "Voice typing", sub: "Voxtype waits in the background and starts with the session",
          get: (D, S) => { S.vox.need("svc"); return S.vox.svc.active; }, set: (v, R, S) => S.vox.setService(v),
          when: (P, S) => { S.vox.need("svc"); return S.vox.has && S.vox.svc.unit; }, kw: "voxtype service enable daemon" },
        { t: "bind", id: "dictate", title: "Dictate", sub: "Press, speak, press again", kw: "shortcut key dictation voice" },
        { t: "bind", id: "dictate-cancel", title: "Throw it away", sub: "Also × on the card", kw: "shortcut cancel dictation" },
        { t: "bind", id: "dictate-again", title: "Type the last one again", sub: "Into the window you are in now; needs History", kw: "shortcut paste last dictation" },
    ] },
    { title: "Hold to talk", when: (P, S) => S.vox.has, rows: [
        vxRow("switch", "hotkey.enabled", false, { title: "Hold a key to talk", sub: "Voxtype watches the keyboard itself: hold to speak, let go to type. Works beside the shortcut above",
          off: (P, A, S) => { S.vox.need("tools"); return S.vox.tools.input ? "" : "Needs the input group: sudo usermod -aG input $USER, then log in again"; }, kw: "push to talk hotkey evdev" }),
        vxRow("choice", "hotkey.key", "SCROLLLOCK", { title: "Key", opts: KEYS, when: vxIs("hotkey.enabled", true), kw: "hotkey push to talk" }),
        vxRow("seg", "hotkey.mode", "push_to_talk", { title: "It listens", opts: [["push_to_talk", "While held"], ["toggle", "Press, press again"]], when: vxIs("hotkey.enabled", true) }),
        vxRow("choice", "hotkey.cancel_key", "", { title: "Throw away with", opts: [["", "No key"], ["ESC", "Esc"], ["BACKSPACE", "Backspace"], ["DELETE", "Delete"], ["F12", "F12"]],
          when: vxIs("hotkey.enabled", true), kw: "cancel abort" }),
    ] },
    { title: "Speech", when: (P, S) => S.vox.has, rows: [
        { t: "choice", title: "Model", sub: "Bigger hears better and takes longer. One that is not here yet downloads in a terminal",
          opts: modelOpts, get: (D, S) => { S.vox.need("cfg"); const e = S.vox.cfg.engine || "whisper"; return e + "/" + (S.vox.cfg[e + ".model"] || ""); },
          set: modelSet, kw: "whisper parakeet engine model large turbo download" },
        vxRow("choice", "whisper.language", "auto", { title: "Language", sub: "Detect hears any; naming yours is faster and surer", opts: LANGS,
          when: (P, S) => vxEngine(P, S) === "whisper", kw: "russian english language" }),
        vxRow("switch", "whisper.translate", false, { title: "Into English", sub: "Speech in any language is written in English", when: (P, S) => vxEngine(P, S) === "whisper", kw: "translate" }),
        vxRow("text", "whisper.initial_prompt", "", { title: "Hint", sub: "A sentence written the way you write: names, terms and punctuation lean that way", placeholder: "None", long: true,
          when: (P, S) => vxEngine(P, S) === "whisper", kw: "prompt vocabulary names punctuation" }),
        { t: "switch", title: "Load the model only to listen", sub: "Frees its memory between dictations; the words come a moment later",
          get: (D, S) => { S.vox.need("cfg"); return !!S.vox.cfg[(S.vox.cfg.engine || "whisper") + ".on_demand_loading"]; },
          set: (v, R, S) => S.vox.set((S.vox.cfg.engine || "whisper") + ".on_demand_loading", v), kw: "memory vram gpu on demand" },
        vxRow("switch", "whisper.streaming", false, { title: "Type while speaking", sub: "Words appear as you say them and are corrected as you go",
          when: (P, S) => vxEngine(P, S) === "whisper", kw: "streaming live realtime" }),
    ] },
    { title: "Typing", when: (P, S) => S.vox.has, rows: [
        vxRow("seg", "output.mode", "type", { title: "The words arrive", sub: "Pasted is instant and right in any layout; typed goes key by key; copied waits for you to paste",
          opts: [["paste", "Pasted"], ["type", "Typed"], ["clipboard", "Copied"]], kw: "output mode paste type clipboard wtype" }),
        { t: "choice", title: "Typing tool", sub: "wtype types through Wayland and knows every layout; dotool and ydotool act as a keyboard. The others stay behind it",
          opts: (P, S) => { S.vox.need("tools"); return [["", "Automatic: wtype first"]].concat(Object.keys(DRIVER).map(d => [d, DRIVER[d] + (S.vox.tools[d] ? "" : " · not installed")])); },
          get: (D, S) => { S.vox.need("drivers"); return S.vox.drivers[0] || ""; }, set: (v, R, S) => S.vox.setDriver(v),
          when: (P, S) => !vxIs("output.mode", "clipboard")(P, S), kw: "wtype dotool ydotool eitype driver keyboard" },
        { t: "note", title: "Pasting needs wl-copy, which is not installed.", when: (P, S) => { S.vox.need("tools"); return vxIs("output.mode", "paste")(P, S) && !S.vox.tools["wl-copy"]; } },
        { t: "note", title: "wtype is not installed: words cannot be typed until it is (or another tool is).",
          when: (P, S) => { S.vox.need("tools"); S.vox.need("drivers"); return !vxIs("output.mode", "clipboard")(P, S) && !S.vox.tools[S.vox.drivers[0] || "wtype"]; } },
        { t: "note", title: "This wtype is older than 0.5 and loses letters in Russian and other non-Latin text, in Chromium and Electron apps. Pasted has no such trouble; wtype 0.5 fixes typing (on Arch: wtype-git from the AUR).",
          when: (P, S) => { S.vox.need("tools"); S.vox.need("drivers"); return vxIs("output.mode", "type")(P, S) && (S.vox.drivers[0] || "wtype") === "wtype" && !!S.vox.tools.wtypeOld; } },
        vxRow("slider", "output.type_delay_ms", 0, { title: "Between letters", sub: "Raise it when an app drops letters", min: 0, max: 50, step: 1, fmt: v => v + " ms",
          when: vxIs("output.mode", "type"), kw: "delay speed" }),
        vxRow("choice", "output.paste_keys", "", { title: "Paste with", sub: "Automatic: Ctrl V, and Ctrl Shift V in terminals",
          opts: [["", "Automatic"], ["ctrl+v", "Ctrl V"], ["ctrl+shift+v", "Ctrl Shift V"], ["shift+insert", "Shift Insert"]], when: vxIs("output.mode", "paste"), kw: "paste keys" }),
        vxRow("switch", "output.restore_clipboard", true, { title: "Put the clipboard back", sub: "What you had copied returns after the paste", when: vxIs("output.mode", "paste"), kw: "clipboard restore" }),
        vxRow("switch", "output.wait_for_modifier_release", true, { title: "Wait for the keys to be let go", sub: "So the words never become shortcuts while Super is still held", kw: "modifier release" }),
        vxRow("switch", "output.auto_submit", false, { title: "Press Enter after", sub: "Sends it at once in chats and terminals", kw: "submit enter return send" }),
        vxRow("switch", "output.shift_enter_newlines", false, { title: "New lines as Shift Enter", sub: "So a chat does not send halfway", kw: "newline" }),
        vxRow("switch", "output.fallback_to_clipboard", true, { title: "Copy when it cannot type", sub: "The words wait on the clipboard instead of being lost", kw: "fallback clipboard" }),
        vxRow("text", "output.append_text", "", { title: "Add after", sub: "A space, say, so the next dictation does not stick to this one", placeholder: "Nothing", kw: "append space suffix" }),
    ] },
    { title: "Text", when: (P, S) => S.vox.has, rows: [
        vxRow("switch", "text.filter_filler_words", true, { title: "Leave out filler words", sub: "Uh, um and the like", kw: "filler um uh" }),
        vxRow("switch", "text.spoken_punctuation", false, { title: "Spoken punctuation", sub: "Saying \"period\", \"comma\" or \"new line\" writes the mark (English)", kw: "punctuation comma period" }),
        vxRow("text", "output.post_process.command", "", { title: "Clean-up command", sub: "Gets the words on its input and gives them back fixed; empty: none", placeholder: "None", long: true, kw: "post process script llm" }),
    ] },
    { title: "Microphone", when: (P, S) => S.vox.has, rows: [
        vxRow("choice", "audio.device", "default", { title: "Microphone", sub: "The system's follows Settings → Sound",
          opts: (P, S) => { S.vox.need("devices"); return [["default", "The system's"]].concat(S.vox.devices.filter(d => /^sysdefault:CARD=/.test(d)).map(d => [d, d.replace(/^sysdefault:CARD=/, "")])); },
          kw: "input device mic" }),
        vxRow("seg", "audio.max_duration_secs", 60, { title: "Longest recording", sub: "It stops and writes by itself then; the card counts the last ten seconds",
          opts: [[30, "30 s"], [60, "1 min"], [120, "2 min"], [300, "5 min"], [600, "10 min"]], kw: "limit duration" }),
        { t: "seg", title: "Music while you speak", sub: "Muffled: quieter and dull, as if it played behind a wall; it comes back as you stop",
          opts: [["pause", "Paused"], ["muffle", "Muffled"], ["play", "Plays on"]],
          get: (D, S) => { S.vox.need("cfg"); return S.vox.music; },
          set: (v, R, S) => S.vox.setMusic(v, S.setPref), kw: "media pause duck mute muffle quiet wall sound mpris" },
        vxRow("switch", "audio.feedback.enabled", false, { title: "Sounds", sub: "A soft tone as it starts and stops listening", kw: "beep cue feedback" }),
        vxRow("switch", "vad.enabled", false, { title: "Skip silence", sub: "A recording with no speech in it is dropped, not written", kw: "vad voice activity" }),
    ] },
    { title: "On screen", rows: [
        { t: "switch", key: "dictCard", title: "Card while it listens", sub: "Your voice as dots, the time, and how it went. A click writes at once", kw: "widget osd indicator" },
        { t: "seg", key: "dictPlace", title: "Card", opts: [["bottom", "Bottom"], ["top", "Top"]], when: P => P.data.dictCard, kw: "position place" },
        { t: "seg", key: "dictLive", title: "Words as you speak", sub: "A quick draft in the card while you talk, then what was typed (that needs History)",
          opts: [["off", "Off"], ["ru", "Russian"], ["en", "English"]], when: P => P.data.dictCard, kw: "live text transcript preview subtitles real time streaming" },
        { t: "button", title: "Words as you speak need a small recogniser",
          sub: "sherpa-onnx (about 100 MB) and a 30 MB model for the language, on this computer; installed in a terminal",
          when: (P, S) => P.data.dictCard && S.vox.liveLang !== "" && S.vox.liveChecked && S.vox.liveMissing !== "",
          btns: () => [["Install", (R, S) => { R.inTerminal(S.vox.liveSetupArgv()); S.vox.liveWatch(); }]], kw: "sherpa onnx model download" },
        { t: "switch", key: "barDictation", title: "In the bar", sub: "A mark and the time while it listens", kw: "bar indicator" },
        vxRow("switch", "tray.enabled", true, { title: "Voxtype in the tray", sub: "Its own icon and menu; the card and the bar already show what it does", when: (P, S) => S.vox.has, kw: "tray icon" }),
        vxRow("switch", "osd.enabled", false, { title: "Voxtype's own panel", sub: "Shows beside the card; one is enough", when: vxIs("osd.enabled", true), kw: "osd overlay" }),
        vxRow("switch", "output.notification.on_transcription", false, { title: "Notification with the words", when: (P, S) => S.vox.has, kw: "notify" }),
    ] },
    { title: "History", when: (P, S) => S.vox.has, rows: [
        vxRow("switch", "history.enabled", false, { title: "Keep a history", sub: "Every dictation in ~/.local/share/voxtype/history, so the last one can be typed again. Password managers are left out", kw: "history log" }),
        vxRow("seg", "history.retention_days", 30, { title: "Keep for", opts: [[7, "A week"], [30, "A month"], [365, "A year"], [0, "Always"]], when: vxIs("history.enabled", true), kw: "retention" }),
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
{ id: "storage", group: "System", icon: "hard-drive", title: "Storage", sub: "How full the disks are, what takes the space folder by folder, and what can go: caches, the Trash, leftovers, copies.",
  groups: [ { title: "", rows: [ { t: "custom", src: "StoragePage.qml", embed: true,
      kw: "storage disk disks space free full usage du ncdu dua clean cleanup junk cache caches temp temporary trash large big largest files folders duplicates copies node_modules target build leftovers downloads old pacman paccache orphans journal coredump crash dumps flatpak docker steam snapshots" } ] } ] },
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
