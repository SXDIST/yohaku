pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Spectrum from cava (raw ASCII output): 64 bands on a log axis from 20 Hz to 20 kHz, the same axis the
// equalizer draws on. Mono (both channels averaged): stereo would give 32 bands per channel, the left one
// mirrored, which does not fit the axis. cava runs only while something shows the spectrum (`watch()` / `unwatch()`) and
// music plays; `fast` (the player is open) asks for 60 fps. The bar gets 20: each frame redraws the whole
// bar window, and 30 fps cost ~4 % CPU against ~2.4 % at 20 (measured, 2×20 s each), with no visible
// difference on a 5×4 dot matrix.
Singleton {
    id: root
    readonly property int bands: 64
    property var values: _zero()
    property var peaks: _zero()

    property int watchers: 0
    property int fastWatchers: 0
    function watch(fast) { watchers++; if (fast) fastWatchers++; }
    function unwatch(fast) { watchers = Math.max(0, watchers - 1); if (fast) fastWatchers = Math.max(0, fastWatchers - 1); }

    // resting while a game has focus and no panel is open (Settings → Games)
    readonly property bool want: watchers > 0 && Media.playing && !Games.calm
    readonly property int fps: fastWatchers > 0 ? 60 : Prefs.barVizFps     // the bar's: Settings → Music
    onWantChanged: if (!want) { values = _zero(); peaks = _zero(); }

    function _zero() { const a = []; for (let i = 0; i < 64; i++) a.push(0); return a; }

    // dev stand: YOHAKU_CAVA_FIFO=/path reads raw 16-bit stereo 44.1 kHz from a pipe instead of PipeWire
    readonly property string fifo: Ui.dev ? Quickshell.env("YOHAKU_CAVA_FIFO") || "" : ""
    readonly property string input: fifo ? `method = fifo\nsource = ${fifo}\nsample_rate = 44100` : "method = pipewire\nsource = auto"
    readonly property string config: `[general]
bars = 64
framerate = ${fps}
autosens = 1
lower_cutoff_freq = 20
higher_cutoff_freq = 20000
sleep_timer = 1
[input]
${input}
[output]
method = raw
raw_target = /dev/stdout
data_format = ascii
ascii_max_range = 1000
bar_delimiter = 59
frame_delimiter = 10
channels = mono
mono_option = average
[smoothing]
noise_reduction = 70
`

    Process {
        id: proc
        running: root.want
        // the config goes through a file in the cache dir; changing fps restarts cava with the new one.
        // pdeathsig: if the shell dies, cava goes with it instead of running on as an orphan
        command: ["sh", "-c", 'printf "%s" "$1" > "$2" && exec setpriv --pdeathsig TERM -- cava -p "$2"', "sh", root.config, Quickshell.cachePath("cava.conf")]
        onCommandChanged: if (running) { running = false; Qt.callLater(() => running = Qt.binding(() => root.want)); }
        stdout: SplitParser {
            onRead: line => {
                const parts = line.split(";");
                if (parts.length < 64) return;
                const v = new Array(64), p = root.peaks.slice();
                const fall = 0.72 / root.fps;          // peaks fall at the same speed at any frame rate
                for (let i = 0; i < 64; i++) {
                    const x = Math.min(1, (parseInt(parts[i]) || 0) / 1000);
                    v[i] = x;
                    p[i] = Math.max(x, p[i] - fall);
                }
                root.values = v;
                root.peaks = p;
            }
        }
    }
}
