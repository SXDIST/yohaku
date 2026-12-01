.pragma library
// The shortcuts the Settings window can change, as niri/config.kdl binds them. A changed one goes into the
// generated niri file (NiriConf): the new key gets the action, and the old key is rebound to nothing
// (`spawn "true"`), since a later bind of the same key wins and niri has no way to remove one.
//
// act: the niri action as KDL; "$terminal" etc. become the chosen apps. The shell's own actions call
// `yohaku` (bin/yohaku, on the session's PATH), as niri/config.kdl does.
// def: the key in niri/config.kdl ("" = none). fixed: shown, not changeable (media keys).

const SHELL = ["Shell", [
    ["launcher", "Launcher", "Mod+Space", 'spawn "yohaku" "launcher";', true],
    ["settings", "Settings", "Mod+S", 'spawn "yohaku" "settings";', true],
    ["control", "Control centre", "Mod+C", 'spawn "yohaku" "control";', true],
    ["notifs", "Notifications", "Mod+N", 'spawn "yohaku" "notifs";', true],
    ["mixer", "Sound mixer", "", 'spawn "yohaku" "mixer";', true],
    ["player", "Music player", "Mod+M", 'spawn "yohaku" "player";', true],
    ["calendar", "Calendar and weather", "", 'spawn "yohaku" "calendar";', true],
    ["start", "Start panel", "", 'spawn "yohaku" "start";', true],
    ["walls", "Wallpaper", "Mod+W", 'spawn "yohaku" "walls";', true],
    ["clipboard", "Clipboard", "Mod+V", 'spawn "yohaku" "clipboard";', true],
    ["dnd", "Do not disturb", "Mod+Shift+N", 'spawn "yohaku" "dnd";', true],
    ["lock", "Lock", "Mod+L", 'spawn "yohaku" "lock";', true],
    ["hotkeys", "All shortcuts", "Mod+Slash", 'spawn "yohaku" "keys";', true],
]];
const APPS = ["Apps", [
    ["terminal", "Terminal", "Mod+T", 'spawn $terminal;'],
    ["terminal-2", "Terminal", "Mod+Return", 'spawn $terminal;', false, false, "A second key"],
    ["browser", "Browser", "Mod+B", 'spawn $browser;'],
    ["files", "Files", "Mod+E", 'spawn $files;'],
]];
// arrows move the focus, Shift+arrows the window; up and down go on to the next workspace
const WINDOWS = ["Windows", [
    ["close", "Close window", "Mod+Q", "close-window;", true],
    ["overview", "Overview", "Mod+Tab", "toggle-overview;", true],
    ["focus-left", "Focus left", "Mod+Left", "focus-column-left;"],
    ["focus-right", "Focus right", "Mod+Right", "focus-column-right;"],
    ["focus-up", "Focus up", "Mod+Up", "focus-window-or-workspace-up;"],
    ["focus-down", "Focus down", "Mod+Down", "focus-window-or-workspace-down;"],
    ["move-left", "Move left", "Mod+Shift+Left", "move-column-left;"],
    ["move-right", "Move right", "Mod+Shift+Right", "move-column-right;"],
    ["move-up", "Move up", "Mod+Shift+Up", "move-window-up-or-to-workspace-up;"],
    ["move-down", "Move down", "Mod+Shift+Down", "move-window-down-or-to-workspace-down;"],
    ["width", "Next width", "Mod+R", "switch-preset-column-width;"],
    ["maximize", "Maximize", "Mod+F", "maximize-column;"],
    ["fullscreen", "Fullscreen", "Mod+Shift+F", "fullscreen-window;"],
    ["floating", "Float", "Mod+Shift+Space", "toggle-window-floating;"],
]];
const WORKSPACES = ["Workspaces", [1, 2, 3, 4, 5].map(n => ["ws" + n, "Workspace " + n, "Mod+" + n, "focus-workspace " + n + ";"])
    .concat([1, 2, 3, 4, 5].map(n => ["to" + n, "Move to workspace " + n, "Mod+Shift+" + n, "move-column-to-workspace " + n + ";"]))];
// the shell's own (shell/capture): the screen freezes, a region, a window or its text is picked
const SCREENSHOTS = ["Screenshots", [
    ["shot", "Screenshot", "Mod+Shift+S", 'spawn "yohaku" "shot";', true],
    ["shot-print", "Screenshot", "Print", 'spawn "yohaku" "shot";', true, false, "A second key"],
    ["shot-screen", "Whole screen", "Shift+Print", 'spawn "yohaku" "shot" "screen";', true],
    ["shot-window", "Focused window", "Alt+Print", 'spawn "yohaku" "shot" "window";', true],
    ["record", "Record the screen", "Mod+Shift+R", 'spawn "yohaku" "record";', true],
]];
// dictation (Voxtype, services/Dictation): press to talk, press again to write it into the focused window
const DICTATION = ["Dictation", [
    ["dictate", "Dictate", "Mod+D", 'spawn "yohaku" "dictate";', true],
    ["dictate-cancel", "Throw the dictation away", "", 'spawn "yohaku" "dictate" "cancel";', true],
    ["dictate-again", "Type the last dictation again", "", 'spawn "yohaku" "dictate" "again";', true],
]];
const SESSION = ["Session", [
    ["quit", "Log out", "Ctrl+Alt+Delete", "quit;"],
]];
// the keys printed on the keyboard: fixed; the volume step follows Settings → Sound
const MEDIA = ["Keyboard keys", [
    ["vol-up", "Volume up", "XF86AudioRaiseVolume", 'spawn "wpctl" "set-volume" "-l" "$max" "@DEFAULT_AUDIO_SINK@" "$step%+";', false, true],
    ["vol-down", "Volume down", "XF86AudioLowerVolume", 'spawn "wpctl" "set-volume" "@DEFAULT_AUDIO_SINK@" "$step%-";', false, true],
    ["mute", "Mute", "XF86AudioMute", 'spawn "wpctl" "set-mute" "@DEFAULT_AUDIO_SINK@" "toggle";', false, true],
    ["mic", "Microphone mute", "XF86AudioMicMute", 'spawn "wpctl" "set-mute" "@DEFAULT_AUDIO_SOURCE@" "toggle";', false, true],
    ["play", "Play / pause", "XF86AudioPlay", 'spawn "playerctl" "play-pause";', false, true],
    ["next", "Next track", "XF86AudioNext", 'spawn "playerctl" "next";', false, true],
    ["prev", "Previous track", "XF86AudioPrev", 'spawn "playerctl" "previous";', false, true],
    ["bright-up", "Brighter", "XF86MonBrightnessUp", 'spawn "yohaku" "brightness" "up";', false, true],
    ["bright-down", "Darker", "XF86MonBrightnessDown", 'spawn "yohaku" "brightness" "down";', false, true],
]];

const GROUPS = [SHELL, APPS, WINDOWS, WORKSPACES, SCREENSHOTS, DICTATION, SESSION, MEDIA];

// [{group, items: [{id, title, def, act, once, fixed, sub}]}]; sub: a word under the title in Settings
// (a second key for the same action: the sheet of shortcuts shows both on one row)
const ALL = GROUPS.map(([group, items]) => ({ group, items: items.map(([id, title, def, act, once, fixed, sub]) => ({ id, title, def, act, once: !!once, fixed: !!fixed, sub: sub || "" })) }));
const BY_ID = {};
for (const g of ALL) for (const it of g.items) BY_ID[it.id] = it;

// more keys niri/config.kdl binds to an item, not shown in Settings: they go with its default key, so
// moving the item clears them too. Super+?, and the "/" key as niri reads it in a Cyrillic layout ("period")
const ALIAS = { hotkeys: ["Mod+Shift+Slash", "Mod+Period", "Mod+Shift+Period"] };

function keyOf(id, binds) { return binds && Object.prototype.hasOwnProperty.call(binds, id) ? binds[id] : BY_ID[id].def; }
// the item a key (niri's name for it) runs now, Settings' changes counted; null for none
function boundTo(k, binds) {
    for (const g of ALL) for (const it of g.items) {
        const key = keyOf(it.id, binds);
        if (key === k || key === it.def && (ALIAS[it.id] || []).indexOf(k) >= 0) return it;
    }
    return null;
}

// "spawn $terminal" → spawn "kitty" "--single-instance" (a command line split on spaces, quotes kept)
function argv(cmd) {
    const out = [];
    String(cmd || "").replace(/"([^"]*)"|'([^']*)'|(\S+)/g, (m, a, b, c) => { out.push(a !== undefined ? a : b !== undefined ? b : c); return ""; });
    return out;
}
function kdlArgs(list) { return list.map(a => JSON.stringify(a)).join(" "); }

// the action of one item with the shell's values filled in, or "" when it cannot run (no browser chosen…)
function action(it, env) {
    let act = it.act.replace(/\$step/g, String(env.step)).replace(/\$max/g, (env.max / 100).toFixed(2))
        .replace(/\$pointer/g, env.pointer === false ? "false" : "true").replace(/\$disk/g, env.disk === false ? "false" : "true");
    for (const app of ["terminal", "browser", "files"]) {
        if (act.indexOf("$" + app) < 0) continue;
        const cmd = env[app] ? argv(env[app]) : app === "terminal" ? [] : ["yohaku", app];      // yohaku browser|files: the defaults
        if (!cmd.length) return "";
        act = act.replace("$" + app, kdlArgs(cmd));
    }
    return act;
}

// the binds block for what differs from niri/config.kdl (keys, apps, steps)
function kdl(binds, env) {
    const rows = [], taken = {};
    const all = [];
    for (const g of ALL) for (const it of g.items) all.push(it);
    // which keys are used after the changes: an old key that another action took is not cleared
    for (const it of all) { const k = keyOf(it.id, binds); if (k) taken[k] = true; }
    for (const it of all) {
        const key = keyOf(it.id, binds), act = action(it, env);
        const defAct = action(it, env.defaults);
        const moved = key !== it.def;
        if (moved && it.def)
            for (const old of [it.def].concat(ALIAS[it.id] || []))
                if (!taken[old]) rows.push(`    ${old} { spawn "true"; }`);
        if (key && act && (moved || act !== defAct)) rows.push(`    ${key}${it.once ? " repeat=false" : ""}${it.fixed ? " allow-when-locked=true" : ""} { ${act} }`);
    }
    return rows.length ? "binds {\n" + rows.join("\n") + "\n}\n" : "";
}

// a key event (Qt) → niri's name for the combination, or "" for a lone modifier
const NAMES = {
    0x01000004: "Return", 0x01000005: "KP_Enter", 0x20: "Space", 0x01000001: "Tab", 0x01000003: "BackSpace",
    0x01000007: "Delete", 0x01000006: "Insert", 0x01000010: "Home", 0x01000011: "End", 0x01000016: "Page_Up",
    0x01000017: "Page_Down", 0x01000012: "Left", 0x01000013: "Up", 0x01000014: "Right", 0x01000015: "Down",
    0x01000009: "Print", 0x2c: "Comma", 0x2e: "Period", 0x2f: "Slash", 0x2d: "Minus", 0x3d: "Equal",
    0x5b: "BracketLeft", 0x5d: "BracketRight", 0x3b: "Semicolon", 0x27: "Apostrophe", 0x5c: "Backslash",
    0x60: "Grave", 0x3f: "Slash", 0x01000000: "Escape",
};
// letters and digits by their place on the keyboard (xkb keycode = evdev + 8), so Shift 1 is "Shift+1"
// and not "!", and a Russian layout still gives Latin names, as niri's binds want
const SCAN = {};
"1234567890".split("").forEach((c, i) => SCAN[10 + i] = c);
"QWERTYUIOP".split("").forEach((c, i) => SCAN[24 + i] = c);
"ASDFGHJKL".split("").forEach((c, i) => SCAN[38 + i] = c);
"ZXCVBNM".split("").forEach((c, i) => SCAN[52 + i] = c);
Object.assign(SCAN, { 20: "Minus", 21: "Equal", 34: "BracketLeft", 35: "BracketRight", 47: "Semicolon", 48: "Apostrophe",
                      49: "Grave", 51: "Backslash", 59: "Comma", 60: "Period", 61: "Slash" });
function combo(key, mods, modIsAlt, scan) {
    if (key >= 0x01000020 && key <= 0x01000026) return "";       // Shift, Ctrl, Meta, Alt…
    let name = SCAN[scan] || NAMES[key] || "";
    if (!name && key >= 0x41 && key <= 0x5a) name = String.fromCharCode(key);
    if (!name && key >= 0x30 && key <= 0x39) name = String.fromCharCode(key);
    if (!name && key >= 0x01000030 && key <= 0x0100003b) name = "F" + (key - 0x01000030 + 1);
    if (!name) return "";
    const parts = [];
    // Qt: Meta = Super. Inside a nested niri the Mod key is Alt.
    if (mods & 0x10000000) parts.push("Mod");
    if (mods & 0x08000000) parts.push(modIsAlt ? "Mod" : "Alt");
    if (mods & 0x04000000) parts.push("Ctrl");
    if (mods & 0x02000000) parts.push("Shift");
    return Array.from(new Set(parts)).concat([name]).join("+");
}
// how a key reads on a keycap: Mod → Super, XF86AudioRaiseVolume → Volume up…
// the keys of a bind as keycap labels; mod: what Mod is ("Super", or "Alt" when niri runs in a window)
function pretty(k, mod) {
    if (!k) return [];
    const SIGN = { Comma: ",", Period: ".", Slash: "/", Minus: "-", Equal: "=", Semicolon: ";", Apostrophe: "'", Grave: "`",
                   Backslash: "\\", BracketLeft: "[", BracketRight: "]" };
    const NAME = { Return: "Enter", Escape: "Esc", Left: "←", Right: "→", Up: "↑", Down: "↓", Page_Up: "PgUp", Page_Down: "PgDn", Delete: "Del" };
    const caps = k.split("+").map(p => SIGN[p] || NAME[p] || (p === "Mod" ? (mod || "Super") : p.startsWith("XF86") ? p.replace(/^XF86(Audio|Mon)?/, "").replace(/([a-z])([A-Z])/g, "$1 $2") : p.replace("_", " ")));
    return caps.filter((c, i) => caps.indexOf(c) === i);      // Mod+Alt+L where Mod is Alt: one Alt
}
