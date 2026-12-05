pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import qs.services

// Load meters, right of the centre: processor, graphics, memory, disk (Settings → Bar → Load). Each is its
// icon, the last ~20 s as a small dot graph (the spectrum's look) and the number, by Prefs.barMeter. The
// disk's number is the system disk's space in use, its graph how busy the disks were. A meter turns the
// signal colour only while it has stayed at 90 % or more for three samples (the disk: while it is 90 % full).
// A click on a meter opens the Load panel at its page (load/Load.qml); an underline marks the one open.
// Sys samples only while this is shown.
Row {
    id: root
    property var win: null                      // the bar's PanelWindow; null in Settings' preview
    property bool preview: false
    property bool hidden: false                 // a fullscreen window covers the bar: nothing is sampled for it
    spacing: Theme.px(16)
    readonly property bool any: Prefs.barCpu || Prefs.barGpu && Sys.gpu >= 0 || Prefs.barMem || Prefs.barStorage
    readonly property bool graph: Prefs.barMeter !== "number"
    readonly property bool number: Prefs.barMeter !== "graph"
    // the Load panel is open on this bar's screen, at which page
    readonly property string openPage: !!win && Ui.open === "load" && Ui.screen === win.screen ? Ui.load : ""

    readonly property bool watching: (Prefs.barCpu || Prefs.barGpu || Prefs.barMem) && !hidden
    onWatchingChanged: watching ? Sys.watch(false) : Sys.unwatch(false)
    readonly property bool watchingDisk: Prefs.barStorage && !hidden
    onWatchingDiskChanged: watchingDisk ? Sys.watch("io") : Sys.unwatch("io")
    Component.onCompleted: { if (watching) Sys.watch(false); if (watchingDisk) Sys.watch("io"); }
    Component.onDestruction: { if (watching) Sys.unwatch(false); if (watchingDisk) Sys.unwatch("io"); }

    component Meter: Item {
        id: m
        property string kind: ""
        property bool on: false
        property string icon: ""
        property real value: 0
        property var hist: []
        property bool hot: hist.length >= 3 && hist.slice(-3).every(v => v >= 0.9)
        readonly property bool open: root.openPage === kind
        readonly property color tint: hot ? Theme.signal : open ? Theme.ink : Theme.ink2
        visible: on
        height: Theme.barH
        implicitWidth: row.implicitWidth
        Row {
            id: row
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.px(6)
            Icon { anchors.verticalCenter: parent.verticalCenter; name: m.icon; size: 14; color: m.tint }
            Spectrum {
                id: dots
                visible: root.graph
                anchors.verticalCenter: parent.verticalCenter
                cols: 10; rows: 5; dotSize: 2; gap: 1; off: 0.10
                // the last `cols` samples, newest on the right, spread over the 64 values the shader reads
                values: {
                    if (!root.graph) return [];           // numbers only: no graph to feed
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
        MouseArea {
            anchors.fill: parent; anchors.leftMargin: -root.spacing / 2; anchors.rightMargin: -root.spacing / 2
            enabled: !root.preview && !!root.win
            cursorShape: Qt.PointingHandCursor
            onClicked: { if (Ui.screen !== root.win.screen) { Ui.load = m.kind; Ui.show("load"); } else Ui.toggleLoad(m.kind); }
        }
        // open: an underline on the bar's edge, like the clock's and the cluster's
        Rectangle {
            y: Theme.barBottom ? 0 : parent.height - 1; x: -Theme.px(4)
            width: parent.width + Theme.px(8); height: 1; color: Theme.ink
            opacity: m.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.mBase } }
        }
    }

    Meter { kind: "cpu"; on: Prefs.barCpu; icon: "cpu"; value: Sys.cpu; hist: Sys.cpuHist }
    Meter { kind: "gpu"; on: Prefs.barGpu && Sys.gpu >= 0; icon: "gpu"; value: Sys.gpu; hist: Sys.gpuHist }
    Meter { kind: "mem"; on: Prefs.barMem; icon: "memory-stick"; value: Sys.mem; hist: Sys.memHist }
    Meter { kind: "disk"; on: Prefs.barStorage; icon: "hard-drive"; value: Sys.disk; hist: Sys.diskHist; hot: Sys.disk >= 0.9 }
}
