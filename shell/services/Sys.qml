pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Processor, memory, graphics (load and temperature), disk, uptime. Sampled every 2 s only while something
// shows them (`watch()` / `unwatch()`): the control centre (everything) or the bar's meters (`watch(false)`:
// no disk). /proc is read in-process; NVIDIA through one long-lived nvidia-smi, other cards through
// gpu_busy_percent in sysfs (AMD; Intel reports no load there, so graphics stays unknown).
Singleton {
    id: root
    property real cpu: 0            // 0…1
    property real mem: 0            // 0…1
    property real gpu: -1           // 0…1, −1 when unknown
    property real disk: 0           // 0…1, the root filesystem
    property int gpuTemp: -1        // °C, −1 when unknown
    property real uptime: 0         // seconds
    readonly property string uptimeText: {
        const m = Math.floor(uptime / 60), h = Math.floor(m / 60), d = Math.floor(h / 24);
        return "up " + (d > 0 ? d + "d " + (h % 24) + "h" : h > 0 ? h + "h " + (m % 60) + "m" : m + "m");
    }
    // the last samples, oldest first, for the bar's dot graphs
    readonly property int histLen: 16
    property var cpuHist: []
    property var memHist: []
    property var gpuHist: []
    function _push(a, v) { const h = a.concat([Math.max(0, Math.min(1, v))]); return h.length > histLen ? h.slice(h.length - histLen) : h; }

    property int watchers: 0
    property int diskWatchers: 0
    function watch(withDisk) {
        watchers++;
        if (withDisk !== false) { diskWatchers++; if (diskWatchers === 1) df.running = true; }
        if (watchers === 1) root._tick();
    }
    function unwatch(withDisk) {
        watchers = Math.max(0, watchers - 1);
        if (withDisk !== false) diskWatchers = Math.max(0, diskWatchers - 1);
    }

    Timer { interval: 2000; repeat: true; running: root.watchers > 0; onTriggered: root._tick() }
    function _tick() {
        stat.reload(); meminfo.reload(); up.reload();
        if (diskWatchers > 0) df.running = true;
        if (_gpuFile) busy.reload();
    }

    property var _last: null
    FileView {
        id: stat
        path: "/proc/stat"; blockLoading: true; printErrors: false
        onLoaded: {
            const c = text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);   // user nice system idle iowait irq softirq steal
            if (c.length < 4) return;
            const idle = c[3] + (c[4] || 0), total = c.reduce((a, b) => a + b, 0);
            if (root._last && total > root._last.t) {
                root.cpu = 1 - (idle - root._last.i) / (total - root._last.t);
                root.cpuHist = root._push(root.cpuHist, root.cpu);
            }
            root._last = { t: total, i: idle };
        }
    }
    FileView {
        id: meminfo
        path: "/proc/meminfo"; blockLoading: true; printErrors: false
        onLoaded: {
            const t = text(), kb = k => { const m = t.match(new RegExp("^" + k + ":\\s+(\\d+)", "m")); return m ? Number(m[1]) : 0; };
            const tot = kb("MemTotal"), av = kb("MemAvailable");
            if (tot <= 0) return;
            root.mem = 1 - av / tot;
            root.memHist = root._push(root.memHist, root.mem);
        }
    }
    FileView { id: up; path: "/proc/uptime"; blockLoading: true; printErrors: false; onLoaded: root.uptime = parseFloat(text()) || 0 }
    Process {
        id: df
        command: ["df", "-P", "/"]
        stdout: StdioCollector {
            onStreamFinished: {
                const d = (text.split("\n")[1] || "").trim().split(/\s+/);
                if (d.length >= 5) root.disk = Ui.demo ? 0.23 : (parseFloat(d[4]) || 0) / 100;
            }
        }
    }

    // ── graphics: nvidia-smi if there is one (the first card), else the first card with gpu_busy_percent ──
    property bool _nvidia: true                     // until nvidia-smi fails to start
    Process {
        id: smi
        running: root.watchers > 0 && root._nvidia
        command: ["setpriv", "--pdeathsig", "TERM", "--", "nvidia-smi", "-i", "0", "--query-gpu=utilization.gpu,temperature.gpu", "--format=csv,noheader,nounits", "-lms", "2000"]
        property bool got: false
        onStarted: got = false
        stdout: SplitParser {
            onRead: line => {
                const f = line.split(",").map(s => parseInt(s));
                if (isNaN(f[0])) return;
                smi.got = true;
                root.gpu = f[0] / 100;
                root.gpuHist = root._push(root.gpuHist, root.gpu);
                if (!isNaN(f[1])) root.gpuTemp = f[1];
            }
        }
        onExited: if (!got && root.watchers > 0) { root._nvidia = false; findCard.running = true; }
    }
    property string _gpuFile: ""
    Process {
        id: findCard
        command: ["sh", "-c", "ls /sys/class/drm/card*/device/gpu_busy_percent 2>/dev/null | head -1"]
        stdout: StdioCollector { onStreamFinished: root._gpuFile = text.trim() }
    }
    FileView {
        id: busy
        path: root._gpuFile; blockLoading: true; printErrors: false
        onLoaded: {
            const v = parseInt(text());
            if (isNaN(v)) return;
            root.gpu = v / 100;
            root.gpuHist = root._push(root.gpuHist, root.gpu);
        }
    }
}
