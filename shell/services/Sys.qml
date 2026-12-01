pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Processor, memory, graphics (load and temperature), disk, uptime. Sampled every 2 s only while something
// shows them (`watch()` / `unwatch()`): the control centre and the Load panel (everything), the bar's
// meters (`watch(false)`: no disk; `watch("io")`: the disk's traffic, its space every 30 s).
// /proc is read in-process; NVIDIA through one long-lived nvidia-smi, other cards through
// gpu_busy_percent in sysfs (AMD; Intel reports no load there, so graphics stays unknown).
//
// `detail` ("cpu" · "mem" · "gpu" · "disk", set by the Load panel while it shows that page) adds what only
// the panel shows: each thread, the clock, temperatures, the busiest processes, the disks one by one.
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
    // the last samples, oldest first: the bar's dot graphs read the newest few, the Load panel all two minutes
    readonly property int histLen: 60
    property var cpuHist: []
    property var memHist: []
    property var gpuHist: []
    property var diskHist: []       // how busy the busiest disk was (time spent on I/O)
    function _push(a, v) { const h = a.concat([Math.max(0, Math.min(1, v))]); return h.length > histLen ? h.slice(h.length - histLen) : h; }

    property int watchers: 0
    property int diskWatchers: 0
    property int ioWatchers: 0
    function watch(withDisk) {
        watchers++;
        if (withDisk === "io") { ioWatchers++; if (ioWatchers === 1) df.running = true; }
        else if (withDisk !== false) { diskWatchers++; if (diskWatchers === 1) df.running = true; }
        if (watchers === 1) root._tick();
    }
    function unwatch(withDisk) {
        watchers = Math.max(0, watchers - 1);
        if (withDisk === "io") ioWatchers = Math.max(0, ioWatchers - 1);
        else if (withDisk !== false) diskWatchers = Math.max(0, diskWatchers - 1);
    }
    property string detail: ""

    property int _n: 0
    Timer { interval: 2000; repeat: true; running: root.watchers > 0; onTriggered: root._tick() }
    function _tick() {
        _n++;
        stat.reload(); meminfo.reload(); up.reload();
        if (diskWatchers > 0 || ioWatchers > 0) diskstats.reload();
        if (diskWatchers > 0 || ioWatchers > 0 && _n % 15 === 1) df.running = true;
        if (_gpuFile) busy.reload();
        if (detail === "cpu") { loadavg.reload(); if (_cpuTempFile) cpuTemp.reload(); }
        if (detail === "gpu" && _gpuDir) { vramUsed.reload(); vramTotal.reload(); if (_gpuHwmon) { gpuHwTemp.reload(); gpuPower.reload(); } }
        if (detail === "gpu" && _nvidia && smi.got) pmon.running = true;
    }

    // ── processor ──
    property var cores: []          // 0…1 each, one per thread (detail)
    property int threads: 1
    property var _last: null
    property var _lastCores: []
    FileView {
        id: stat
        path: "/proc/stat"; blockLoading: true; printErrors: false
        onLoaded: {
            const lines = text().split("\n");
            const c = lines[0].trim().split(/\s+/).slice(1).map(Number);   // user nice system idle iowait irq softirq steal
            if (c.length < 4) return;
            const idle = c[3] + (c[4] || 0), total = c.reduce((a, b) => a + b, 0);
            if (root._last && total > root._last.t) {
                root.cpu = 1 - (idle - root._last.i) / (total - root._last.t);
                root.cpuHist = root._push(root.cpuHist, root.cpu);
            }
            root._last = { t: total, i: idle };
            let k = 1;
            while (k < lines.length && lines[k].startsWith("cpu")) k++;
            root.threads = k - 1;
            if (root.detail !== "cpu") { root._lastCores = []; return; }
            const now = [], out = [];
            for (let k = 1; k < lines.length && lines[k].startsWith("cpu"); k++) {
                const f = lines[k].trim().split(/\s+/).slice(1).map(Number);
                const t = f.reduce((a, b) => a + b, 0), i = f[3] + (f[4] || 0), p = root._lastCores[now.length];
                out.push(p && t > p.t ? Math.max(0, Math.min(1, 1 - (i - p.i) / (t - p.t))) : 0);
                now.push({ t: t, i: i });
            }
            if (root._lastCores.length === now.length) root.cores = out;
            root._lastCores = now;
        }
    }
    property real loadAvg1: 0
    property real loadAvg5: 0
    property real loadAvg15: 0
    FileView {
        id: loadavg
        path: "/proc/loadavg"; blockLoading: true; printErrors: false
        onLoaded: {
            const f = text().trim().split(/\s+/);
            root.loadAvg1 = parseFloat(f[0]) || 0; root.loadAvg5 = parseFloat(f[1]) || 0; root.loadAvg15 = parseFloat(f[2]) || 0;
        }
    }
    // the model, the top clock and the temperature sensor: looked up once
    property string cpuName: ""
    property real cpuMaxMhz: 0
    property real cpuMhz: 0         // the average over the threads (detail)
    property int cpuTemp: -1
    property string _cpuTempFile: ""
    Process {
        id: cpuInfo
        running: root.detail === "cpu" && root.cpuName === ""
        command: ["sh", "-c", "grep -m1 '^model name' /proc/cpuinfo | cut -d: -f2-; cat /sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_max_freq 2>/dev/null || echo 0; "
                  + "for h in /sys/class/hwmon/hwmon*; do case $(cat $h/name 2>/dev/null) in k10temp|zenpower|coretemp|cpu_thermal|x86_pkg_temp) echo $h/temp1_input; break;; esac; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n");
                root.cpuName = (l[0] || "").trim().replace(/\s*\((R|TM)\)/g, "").replace(/\s+(\d+-Core )?Processor$/, "").replace(/\s+CPU\s+@.*$/, "") || "Processor";
                root.cpuMaxMhz = (parseInt(l[1]) || 0) / 1000;
                root._cpuTempFile = (l[2] || "").trim();
                if (root._cpuTempFile) cpuTemp.reload();
            }
        }
    }
    FileView { id: cpuTemp; path: root._cpuTempFile; blockLoading: true; printErrors: false; onLoaded: { const v = parseInt(text()); root.cpuTemp = isNaN(v) ? -1 : Math.round(v / 1000); } }

    // ── memory ──
    property real memTotal: 0       // bytes
    property real memUsed: 0        // apart from what can be freed
    property real memAvail: 0
    property real memCached: 0      // page cache and buffers: given back when needed
    property real swapTotal: 0
    property real swapUsed: 0
    FileView {
        id: meminfo
        path: "/proc/meminfo"; blockLoading: true; printErrors: false
        onLoaded: {
            const t = text(), kb = k => { const m = t.match(new RegExp("^" + k + ":\\s+(\\d+)", "m")); return m ? Number(m[1]) : 0; };
            const tot = kb("MemTotal"), av = kb("MemAvailable");
            if (tot <= 0) return;
            root.mem = 1 - av / tot;
            root.memHist = root._push(root.memHist, root.mem);
            root.memTotal = tot * 1024; root.memAvail = av * 1024; root.memUsed = (tot - av) * 1024;
            root.memCached = (kb("Cached") + kb("Buffers") + kb("SReclaimable") - kb("Shmem")) * 1024;
            root.swapTotal = kb("SwapTotal") * 1024; root.swapUsed = (kb("SwapTotal") - kb("SwapFree")) * 1024;
        }
    }
    FileView { id: up; path: "/proc/uptime"; blockLoading: true; printErrors: false; onLoaded: root.uptime = parseFloat(text()) || 0 }

    // ── processes (detail "cpu" or "mem"): one shell loop prints every /proc/<pid>/stat and the threads'
    // clocks every 2 s; grouped by name, ranked by processor time since the last round, or resident memory ──
    property var topCpu: []         // [{name, count, v}] v: 0…1 of the whole processor
    property var topMem: []         // [{name, count, v}] v: bytes
    readonly property bool _procs: watchers > 0 && (detail === "cpu" || detail === "mem")
    property var _prevTicks: ({})
    property real _prevAt: 0
    property var _frame: []
    property var _freqs: []
    property string _section: ""
    Process {
        id: procs
        running: root._procs
        command: ["setpriv", "--pdeathsig", "TERM", "--", "sh", "-c",
                  "while :; do echo '#stat'; cat /proc/[0-9]*/stat 2>/dev/null; echo '#freq'; cat /sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_cur_freq 2>/dev/null; echo '#end'; sleep 2; done"]
        onRunningChanged: if (!running) { root._prevTicks = {}; root._prevAt = 0; }
        stdout: SplitParser {
            onRead: line => {
                if (line === "#stat") { root._section = "stat"; root._frame = []; root._freqs = []; }
                else if (line === "#freq") root._section = "freq";
                else if (line === "#end") { root._section = ""; root._rank(); }
                else if (root._section === "stat") root._frame.push(line);
                else if (root._section === "freq") root._freqs.push(parseInt(line) || 0);
            }
        }
    }
    function _rank() {
        const now = Date.now(), dt = (now - _prevAt) / 1000, n = Math.max(1, threads);
        const ticks = {}, cpuBy = {}, memBy = {}, count = {};
        for (const l of _frame) {
            const a = l.indexOf("("), b = l.lastIndexOf(")");
            if (a < 0 || b < a) continue;
            const pid = l.slice(0, a).trim(), name = l.slice(a + 1, b), f = l.slice(b + 2).split(" ");
            // after the name: state ppid … utime (11) stime (12) … rss (21), in pages
            const t = Number(f[11]) + Number(f[12]), rss = Number(f[21]) * 4096;
            ticks[pid] = t;
            count[name] = (count[name] || 0) + 1;
            if (rss > 0) { const m = memBy[name] || (memBy[name] = { name: name, count: 0, v: 0 }); m.v += rss; }
            if (_prevAt > 0 && pid in _prevTicks) {
                const d = (t - _prevTicks[pid]) / 100 / dt / n;          // USER_HZ = 100
                if (d > 0) { const c = cpuBy[name] || (cpuBy[name] = { name: name, count: 0, v: 0 }); c.v += d; }
            }
        }
        for (const k in cpuBy) cpuBy[k].count = count[k];
        for (const k in memBy) memBy[k].count = count[k];
        if (_prevAt > 0) topCpu = Object.values(cpuBy).sort((x, y) => y.v - x.v).slice(0, 5);
        topMem = Object.values(memBy).sort((x, y) => y.v - x.v).slice(0, 5);
        _prevTicks = ticks; _prevAt = now;
        if (_freqs.length) cpuMhz = _freqs.reduce((x, y) => x + y, 0) / _freqs.length / 1000;
    }

    // ── disks: the root filesystem's space; with detail, every local filesystem (one line per device) ──
    property var mounts: []         // [{at, used, size}] bytes, the system disk first
    Process {
        id: df
        command: ["df", "-P", "-B1", "-l", "-x", "tmpfs", "-x", "devtmpfs", "-x", "squashfs", "-x", "overlay", "-x", "efivarfs", "-x", "vfat"]
        stdout: StdioCollector {
            onStreamFinished: {
                const seen = {}, out = [];
                for (const l of text.split("\n").slice(1)) {
                    const f = l.trim().split(/\s+/);
                    if (f.length < 6) continue;
                    const at = f.slice(5).join(" "), size = +f[1], used = +f[2], avail = +f[3];
                    if (at === "/") root.disk = Ui.demo ? 0.23 : used / Math.max(1, used + avail);
                    if (size < 1073741824) continue;                          // under 1 GB: not a disk worth a line
                    // btrfs subvolumes are one device mounted many times: keep its shortest path
                    if (seen[f[0]]) { if (at.length < seen[f[0]].at.length) seen[f[0]].at = at; continue; }
                    seen[f[0]] = { at: at, used: used, size: used + avail };
                    out.push(seen[f[0]]);
                }
                out.sort((a, b) => (a.at === "/" ? -1 : b.at === "/" ? 1 : a.at.localeCompare(b.at)));
                root.mounts = Ui.demo ? [{ at: "/", used: 0.23 * 1e12, size: 1e12 }] : out;
            }
        }
    }
    // traffic: whole disks only (no partitions, loop, zram); busy = the share of time a disk spent on I/O
    property real diskRead: 0       // bytes per second
    property real diskWrite: 0
    property real diskBusy: 0       // 0…1, the busiest disk
    property var _lastIo: null
    FileView {
        id: diskstats
        path: "/proc/diskstats"; blockLoading: true; printErrors: false
        onLoaded: {
            const now = Date.now(), cur = {};
            let r = 0, w = 0;
            for (const l of text().split("\n")) {
                const f = l.trim().split(/\s+/);
                if (f.length < 14 || !/^(nvme\d+n\d+|sd[a-z]+|vd[a-z]+|xvd[a-z]+|hd[a-z]+|mmcblk\d+)$/.test(f[2])) continue;
                cur[f[2]] = { r: +f[5], w: +f[9], busy: +f[12] };
            }
            const p = root._lastIo;
            if (p && now > p.at) {
                const ms = now - p.at;
                let busy = 0;
                for (const k in cur) {
                    if (!p.d[k]) continue;
                    r += (cur[k].r - p.d[k].r) * 512; w += (cur[k].w - p.d[k].w) * 512;
                    busy = Math.max(busy, (cur[k].busy - p.d[k].busy) / ms);
                }
                root.diskRead = Math.max(0, r / ms * 1000); root.diskWrite = Math.max(0, w / ms * 1000);
                root.diskBusy = Math.max(0, Math.min(1, busy));
                root.diskHist = root._push(root.diskHist, root.diskBusy);
            }
            root._lastIo = { at: now, d: cur };
        }
    }

    // ── graphics: nvidia-smi if there is one (the first card), else the first card with gpu_busy_percent ──
    property string gpuName: ""
    property real vramUsed: -1      // bytes, −1 when unknown
    property real vramTotal: -1
    property real gpuPower: -1      // W
    property real gpuPowerMax: -1
    property int gpuClock: -1       // MHz
    property int gpuClockMax: -1
    property int gpuFan: -1         // %
    property var gpuProcs: []       // [{name, count, v}] v: video memory in bytes (NVIDIA, detail)
    property bool _nvidia: true                     // until nvidia-smi fails to start
    Process {
        id: smi
        running: root.watchers > 0 && root._nvidia
        command: ["setpriv", "--pdeathsig", "TERM", "--", "nvidia-smi", "-i", "0",
                  "--query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total,power.draw,power.limit,clocks.gr,clocks.max.gr,fan.speed,name",
                  "--format=csv,noheader,nounits", "-lms", "2000"]
        property bool got: false
        onStarted: got = false
        stdout: SplitParser {
            onRead: line => {
                const s = line.split(","), f = s.map(x => parseFloat(x)), num = (i, k) => isNaN(f[i]) ? -1 : f[i] * (k || 1);
                if (isNaN(f[0])) return;
                smi.got = true;
                root.gpu = f[0] / 100;
                root.gpuHist = root._push(root.gpuHist, root.gpu);
                if (!isNaN(f[1])) root.gpuTemp = f[1];
                root.vramUsed = num(2, 1048576); root.vramTotal = num(3, 1048576);
                root.gpuPower = num(4); root.gpuPowerMax = num(5);
                root.gpuClock = Math.round(num(6)); root.gpuClockMax = Math.round(num(7)); root.gpuFan = Math.round(num(8));
                root.gpuName = s.slice(9).join(",").trim().replace(/^NVIDIA\s+/, "");
            }
        }
        onExited: if (!got && root.watchers > 0) { root._nvidia = false; findCard.running = true; }
    }
    // the processes on the card, by video memory (pmon: one sample per run). pmon names a process by its
    // command line (Chromium's GPU process is "renderD128 --cr…"), so each line gets the pid's own name after a tab
    Process {
        id: pmon
        command: ["sh", "-c", "nvidia-smi pmon -c 1 -s m | while IFS= read -r l; do case $l in '#'*) echo \"$l\";; *) set -- $l; "
                  + "printf '%s\\t%s\\n' \"$l\" \"$(cat /proc/$2/comm 2>/dev/null)\";; esac; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                let head = null;
                const by = {};
                for (const l of text.split("\n")) {
                    if (l.startsWith("# gpu") || l.startsWith("#gpu")) { head = l.slice(1).trim().split(/\s+/); continue; }
                    if (!head || l.startsWith("#") || !l.trim()) continue;
                    const tab = l.indexOf("\t"), comm = tab >= 0 ? l.slice(tab + 1).trim() : "";
                    const f = (tab >= 0 ? l.slice(0, tab) : l).trim().split(/\s+/), fb = parseFloat(f[head.indexOf("fb")]), ci = head.indexOf("command");
                    if (isNaN(fb) || ci < 0) continue;
                    const name = comm || (f[ci] || "?").split("/").pop();
                    const g = by[name] || (by[name] = { name: name, count: 0, v: 0 });
                    g.count++; g.v += fb * 1048576;
                }
                root.gpuProcs = Object.values(by).sort((a, b) => b.v - a.v).slice(0, 5);
            }
        }
    }
    property string _gpuFile: ""
    readonly property string _gpuDir: _gpuFile ? _gpuFile.replace(/\/gpu_busy_percent$/, "") : ""
    property string _gpuHwmon: ""
    Process {
        id: findCard
        command: ["sh", "-c", "f=$(ls /sys/class/drm/card*/device/gpu_busy_percent 2>/dev/null | head -1); echo \"$f\"; [ -n \"$f\" ] && ls -d \"${f%/*}\"/hwmon/hwmon* 2>/dev/null | head -1"]
        stdout: StdioCollector { onStreamFinished: { const l = text.split("\n"); root._gpuFile = (l[0] || "").trim(); root._gpuHwmon = (l[1] || "").trim(); if (root._gpuFile && !root.gpuName) root.gpuName = "Graphics"; } }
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
    FileView { id: vramUsed; path: root._gpuDir ? root._gpuDir + "/mem_info_vram_used" : ""; blockLoading: true; printErrors: false; onLoaded: root.vramUsed = parseFloat(text()) || -1 }
    FileView { id: vramTotal; path: root._gpuDir ? root._gpuDir + "/mem_info_vram_total" : ""; blockLoading: true; printErrors: false; onLoaded: root.vramTotal = parseFloat(text()) || -1 }
    FileView { id: gpuHwTemp; path: root._gpuHwmon ? root._gpuHwmon + "/temp1_input" : ""; blockLoading: true; printErrors: false; onLoaded: { const v = parseInt(text()); if (!isNaN(v)) root.gpuTemp = Math.round(v / 1000); } }
    FileView { id: gpuPower; path: root._gpuHwmon ? root._gpuHwmon + "/power1_average" : ""; blockLoading: true; printErrors: false; onLoaded: { const v = parseInt(text()); root.gpuPower = isNaN(v) ? -1 : v / 1e6; } }
}
