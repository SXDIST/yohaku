pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs
import qs.components

// The list a choice row opens: a Panel (grain, hairline, corner ticks) that unrolls from the row's control
// (upwards when there is no room below) while its lines arrive one after another, 24 ms apart. The current
// value carries a dot in the margin; the line under the pointer or the keys is lit by one fill that slides
// from line to line. Text after "  ·  " is a quiet note on the right ("native"); numbers (scales, sizes,
// rates) are set in the mono face.
// ↑↓ move, Enter picks, Esc or a click elsewhere closes; the wheel scrolls a long list, which also filters
// as you type. Lives on the window's content item, so the page's clipping and columns do not cut it.
Item {
    id: root
    property Item anchorItem                 // the control it drops from
    property var opts: []                    // [[value, text]]
    // a long list (time zones, fonts) filters as you type: the letters show at its top
    readonly property bool long: opts.length > 14
    property string filter: ""
    readonly property var shown: {
        if (!filter) return opts;
        const w = filter.toLowerCase().split(/\s+/).filter(x => x);
        return opts.filter(o => { const t = (String(o[1]) + " " + String(o[0])).toLowerCase(); return w.every(x => t.indexOf(x) >= 0); });
    }
    onFilterChanged: { sel = 0; list.positionViewAtBeginning(); }
    property var value
    property bool open: false
    signal picked(var value)

    // "2560 × 1440  ·  native" → the text and its note
    function main(t) { const i = String(t).indexOf("  ·  "); return i < 0 ? String(t) : String(t).slice(0, i); }
    function note(t) { const i = String(t).indexOf("  ·  "); return i < 0 ? "" : String(t).slice(i + 5); }
    // a list of numbers reads best in the mono face, its digits in columns
    readonly property bool numeric: opts.length > 0 && opts.every(o => /^[\d\s.,:%×x@+\-–]*(hz|px|ms|s)?$/i.test(main(o[1]).trim()) && /\d/.test(main(o[1])))

    readonly property Item host: anchorItem && anchorItem.QsWindow.window ? anchorItem.QsWindow.window.contentItem : null
    parent: host
    anchors.fill: parent
    visible: open || panel.opacity > 0
    z: 1000

    readonly property int rowH: Theme.px(34)
    property int sel: 0
    property var pointer: null               // where the pointer last was (window coordinates)
    property int first: 0                    // the first line in view when it opened: the lines arrive from it
    property bool settled: false             // opened: lines made later (scrolling) are simply there
    function show() {
        filter = "";
        settled = false;
        sel = Math.max(0, opts.findIndex(o => String(o[0]) === String(value)));
        place();
        list.positionViewAtIndex(sel, ListView.Center);
        const rows = Math.min(opts.length, long ? 11 : 9);
        first = Math.max(0, Math.min(sel - Math.floor(rows / 2), opts.length - rows));
        open = true;
        unrolling.restart();
        keys.forceActiveFocus();
        settle.restart();
    }
    function close() { open = false; }
    Timer { id: settle; interval: Theme.mSlow + 12 * 24; onTriggered: root.settled = true }

    FontMetrics { id: fmUi; font.family: Theme.fUi; font.pixelSize: Theme.tBody }
    FontMetrics { id: fmMono; font.family: Theme.fMono; font.pixelSize: Theme.px(13) }
    FontMetrics { id: fmNote; font.family: Theme.fUi; font.pixelSize: Theme.tSmall }
    function place() {
        if (!host || !anchorItem) return;
        const p = anchorItem.mapToItem(host, 0, 0);
        // as wide as its widest line (text, gap, note), at least the control's width
        let widest = 0;
        for (const o of opts) {
            const n = note(o[1]);
            widest = Math.max(widest, (numeric ? fmMono : fmUi).advanceWidth(main(o[1])) + (n ? fmNote.advanceWidth(n) + Theme.px(28) : 0));
        }
        const w = Math.min(Theme.px(440), Math.max(Theme.px(200), anchorItem.width + Theme.px(28), widest + Theme.px(36 + 22)));
        const h = Math.min(opts.length, long ? 11 : 9) * rowH + Theme.px(12) + (long ? Theme.px(40) : 0);
        panel.width = w; panel.full = h;
        panel.x = Math.max(Theme.px(8), Math.min(host.width - w - Theme.px(8), p.x + anchorItem.width - w + Theme.px(14)));
        const below = p.y + anchorItem.height + Theme.px(8);
        panel.fromAbove = !(below + h < host.height - Theme.px(8));
        panel.topAt = panel.fromAbove ? Math.max(Theme.px(8), p.y - h - Theme.px(8)) : below;
    }

    // a click anywhere else closes it (and goes nowhere)
    MouseArea { anchors.fill: parent; enabled: root.open; onPressed: root.close(); onWheel: root.close() }

    Item {
        id: keys
        focus: root.open
        Keys.onPressed: ev => {
            if (ev.key === Qt.Key_Escape) { if (root.filter) root.filter = ""; else root.close(); }
            else if (ev.key === Qt.Key_Backspace && root.long) root.filter = root.filter.slice(0, -1);
            else if (root.long && ev.text && ev.text.length === 1 && ev.text.charCodeAt(0) >= 32 && !(ev.modifiers & Qt.ControlModifier)) root.filter += ev.text;
            else if (ev.key === Qt.Key_Down) root.sel = Math.min(root.shown.length - 1, root.sel + 1);
            else if (ev.key === Qt.Key_Up) root.sel = Math.max(0, root.sel - 1);
            else if (ev.key === Qt.Key_Home) root.sel = 0;
            else if (ev.key === Qt.Key_End) root.sel = root.shown.length - 1;
            else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter || (ev.key === Qt.Key_Space && !root.long)) {
                if (root.shown.length) root.picked(root.shown[root.sel][0]);
                root.close();
            }
            else return;
            list.positionViewAtIndex(root.sel, ListView.Contain);
            ev.accepted = true;
        }
        onActiveFocusChanged: if (!activeFocus && root.open) root.close()
    }

    Panel {
        id: panel
        property bool fromAbove: false
        property real topAt: 0                 // where the unrolled panel's top edge sits
        property real full: 0                // its unrolled height
        // unrolls from the control's side: the far edge (and its two ticks) travels out, the lines stay put
        // (closing leaves it unrolled and only fades)
        property real unroll: 0
        NumberAnimation on unroll { id: unrolling; running: false; from: 0; to: 1; duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph }
        height: Math.max(Theme.tick * 2 + 2, Math.round(full * unroll))
        y: fromAbove ? topAt + full - height : topAt
        // leaving: a quick fade and a small slip back towards the control
        opacity: root.open ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: root.open ? 0 : Theme.mFast; easing.type: Easing.OutCubic } }
        transform: Translate { y: root.open ? 0 : (panel.fromAbove ? Theme.px(4) : -Theme.px(4)); Behavior on y { NumberAnimation { duration: Theme.mFast; easing.type: Easing.OutCubic } } }
        // clicks and the wheel on the panel stay on it: at either end of the list the ListView lets the
        // wheel through, and the backdrop below would take it as "elsewhere" and close the list
        MouseArea { anchors.fill: parent; onWheel: ev => ev.accepted = true }

        // the content at its unrolled place, whatever the panel's height on the way (cut inside the
        // border: the ticks sit a pixel outside the panel and must not be cut)
        Item {
            anchors.fill: parent; anchors.margins: 1
            clip: true
            Item {
                id: body
                x: -1; width: panel.width; height: panel.full
                y: (panel.fromAbove ? panel.height - panel.full : 0) - 1

                // the filter: what was typed, or how to start
                Item {
                    id: filterLine
                    visible: root.long
                    x: Theme.px(6); y: Theme.px(6); width: parent.width - Theme.px(12); height: visible ? Theme.px(36) : 0
                    Icon { x: Theme.px(10); anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 14; color: root.filter ? Theme.ink : Theme.ink3 }
                    Text {
                        x: Theme.px(34); width: parent.width - x - Theme.px(10); anchors.verticalCenter: parent.verticalCenter
                        text: root.filter || "Type to filter " + root.opts.length
                        color: root.filter ? Theme.ink : Theme.ink3; elide: Text.ElideLeft
                        font.family: Theme.fUi; font.pixelSize: Theme.tBody
                    }
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink4 }
                }
                Text {
                    visible: root.long && !root.shown.length
                    anchors.centerIn: parent
                    text: "Nothing matches"
                    color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(13)
                }
                ScrollList {
                    id: list
                    anchors { fill: parent; margins: Theme.px(6); topMargin: Theme.px(6) + filterLine.height }
                    clip: true
                    notch: root.rowH * 3
                    model: root.shown
                    currentIndex: root.sel
                    // one fill for the lit line that slides to the next one (keys and pointer alike)
                    highlightFollowsCurrentItem: false
                    highlight: Rectangle {
                        width: list.width; height: root.rowH
                        y: list.currentItem ? list.currentItem.y : 0
                        color: Theme.hover
                        // comes in with the line it lights, not before the lines
                        opacity: 0
                        SequentialAnimation on opacity {
                            PauseAnimation { duration: Math.round((30 + Math.min(10, Math.max(0, root.sel - root.first)) * 24) * Theme._m) }
                            NumberAnimation { to: 1; duration: Theme.mBase; easing.type: Easing.OutCubic }
                        }
                        Behavior on y { enabled: root.settled; NumberAnimation { duration: Theme.mFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
                        // a short bone stroke at the margin, as the launcher marks its line
                        Rectangle { width: 1; height: Theme.px(14); anchors.verticalCenter: parent.verticalCenter; color: Theme.ink }
                    }
                    delegate: Item {
                        id: it
                        required property var modelData
                        required property int index
                        readonly property bool on: String(modelData[0]) === String(root.value)
                        readonly property bool lit: root.sel === index
                        readonly property string n: root.note(modelData[1])
                        width: list.width; height: root.rowH
                        Arrive { on: !root.settled; delay: 30 + Math.min(10, Math.max(0, it.index - root.first)) * 24 }
                        // the current value: one dot in the margin
                        Rectangle {
                            x: Theme.px(14); anchors.verticalCenter: parent.verticalCenter
                            width: Theme.px(4); height: width
                            color: Theme.ink
                            visible: it.on
                        }
                        Text {
                            id: label
                            x: Theme.px(30); anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, parent.width - x - Theme.px(14) - (noteText.visible ? noteText.implicitWidth + Theme.px(16) : 0))
                            text: root.main(it.modelData[1]); elide: Text.ElideRight
                            color: it.on || it.lit ? Theme.ink : Theme.ink2
                            Behavior on color { ColorAnimation { duration: Theme.mFast } }
                            font.family: root.numeric ? Theme.fMono : Theme.fUi
                            font.pixelSize: root.numeric ? Theme.px(13) : Theme.tBody
                            font.weight: it.on ? Font.Medium : Font.Normal
                        }
                        Text {
                            id: noteText
                            visible: it.n !== ""
                            anchors { right: parent.right; rightMargin: Theme.px(14); verticalCenter: parent.verticalCenter }
                            text: it.n
                            color: it.lit ? Theme.ink2 : Theme.ink3
                            font.family: Theme.fUi; font.pixelSize: Theme.tSmall
                        }
                        MouseArea {
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            // only a pointer that really moves lights a line: lines that slide under a still
                            // pointer (filtering, scrolling) must not take the keys' place
                            onPositionChanged: m => {
                                const p = mapToItem(null, m.x, m.y);
                                if (root.pointer && (p.x !== root.pointer.x || p.y !== root.pointer.y)) root.sel = it.index;
                                root.pointer = p;
                            }
                            onClicked: { root.picked(it.modelData[0]); root.close(); }
                        }
                    }
                }
                // more below / above: a hairline that shows where the list is
                Rectangle {
                    visible: list.contentHeight > list.height
                    x: parent.width - Theme.px(4); width: 1
                    y: list.y + list.visibleArea.yPosition * list.height; height: list.visibleArea.heightRatio * list.height
                    color: Theme.ink3
                }
            }
        }
    }
}
