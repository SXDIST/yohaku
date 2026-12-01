pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// Load: drops from the bar's meters, one page each for the processor, graphics, memory and disk (Ui.load:
// the meter clicked). The number now beside the last two minutes, what it is made of, and who uses it most.
// Lives only while open; while it shows a page, Sys samples that page's extras (Sys.detail).
//
//   Esc close · ←→ or Tab: pages · 1–4: a page
Lazy {
    id: lazy
    exitMs: Math.round(700 * Theme._m) + Theme.mSlow     // the close plays the open backwards (components/Reverse)
    required property var bar
    property Item from: null            // the bar's meters: the panel drops under them
    want: Ui.open === "load" && Ui.screen === bar.screen

    PanelWindow {
        id: win
        screen: lazy.bar.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Normal
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "yohaku-load"
        // closing takes about as long as opening: the keyboard and the pointer go back at once
        WlrLayershell.keyboardFocus: panel.leaving ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
        mask: panel.leaving ? passThrough : null
        property Region passThrough: Region {}

        // off the panel = outside: close (see control/Control.qml for why this is a full-screen layer)
        MouseArea { anchors.fill: parent; onClicked: Ui.close() }

        Component.onCompleted: Sys.watch(true)
        Component.onDestruction: { Sys.unwatch(true); Sys.detail = ""; }

        readonly property var tabs: [
            { key: "cpu", text: "Processor" },
            { key: "gpu", text: "Graphics" },
            { key: "mem", text: "Memory" },
            { key: "disk", text: "Disk" }
        ].filter(t => t.key !== "gpu" || Sys.gpu >= 0 || Sys.gpuName !== "")
        readonly property string page: tabs.some(t => t.key === Ui.load) ? Ui.load : "cpu"
        function step(d) {
            const i = tabs.findIndex(t => t.key === win.page);
            Ui.load = tabs[(i + d + tabs.length) % tabs.length].key;
        }
        // the extras of the page shown (per-thread load, processes, video memory, disks); "" again once closed
        Binding { target: Sys; property: "detail"; value: win.page }

        // ── words and numbers
        function gb(b) {
            const g = b / 1073741824;
            return g >= 1000 ? (g / 1024).toFixed(1) + " TB" : g >= 100 ? Math.round(g) + " GB" : g.toFixed(1) + " GB";
        }
        function size(b) { return b >= 1073741824 ? gb(b) : Math.round(b / 1048576) + " MB"; }
        function rate(b) {
            return b >= 1048576 * 100 ? Math.round(b / 1048576) + " MB/s" : b >= 1048576 ? (b / 1048576).toFixed(1) + " MB/s"
                 : b >= 1024 ? Math.round(b / 1024) + " KB/s" : "0 KB/s";
        }
        function pct(v) { return Math.round(v * 100) + "%"; }
        function hot(h) { return h.length >= 3 && h.slice(-3).every(v => v >= 0.9); }
        function ranked(list, text) {
            const top = list.length ? list[0].v : 0;
            return list.map(p => ({ name: p.name, count: p.count, v: text(p.v), f: top > 0 ? p.v / top : 0 }));
        }

        // what a page shows (LoadPage's properties)
        function dataFor(p) {
            const S = Sys;
            if (p === "gpu") return {
                number: S.gpu < 0 ? "—" : Math.round(S.gpu * 100), unit: S.gpu < 0 ? "" : "%",
                caption: S.gpuName, hist: S.gpuHist, hot: hot(S.gpuHist),
                facts: [
                    { k: "Temperature", v: S.gpuTemp < 0 ? "—" : S.gpuTemp + "°", f: S.gpuTemp < 0 ? undefined : S.gpuTemp / 100 },
                    { k: "Video memory", v: S.vramTotal > 0 ? gb(S.vramUsed) + " / " + gb(S.vramTotal) : "—", f: S.vramTotal > 0 ? S.vramUsed / S.vramTotal : undefined },
                    { k: "Power", v: S.gpuPower < 0 ? "—" : Math.round(S.gpuPower) + (S.gpuPowerMax > 0 ? " / " + Math.round(S.gpuPowerMax) : "") + " W", f: S.gpuPowerMax > 0 ? S.gpuPower / S.gpuPowerMax : undefined },
                    { k: "Clock", v: S.gpuClock < 0 ? "—" : S.gpuClock + (S.gpuClockMax > 0 ? " / " + S.gpuClockMax : "") + " MHz", f: S.gpuClockMax > 0 ? S.gpuClock / S.gpuClockMax : undefined }
                ].concat(S.gpuFan >= 0 ? [{ k: "Fan", v: S.gpuFan + "%", f: S.gpuFan / 100 }] : []),
                cores: [],
                listTitle: S._nvidia ? "Video memory by app" : "", rows: ranked(S.gpuProcs, v => size(v)), empty: "Nothing on the card."
            };
            if (p === "mem") return {
                number: Math.round(S.mem * 100), unit: "%",
                caption: gb(S.memUsed) + " of " + gb(S.memTotal), hist: S.memHist, hot: hot(S.memHist),
                facts: [
                    { k: "In use", v: gb(S.memUsed), f: S.memTotal > 0 ? S.memUsed / S.memTotal : 0 },
                    { k: "Available", v: gb(S.memAvail) },
                    { k: "Cache", v: gb(Math.max(0, S.memCached)), f: S.memTotal > 0 ? Math.max(0, S.memCached) / S.memTotal : 0 },
                    { k: "Swap", v: S.swapTotal > 0 ? gb(S.swapUsed) + " / " + gb(S.swapTotal) : "None", f: S.swapTotal > 0 ? S.swapUsed / S.swapTotal : undefined }
                ],
                cores: [],
                listTitle: "Largest", rows: ranked(S.topMem, v => size(v)), empty: "Counting…"
            };
            if (p === "disk") {
                const root = S.mounts.find(m => m.at === "/");
                return {
                    number: Math.round(S.disk * 100), unit: "%",
                    caption: root ? gb(root.used) + " of " + gb(root.size) : "System disk", hist: S.diskHist, hot: S.disk >= 0.9,
                    graphNote: "activity · 2 min",
                    facts: [
                        { k: "Read", v: rate(S.diskRead) },
                        { k: "Write", v: rate(S.diskWrite) },
                        { k: "Busy", v: pct(S.diskBusy), f: S.diskBusy },
                        { k: "Free", v: root ? gb(root.size - root.used) : "—" }
                    ],
                    cores: [],
                    listTitle: "Disks", empty: "No local disks.",
                    rows: S.mounts.map(m => ({ name: m.at, count: 0, v: gb(m.used) + " / " + gb(m.size), f: m.size > 0 ? m.used / m.size : 0 }))
                };
            }
            return {
                number: Math.round(S.cpu * 100), unit: "%",
                caption: S.cpuName, hist: S.cpuHist, hot: hot(S.cpuHist),
                facts: [
                    { k: "Clock", v: S.cpuMhz > 0 ? (S.cpuMhz / 1000).toFixed(2) + " GHz" : "—", f: S.cpuMaxMhz > 0 && S.cpuMhz > 0 ? S.cpuMhz / S.cpuMaxMhz : undefined },
                    { k: "Temperature", v: S.cpuTemp < 0 ? "—" : S.cpuTemp + "°", f: S.cpuTemp < 0 ? undefined : S.cpuTemp / 100 },
                    { k: "Load average", v: [S.loadAvg1, S.loadAvg5, S.loadAvg15].map(v => v.toFixed(2)).join("  ") },
                    { k: "Up", v: S.uptimeText.replace(/^up /, "") }
                ],
                cores: S.cores,
                listTitle: "Busiest", rows: ranked(S.topCpu, v => (v * 100 < 10 ? (v * 100).toFixed(1) : Math.round(v * 100)) + "%"), empty: "Counting…"
            };
        }

        Panel {
            id: panel
            leaving: !lazy.shown
            // under the meters, centred on them as far as the screen allows; at the right edge without them
            x: {
                const f = lazy.from, w = parent.width;
                if (!f || !f.visible) return w - width - Theme.s4;
                const c = f.mapToItem(null, f.width / 2, 0).x;
                return Math.round(Math.max(Theme.s4, Math.min(w - width - Theme.s4, c - width / 2)));
            }
            y: Theme.barBottom ? parent.height - height - Theme.s2 : Theme.s2
            width: Theme.px(480)
            height: head.height + body.height
            Behavior on height { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
            clip: true
            focus: true
            Component.onCompleted: forceActiveFocus()
            MouseArea { anchors.fill: parent }       // clicks on the panel stay on the panel

            opacity: panel.gone ? 0 : 1
            transform: Translate { y: panel.gone ? (Theme.barBottom ? Theme.s2 : -Theme.s2) : 0; Behavior on y { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } } }
            Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }

            Keys.onPressed: ev => {
                if (ev.key === Qt.Key_Escape) Ui.close();
                else if (ev.key === Qt.Key_Right || ev.key === Qt.Key_Tab) win.step(1);
                else if (ev.key === Qt.Key_Left || ev.key === Qt.Key_Backtab) win.step(-1);
                else if (ev.key >= Qt.Key_1 && ev.key < Qt.Key_1 + win.tabs.length) Ui.load = win.tabs[ev.key - Qt.Key_1].key;
                else return;
                ev.accepted = true;
            }

            // ── header: the pages, the one shown underlined
            Item {
                id: head
                width: parent.width; height: Theme.px(48)
                Row {
                    id: tabRow
                    x: Theme.px(24); height: parent.height
                    spacing: Theme.px(22)
                    Repeater {
                        id: tabRep
                        model: win.tabs
                        Item {
                            id: tab
                            required property var modelData
                            required property int index
                            readonly property bool on: win.page === modelData.key
                            width: word.implicitWidth; height: tabRow.height
                            // the words type themselves as the panel drops (components/TypeOn, the OSD's way)
                            TypeOn {
                                id: word
                                anchors.verticalCenter: parent.verticalCenter
                                label: true; to: tab.modelData.text; delay: 60 + tab.index * 70; step: 28
                                color: tab.on ? Theme.ink : tabHit.containsMouse ? Theme.ink2 : Theme.ink3
                                Behavior on color { ColorAnimation { duration: Theme.mFast } }
                            }
                            MouseArea {
                                id: tabHit
                                anchors.fill: parent; anchors.leftMargin: -Theme.px(8); anchors.rightMargin: -Theme.px(8)
                                hoverEnabled: true
                                cursorShape: tab.on ? Qt.ArrowCursor : Qt.PointingHandCursor
                                onClicked: Ui.load = tab.modelData.key
                            }
                        }
                    }
                }
                // the underline slides to the page shown
                Rectangle {
                    readonly property Item cur: { tabRep.count; const i = win.tabs.findIndex(t => t.key === win.page); return i >= 0 ? tabRep.itemAt(i) : null; }
                    visible: !!cur
                    x: tabRow.x + (cur ? cur.x : 0); width: cur ? cur.width : 0
                    y: parent.height - 1; height: 1; color: Theme.ink
                    Behavior on x { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
                    Behavior on width { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink4; z: -1 }
            }

            // ── the page: a quick fade between pages; the first one's lines arrive one after another
            Item {
                id: body
                y: head.height
                width: parent.width; height: sheet.implicitHeight
                property bool first: true
                property string showing: win.page
                Connections {
                    target: win
                    function onPageChanged() { body.first = false; swap.restart(); }
                }
                SequentialAnimation {
                    id: swap
                    NumberAnimation { target: sheet; property: "opacity"; to: 0; duration: Theme.mFast; easing.type: Easing.OutCubic }
                    ScriptAction { script: body.showing = win.page }
                    NumberAnimation { target: sheet; property: "opacity"; to: 1; duration: Theme.mBase; easing.type: Easing.OutCubic }
                }
                LoadPage {
                    id: sheet
                    width: parent.width
                    // the page fading out keeps its own numbers until the new one comes in
                    readonly property var d: win.dataFor(body.showing)
                    arrive: body.first
                    number: String(d.number); unit: d.unit; caption: d.caption || ""; hot: d.hot
                    hist: d.hist; graphNote: d.graphNote || "2 min"
                    facts: d.facts; cores: d.cores
                    listTitle: d.listTitle; rows: d.rows; empty: d.empty
                }
            }
        }
    }
}
