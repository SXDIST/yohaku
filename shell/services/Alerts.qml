pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

// What the bar shows only while it is true (Settings → Bar → When it matters), each one switchable:
// network lost, the screen being recorded or shared (niri's casts), an app listening to the microphone,
// a disk nearly full, updates waiting, the battery. Nothing here polls unless its switch is on.
Singleton {
    id: root

    // ── network: lost (not at start-up, while the devices are still being read) ──
    property bool _armed: false
    Timer { running: true; interval: 4000; onTriggered: root._armed = true }
    readonly property bool offline: Prefs.barNetLost && _armed && !Net.online

    // ── the screen recorded or shared: niri reports every cast ────────────
    // and our own recording (Super Shift R, services/Shot): its time counts only what was recorded, and a click stops it
    readonly property bool ownRec: Shot.recording
    readonly property bool recording: ownRec || Prefs.barRec && Niri.casts.length > 0
    property real _recSince: 0
    property real _now: Date.now()
    onRecordingChanged: { _recSince = Date.now(); _now = _recSince; }
    Timer { running: root.recording; interval: 1000; repeat: true; onTriggered: root._now = Date.now() }
    readonly property string recText: ownRec ? (Shot.recPaused ? "PAUSED " : "REC ") + Shot.clock(Shot.recElapsed(_now))
                                             : "REC " + Shot.clock(_now - _recSince)
    function recClick() { if (ownRec) Shot.recStop(); }

    // ── the microphone: capture streams that are not a monitor of an output (cava, our own aligner) ──
    // (none on the demo stand: it shares this computer's PipeWire, and what records here is not the demo's)
    readonly property var _inStreams: Prefs.barMic && Pipewire.ready && !Ui.demo ? Pipewire.nodes.values.filter(n => n.isStream && !n.isSink && n.audio) : []
    PwObjectTracker { objects: root._inStreams }     // binds only these (their properties say what they record)
    readonly property var micApps: {
        const out = [];
        const sinks = Pipewire.nodes.values.filter(n => n.isSink && !n.isStream).map(n => n.name);
        for (const n of _inStreams) {
            const p = n.properties || {};
            if (p["stream.capture.sink"] === "true" || p["stream.monitor"] === "true" || p["resample.peaks"] === "true") continue;
            const target = String(p["target.object"] || "");
            if (target.endsWith(".monitor") || sinks.includes(target)) continue;     // a sink's sound (Vesktop's screen share)
            // loopbacks are plumbing, not an app: venmic's take each app's sound for a shared screen
            if (String(p["node.virtual"]) === "true" || /^venmic-/.test(n.name || "")) continue;
            const app = p["application.name"] || n.description || n.name || "";
            // parec --monitor-stream (the lyrics aligner, "Yohaku lyrics") marks its stream as none of the above
            if (/^(cava|angelos-cava|easyeffects|pavucontrol|pw-record|parec|Yohaku lyrics)$/i.test(app) || /cava/i.test(n.name)) continue;
            if (Prefs.data.barDictation && /voxtype/i.test(app + " " + (n.name || ""))) continue;   // dictation has its own mark
            if (!out.includes(app)) out.push(app);
        }
        return out;
    }
    readonly property bool mic: micApps.length > 0

    // ── disks: under 10 % free on a local disk, checked every 10 minutes ──
    property string diskText: ""            // "Disk 94 %" or "/home 94 %"; "" when fine
    Timer { running: Prefs.barDisk && !Ui.demo; triggeredOnStart: true; interval: 600000; repeat: true; onTriggered: df.running = true }
    Process {
        id: df
        command: ["df", "-P", "-l", "-x", "tmpfs", "-x", "devtmpfs", "-x", "squashfs", "-x", "overlay", "-x", "efivarfs", "-x", "vfat"]
        stdout: StdioCollector {
            onStreamFinished: {
                let worst = null;
                for (const l of text.split("\n").slice(1)) {
                    const f = l.trim().split(/\s+/);
                    if (f.length < 6 || +f[1] < 1048576) continue;           // under 1 GB: not a disk worth a word
                    const used = parseInt(f[4]);
                    if (used >= 90 && (!worst || used > worst.used)) worst = { used: used, at: f.slice(5).join(" ") };
                }
                root.diskText = !worst ? "" : (worst.at === "/" ? "Disk" : worst.at.split("/").pop()) + " " + worst.used + "%";
            }
        }
    }
    readonly property bool disk: Prefs.barDisk && diskText !== ""

    // ── updates: pacman and Flatpak, at start (after a few minutes) and once a day ──
    property int updates: 0
    Timer { running: Prefs.barUpdates; interval: 180000; onTriggered: { upd.running = true; daily.start(); } }
    Timer { id: daily; interval: 86400000; repeat: true; onTriggered: upd.running = true }
    Process {
        id: upd
        command: ["setpriv", "--pdeathsig", "TERM", "--", "sh", "-c",
                  "{ if command -v checkupdates >/dev/null; then checkupdates 2>/dev/null; elif command -v apt >/dev/null; then apt list --upgradable 2>/dev/null | tail -n +2; "
                  + "elif command -v dnf >/dev/null; then dnf -q check-update 2>/dev/null | grep -v '^$'; fi; "
                  + "command -v flatpak >/dev/null && flatpak remote-ls --updates --columns=application 2>/dev/null; } | grep -c ."]
        stdout: StdioCollector { onStreamFinished: root.updates = parseInt(text) || 0 }
    }
    readonly property bool update: Prefs.barUpdates && updates > 0
    // the system's package manager, whichever this is (Arch, Debian/Ubuntu, Fedora, openSUSE), then Flatpak
    readonly property string updateCmd: 'if command -v pacman >/dev/null; then if command -v paru >/dev/null; then paru -Syu; elif command -v yay >/dev/null; then yay -Syu; else sudo pacman -Syu; fi; '
        + 'elif command -v apt >/dev/null; then sudo apt update && sudo apt upgrade; elif command -v dnf >/dev/null; then sudo dnf upgrade; '
        + 'elif command -v zypper >/dev/null; then sudo zypper update; fi; command -v flatpak >/dev/null && flatpak update; printf "\\nPress Enter to close. "; read _'
    function runUpdates() {
        if (Ui.dev) { console.log("dev, not done: updates"); return; }
        Niri.spawn(Prefs.termArgv(["sh", "-c", updateCmd]));
        updates = 0;
    }

    // ── the battery: shown when there is one ──────────────────────────────
    readonly property var _bat: UPower.displayDevice
    readonly property bool hasBattery: !!_bat && _bat.ready && _bat.isLaptopBattery
    readonly property real batLevel: hasBattery ? _bat.percentage : 1
    readonly property bool charging: hasBattery && (_bat.state === UPowerDeviceState.Charging || _bat.state === UPowerDeviceState.FullyCharged)
    readonly property bool battery: Prefs.barBattery && hasBattery
    readonly property bool batteryLow: battery && !charging && batLevel <= Prefs.data.batLow / 100

    // Settings → Power → Battery: a warning when it runs low, and at the critical level a last warning,
    // then (a minute later, still unplugged) what Settings says: sleep, hibernate or shut down
    readonly property bool _low: hasBattery && !charging && batLevel <= Prefs.data.batLow / 100
    readonly property bool _critical: hasBattery && !charging && batLevel <= Prefs.data.batCritical / 100
    on_LowChanged: if (_low && !_critical) _warn("Battery low", Math.round(batLevel * 100) + "% left. Plug in soon.", "normal")
    on_CriticalChanged: {
        if (!_critical) { lastCall.stop(); return; }
        const act = Prefs.data.batAction;
        _warn("Battery critical", Math.round(batLevel * 100) + "% left." + (act === "nothing" ? "" : " The computer will " +
              ({ suspend: "sleep", hibernate: "hibernate", poweroff: "shut down" })[act] + " in a minute unless plugged in."), "critical");
        if (act !== "nothing") lastCall.restart();
    }
    function _warn(title, body, urgency) { Quickshell.execDetached(["notify-send", "-a", "Yohaku", "-u", urgency, "-i", "battery-caution", title, body]); }
    Timer {
        id: lastCall
        interval: 60000
        onTriggered: {
            if (!root._critical) return;
            const act = Prefs.data.batAction;
            if (Ui.dev) { console.log("dev, not done: battery " + act); return; }
            if (act === "suspend") Ui.suspend();
            else if (act === "hibernate") Quickshell.execDetached(["systemctl", "hibernate"]);
            else if (act === "poweroff") Quickshell.execDetached(["systemctl", "poweroff"]);
        }
    }
}
