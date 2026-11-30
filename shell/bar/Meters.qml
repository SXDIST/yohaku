pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import qs.services

// Load meters, right of the centre: processor, graphics, memory (Settings → Bar → Load). Each is its icon,
// the last ~20 s as a small dot graph (the spectrum's look) and the number, by Prefs.barMeter. A meter turns
// the signal colour only while it has stayed at 90 % or more for three samples. A click opens the control
// centre, where the same numbers sit with the disk. Sys samples only while this is shown.
Row {
    id: root
    property bool open: false                   // the control centre is open on this screen
    spacing: Theme.px(16)
    readonly property bool any: Prefs.barCpu || Prefs.barGpu && Sys.gpu >= 0 || Prefs.barMem
    readonly property bool graph: Prefs.barMeter !== "number"
    readonly property bool number: Prefs.barMeter !== "graph"

    readonly property bool watching: Prefs.barCpu || Prefs.barGpu || Prefs.barMem
    onWatchingChanged: watching ? Sys.watch(false) : Sys.unwatch(false)
    Component.onDestruction: if (watching) Sys.unwatch(false)

    component Meter: Item {
        id: m
        property bool on: false
        property string icon: ""
        property real value: 0
        property var hist: []
        readonly property bool hot: hist.length >= 3 && hist.slice(-3).every(v => v >= 0.9)
        readonly property color tint: hot ? Theme.signal : root.open ? Theme.ink : Theme.ink2
        visible: on
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        implicitWidth: row.implicitWidth; implicitHeight: row.implicitHeight
        Row {
            id: row
            spacing: Theme.px(6)
            Icon { anchors.verticalCenter: parent.verticalCenter; name: m.icon; size: 14; color: m.tint }
            Spectrum {
                id: dots
                visible: root.graph
                anchors.verticalCenter: parent.verticalCenter
                cols: 10; rows: 5; dotSize: 2; gap: 1; off: 0.10
                // the last `cols` samples, newest on the right, spread over the 64 values the shader reads
                values: {
                    const h = m.hist.slice(-cols), pad = cols - h.length, out = [];
                    const at = k => k < pad ? 0 : h[k - pad];
                    for (let i = 0; i < 64; i++) {
                        const x = i / 63 * (cols - 1), k = Math.floor(x), f = x - k;
                        out.push(at(k) * (1 - f) + at(Math.min(k + 1, cols - 1)) * f);
                    }
                    return out;
                }
                color: m.hot ? Theme.signal : Theme.ink
            }
            Text {
                id: num
                visible: root.number
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(implicitWidth, digits.width)
                horizontalAlignment: Text.AlignRight
                text: Math.round(m.value * 100) + "%"
                color: m.tint
                font.family: Theme.fMono; font.pixelSize: Theme.px(11.5); font.weight: Font.Medium
                renderType: Text.NativeRendering
                TextMetrics { id: digits; font: num.font; text: "00%" }
            }
        }
    }

    Meter { on: Prefs.barCpu; icon: "cpu"; value: Sys.cpu; hist: Sys.cpuHist }
    Meter { on: Prefs.barGpu && Sys.gpu >= 0; icon: "gpu"; value: Sys.gpu; hist: Sys.gpuHist }
    Meter { on: Prefs.barMem; icon: "memory-stick"; value: Sys.mem; hist: Sys.memHist }
}
