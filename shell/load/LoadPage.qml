pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components

// One page of the Load panel: the number now beside the last two minutes as dots (the bar's meter, larger),
// a few facts in two columns, the threads one by one (processor only), then who uses it most (or the disks).
// Everything is handed in by Load.qml; this only lays it out.
Column {
    id: root
    property string number: ""
    property string unit: ""
    property string caption: ""
    property bool hot: false            // the number in the signal colour
    property var hist: []               // 0…1, oldest first
    property string graphNote: "2 min"
    property var facts: []              // [{k, v, f}] f: 0…1 or undefined (no bar)
    property var cores: []              // 0…1 each; empty: no strip
    property string listTitle: ""
    property var rows: []               // [{name, count, v, f}]
    property string empty: ""           // the list's one quiet line when there is nothing in it
    property bool arrive: true          // the first page of an opening: lines come in one after another

    readonly property int pad: Theme.px(24)
    width: parent ? parent.width : 0
    bottomPadding: Theme.px(14)

    // ── the number and its graph
    Item {
        width: root.width; height: Theme.px(92)
        Arrive { on: root.arrive; delay: 120 }
        Column {
            id: big
            x: root.pad; y: Theme.px(20)
            width: Theme.px(150)
            Row {
                Text {
                    id: num
                    text: root.number
                    color: root.hot ? Theme.signal : Theme.ink
                    Behavior on color { ColorAnimation { duration: Theme.mBase } }
                    font.family: Theme.fMono; font.pixelSize: Theme.px(34); font.weight: Font.Light
                }
                Text { anchors.baseline: num.baseline; leftPadding: 3; text: root.unit; color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tSmall }
            }
            Text {
                topPadding: Theme.px(4)
                width: parent.width
                elide: Text.ElideRight
                text: root.caption
                color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.tSmall
            }
        }
        Spectrum {
            id: graph
            anchors { right: parent.right; rightMargin: root.pad; bottom: parent.bottom; bottomMargin: Theme.px(16) }
            cols: Math.floor((root.width - root.pad * 2 - big.width - Theme.px(12) + 1) / 3); rows: 14
            dotSize: 2; gap: 1; off: 0.10
            color: root.hot ? Theme.signal : Theme.ink
            // two minutes, newest on the right; an empty start stays dark
            values: {
                const n = 60, h = root.hist.slice(-n), pad = n - h.length, out = [];
                for (let i = 0; i < 64; i++) {
                    const x = i / 63 * (n - 1), k = Math.floor(x), f = x - k;
                    const at = j => j < pad ? 0 : h[j - pad];
                    out.push(at(k) * (1 - f) + at(Math.min(k + 1, n - 1)) * f);
                }
                return out;
            }
        }
        Text {
            anchors { right: graph.right; bottom: graph.top; bottomMargin: Theme.px(5) }
            text: root.graphNote
            color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.tLabel
            renderType: Text.NativeRendering
        }
    }

    // ── facts, two to a line
    Item {
        width: root.width; height: grid.height + Theme.px(4)
        Arrive { on: root.arrive; delay: 180 }
        Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
        Grid {
            id: grid
            x: root.pad; y: 1
            columns: 2; columnSpacing: Theme.px(28)
            Repeater {
                model: root.facts
                Column {
                    id: fact
                    required property var modelData
                    width: (root.width - root.pad * 2 - Theme.px(28)) / 2
                    topPadding: Theme.px(14); bottomPadding: Theme.px(4)
                    Label { text: fact.modelData.k }
                    Text {
                        topPadding: Theme.px(5)
                        width: parent.width; elide: Text.ElideRight
                        text: fact.modelData.v
                        color: Theme.ink; font.family: Theme.fMono; font.pixelSize: Theme.px(13)
                        renderType: Text.NativeRendering
                    }
                    Item {      // kept without a bar too, so the lines of the grid stay even
                        width: parent.width; height: Theme.px(9)
                        opacity: fact.modelData.f !== undefined ? 1 : 0
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink4 }
                        Rectangle {
                            anchors.bottom: parent.bottom; height: 1; color: Theme.ink2
                            width: parent.width * Math.max(0, Math.min(1, fact.modelData.f || 0))
                            Behavior on width { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }
        }
    }

    // ── each thread (processor): a short dot column apiece
    Item {
        visible: root.cores.length > 0
        width: root.width; height: Theme.px(14 + 16 + 14) + strip.height
        Arrive { on: root.arrive; delay: 240 }
        Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
        Label { x: root.pad; y: Theme.px(14); text: "Threads" }
        Row {
            id: strip
            x: root.pad; y: Theme.px(14 + 16)
            readonly property int n: root.cores.length
            spacing: n > 24 ? Theme.px(3) : Theme.px(6)
            // as wide as fits, ten dots at most
            readonly property int each: Math.max(1, Math.min(10, Math.floor(((root.width - root.pad * 2 - (n - 1) * spacing) / Math.max(1, n) + 1) / 3)))
            Repeater {
                model: root.cores
                Spectrum {
                    required property real modelData
                    cols: strip.each; rows: 10
                    dotSize: 2; gap: 1; off: 0.10
                    values: { const o = []; for (let i = 0; i < 64; i++) o.push(modelData); return o; }
                }
            }
        }
    }

    // ── who uses it most, or the disks
    Column {
        width: root.width
        visible: root.listTitle !== ""
        Arrive { on: root.arrive; delay: 300 }
        Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
        Label { x: root.pad; topPadding: Theme.px(14); bottomPadding: Theme.px(4); text: root.listTitle }
        Text {
            visible: root.rows.length === 0
            x: root.pad; topPadding: Theme.px(6); bottomPadding: Theme.px(4)
            text: root.empty
            color: Theme.ink3; font.family: Theme.fDisplay; font.italic: true; font.pixelSize: Theme.px(15)
        }
        Repeater {
            model: root.rows
            Item {
                id: row
                required property var modelData
                x: root.pad
                width: root.width - root.pad * 2; height: Theme.px(34)
                Text {
                    id: name
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter; verticalCenterOffset: -Theme.px(1) }
                    width: Math.min(implicitWidth, parent.width - value.implicitWidth - count.implicitWidth - Theme.px(24))
                    elide: Text.ElideRight
                    text: row.modelData.name
                    color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.tBody
                }
                Text {
                    id: count
                    anchors { left: name.right; leftMargin: Theme.px(6); baseline: name.baseline }
                    visible: (row.modelData.count || 0) > 1
                    text: "×" + row.modelData.count
                    color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11)
                }
                Text {
                    id: value
                    anchors { right: parent.right; baseline: name.baseline }
                    text: row.modelData.v
                    color: Theme.ink; font.family: Theme.fMono; font.pixelSize: Theme.px(12.5)
                    renderType: Text.NativeRendering
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink5 }
                Rectangle {
                    anchors.bottom: parent.bottom; height: 1; color: Theme.ink3
                    width: parent.width * Math.max(0, Math.min(1, row.modelData.f || 0))
                    Behavior on width { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } }
                }
            }
        }
    }
}
