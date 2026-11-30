pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Processor, memory, graphics temperature, disk, uptime. Sampled every 2 s only while the control centre
// shows them (`watch()` / `unwatch()`): one short `sh` per sample, nvidia-smi as one long-lived process.
Singleton {
    id: root
    property real cpu: 0            // 0…1
    property real mem: 0            // 0…1
    property real disk: 0           // 0…1, the root filesystem
    property int gpuTemp: -1        // °C, −1 when unknown
    property real uptime: 0         // seconds
    readonly property string uptimeText: {
        const m = Math.floor(uptime / 60), h = Math.floor(m / 60), d = Math.floor(h / 24);
        return "up " + (d > 0 ? d + "d " + (h % 24) + "h" : h > 0 ? h + "h " + (m % 60) + "m" : m + "m");
    }

    property int watchers: 0
    function watch() { watchers++; if (watchers === 1) sample.running = true; }
    function unwatch() { watchers = Math.max(0, watchers - 1); }

    Timer { interval: 2000; repeat: true; running: root.watchers > 0; onTriggered: sample.running = true }
    property var _last: null
    Process {
        id: sample
        command: ["sh", "-c", "head -1 /proc/stat; grep -E '^(MemTotal|MemAvailable):' /proc/meminfo; cat /proc/uptime; df -P / | tail -1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n");
                const c = l[0].trim().split(/\s+/).slice(1).map(Number);          // user nice system idle iowait irq softirq steal
                if (c.length >= 4) {
                    const idle = c[3] + (c[4] || 0), total = c.reduce((a, b) => a + b, 0);
                    if (root._last) {
                        const dt = total - root._last.t;
                        if (dt > 0) root.cpu = 1 - (idle - root._last.i) / dt;
                    }
                    root._last = { t: total, i: idle };
                }
                const kb = s => Number((s || "").replace(/\D+/g, " ").trim().split(" ")[0]);
                const tot = kb(l[1]), av = kb(l[2]);
                if (tot > 0) root.mem = 1 - av / tot;
                root.uptime = parseFloat(l[3]) || 0;
                const d = (l[4] || "").trim().split(/\s+/);
                if (d.length >= 5) root.disk = Ui.demo ? 0.23 : (parseFloat(d[4]) || 0) / 100;
            }
        }
    }
    Process {
        running: root.watchers > 0
        command: ["setpriv", "--pdeathsig", "TERM", "--", "nvidia-smi", "--query-gpu=temperature.gpu", "--format=csv,noheader,nounits", "-lms", "2000"]
        stdout: SplitParser { onRead: line => { const t = parseInt(line); if (!isNaN(t)) root.gpuTemp = t; } }
    }
}
