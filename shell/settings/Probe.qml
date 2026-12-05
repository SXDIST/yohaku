pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// What the Settings window needs to know about this computer: the hardware a page depends on (a touchpad,
// a tablet, a lid, a screen backlight), the fonts, time zones, locales and themes to choose from, and which
// helper programs are installed. Nothing is asked until a page needs it (`need("fonts")`), and each thing is
// asked once per Settings window: one short process each.
//
// YOHAKU_FAKE_HW=laptop pretends there is a touchpad, a tablet, a touch screen, a lid, a battery and a
// backlight (to see their pages on a desktop or on the stand; changes to them only go to the niri file).
Singleton {
    id: root
    readonly property bool fake: Quickshell.env("YOHAKU_FAKE_HW") === "laptop"

    // the shell's own state for rows in pages.js (they cannot import singletons)
    readonly property var ui: Ui
    readonly property var vox: Dictation                        // Voxtype: its daemon, its settings (Settings → Dictation)
    readonly property var games: Games                          // Steam, its Proton versions and games (Settings → Games)
    function setPref(key, value, label) { Edits.set(key, value, label); }   // a row with its own set() that is also a pref
    readonly property var outputs: NiriConf.outputsNow          // [{name, make, model, modes, …}]
    readonly property var outputOpts: outputs.map(o => [o.name, (o.make + " " + o.model).trim() ? o.name + " · " + (o.make + " " + o.model).trim() : o.name])
    function readOutputs() { if (!outputs.length) NiriConf.readOutputs(); }

    // ── hardware ────────────────────────────────────────────────────────
    property var dev: ({ touchpad: fake, tablet: fake, touch: fake, trackpoint: fake, trackball: false, lid: fake,
                         backlight: fake ? ["intel_backlight"] : [], kbdLight: fake ? ["kbd_backlight"] : [] })
    readonly property bool battery: fake || Alerts.hasBattery

    // ── lists to choose from: [[value, text]] ──────────────────────────
    property var fonts: []          // every family
    property var monoFonts: []      // fixed-width families
    property var timezones: []      // "Europe/Moscow"
    property var locales: []        // "ru_RU.UTF-8"
    property var iconThemes: []     // [dir name, Name=]
    property var cursorThemes: []
    property var sounds: []         // freedesktop sound theme event names, for notifications
    // ── programs that are installed (each a bool) ───────────────────────
    property var has: ({})
    // ── the system's state: timezone, NTP, locale, hostname ────────────
    property var time: ({})         // {Timezone, NTP, NTPSynchronized, LocalRTC}
    property var locale: ({})       // {LANG, LC_TIME, …}
    property var host: ({})         // {hostname, os, kernel, cpu, gpu, mem, disk, model}

    // what was asked: changed in place, never reassigned, so a binding that calls need() does not depend on it
    readonly property var _asked: ({})
    function need(what) {
        if (_asked[what]) return;
        _asked[what] = true;
        const q = queries[what];
        if (q) ask.createObject(root, { what: what, cmd: q });
    }
    // after a change made elsewhere (timedatectl, hostnamectl): ask again
    function again(what) { delete _asked[what]; need(what); }

    readonly property var queries: ({
        dev: "udevadm info --export-db 2>/dev/null | grep -oE '^E: ID_INPUT_(TOUCHPAD|TABLET|TOUCHSCREEN|POINTINGSTICK|TRACKBALL)=1' | sort -u; "
           + "echo --; ls /sys/class/backlight 2>/dev/null; echo --; ls /sys/class/leds 2>/dev/null | grep -i kbd_backlight; echo --; ls -d /proc/acpi/button/lid/* 2>/dev/null",
        fonts: "fc-list --format '%{family[0]}\\n' | sort -u",
        monoFonts: "fc-list :spacing=mono --format '%{family[0]}\\n' | sort -u",
        timezones: "timedatectl list-timezones 2>/dev/null || (cd /usr/share/zoneinfo && find . -type f | sed 's|^./||' | grep -E '^[A-Z][a-z]+/' | sort)",
        locales: "localectl list-locales 2>/dev/null",
        iconThemes: "for d in $HOME/.local/share/icons $HOME/.icons $(echo ${XDG_DATA_DIRS:-/usr/local/share:/usr/share} | tr : '\\n' | sed 's|$|/icons|'); do "
                  + "for t in \"$d\"/*/index.theme; do [ -f \"$t\" ] || continue; n=$(basename \"$(dirname \"$t\")\"); "
                  + "c=0; [ -d \"$(dirname \"$t\")/cursors\" ] && c=1; grep -q '^Directories=' \"$t\" && i=1 || i=0; "
                  + "printf '%s\\t%s\\t%s\\t%s\\n' \"$n\" \"$(sed -n 's/^Name=//p' \"$t\" | head -1)\" $i $c; done; done | sort -u -t \"$(printf '\\t')\" -k1,1",
        sounds: "for d in /usr/share/sounds/freedesktop/stereo $HOME/.local/share/sounds/*/stereo; do ls \"$d\" 2>/dev/null; done | sed 's/\\.[a-z]*$//' | sort -u",
        has: "for c in brightnessctl ddcutil nmcli bluetoothctl fprintd-enroll fprintd-list powerprofilesctl wf-recorder gpu-screen-recorder "
           + "nm-connection-editor pkexec pw-play canberra-gtk-play xdg-mime localectl timedatectl hostnamectl wl-mirror cliphist flatpak checkupdates "
           + "accounts-daemon fc-list gsettings steam gamemoderun mangohud gamescope protontricks protonplus protonup-qt umu-run wine winetricks wl-copy; do command -v $c >/dev/null 2>&1 && echo $c; done; "
           + "[ -x /usr/lib/accounts-daemon ] || [ -x /usr/libexec/accounts-daemon ] && echo accountsservice; "
           + "[ -f \"${XDG_CONFIG_HOME:-$HOME/.config}/MangoHud/MangoHud.conf\" ] && echo mangohud.conf; true",
        time: "timedatectl show 2>/dev/null",
        locale: "localectl status 2>/dev/null | sed -n 's/^ *System Locale: //p' | tr ' ' '\\n'; locale 2>/dev/null | sed 's/\"//g'",
        host: Ui.demo ? "printf '%s\\n' hostname=yohaku 'os=Arch Linux' kernel=6.17.8-arch1-1 'cpu=AMD Ryzen 7 7840U (16 threads)' 'gpu=Radeon 780M' 'mem=32 GB' 'disk=214G of 953G' 'model=Framework Laptop 13' user=mira 'realname=Mira Sato' face="
              : "echo hostname=$(hostnamectl hostname 2>/dev/null || cat /etc/hostname); . /etc/os-release 2>/dev/null; echo os=$PRETTY_NAME; echo kernel=$(uname -r); "
            + "echo cpu=$(sed -n 's/^model name\\s*: //p' /proc/cpuinfo | head -1) \"($(nproc) threads)\"; "
            + "echo gpu=$(lspci 2>/dev/null | grep -iE 'vga|3d|display' | sed 's/^[^:]*: //; s/ (rev .*//' | head -2 | paste -sd ';'); "
            + "echo mem=$(awk '/MemTotal/ {printf \"%.1f GB\", $2/1048576}' /proc/meminfo); "
            + "echo disk=$(df -h --output=used,size / | tail -1 | awk '{print $1\" of \"$2}'); "
            + "echo model=$(cat /sys/devices/virtual/dmi/id/product_name 2>/dev/null); echo board=$(cat /sys/devices/virtual/dmi/id/board_name 2>/dev/null); "
            + "echo user=$(id -un); echo realname=$(getent passwd $(id -un) | cut -d: -f5 | cut -d, -f1); echo face=$([ -f $HOME/.face ] && echo $HOME/.face)"
    })
    function _parse(what, text) {
        const lines = text.split("\n").filter(l => l.length);
        const kv = () => { const o = {}; for (const l of lines) { const i = l.indexOf("="); if (i > 0) o[l.slice(0, i)] = l.slice(i + 1); } return o; };
        if (what === "dev") {
            const parts = text.split("--\n"), inp = parts[0] || "";
            const d = { touchpad: /TOUCHPAD/.test(inp), tablet: /TABLET/.test(inp), touch: /TOUCHSCREEN/.test(inp),
                        trackpoint: /POINTINGSTICK/.test(inp), trackball: /TRACKBALL/.test(inp),
                        backlight: (parts[1] || "").split("\n").filter(s => s), kbdLight: (parts[2] || "").split("\n").filter(s => s),
                        lid: !!(parts[3] || "").trim() };
            if (fake) for (const k in dev) if (!d[k] || (Array.isArray(d[k]) && !d[k].length)) d[k] = dev[k];
            dev = d;
        }
        else if (what === "fonts") fonts = lines.map(f => [f, f]);
        else if (what === "monoFonts") monoFonts = lines.map(f => [f, f]);
        else if (what === "timezones") timezones = lines.map(z => [z, z.replace(/_/g, " ").replace("/", " / ")]);
        else if (what === "locales") locales = lines.map(l => [l, l]);
        else if (what === "iconThemes") {
            const rows = lines.map(l => l.split("\t"));
            iconThemes = rows.filter(r => r[2] === "1" && r[0] !== "hicolor" && r[0] !== "default").map(r => [r[0], r[1] || r[0]]);
            cursorThemes = rows.filter(r => r[3] === "1").map(r => [r[0], r[1] || r[0]]);
        }
        else if (what === "sounds") sounds = lines.map(s => [s, s.replace(/-/g, " ")]);
        else if (what === "has") { const o = {}; for (const l of lines) o[l.trim()] = true; has = o; }
        else if (what === "time" || what === "host") root[what] = kv();
        else if (what === "locale") locale = kv();
    }

    Component {
        id: ask
        Process {
            id: p
            property string what
            property string cmd
            command: ["sh", "-c", cmd]
            running: true
            stdout: StdioCollector { onStreamFinished: { root._parse(p.what, text); p.destroy(); } }
        }
    }
}
