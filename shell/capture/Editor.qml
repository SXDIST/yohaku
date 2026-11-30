pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.components
import qs.services
import "marks.js" as M

// The screenshot editor: a window of its own (niri floats it), opened from the overlay (E), the thumbnail
// or `yohaku shot edit FILE`. Tools along the top: select, pen, marker, line, arrow, box, oval, numbers,
// text, hide (pixelate), crop; a colour, a size; turn and mirror; "hide private" finds mail addresses,
// phone and card numbers, keys and IP addresses by reading the picture and hides them. Marks stay shapes
// until the picture is copied or saved: then the paper (the picture at its own size with the marks, cropped,
// turned) is grabbed as one file. Saving a shot taken this session writes over it, any other file gets a
// new one in the screenshots folder. The work on each file stays while the shell runs (Shot.sessions).
Lazy {
    id: lazy
    want: Shot.editing
    exitMs: 0

    FloatingWindow {
        id: win
        readonly property string path: Shot.editPath
        readonly property string name: path.slice(path.lastIndexOf("/") + 1)
        title: "Screenshot — " + name
        implicitWidth: Math.round((screen ? screen.width : 1920) * 0.66)
        implicitHeight: Math.round((screen ? screen.height : 1080) * 0.74)
        minimumSize: Qt.size(Theme.px(760), Theme.px(480))
        color: Theme.base
        visible: true
        onClosed: { win.stash(); Shot.editing = false; }

        // ── the work ────────────────────────────────────────────────────
        property var marks: []
        property var crop: null                  // {x, y, w, h} of the picture; null: all of it
        property int rot: 0                      // 0 · 90 · 180 · 270
        property bool flip: false
        property var undoList: []
        property var redoList: []
        property bool dirty: false
        readonly property real iw: base.implicitWidth || 1
        readonly property real ih: base.implicitHeight || 1
        readonly property var cr: crop || { x: 0, y: 0, w: iw, h: ih }

        // ── the tools ───────────────────────────────────────────────────
        property string tool: "arrow"
        property string ink: "#e5484d"
        property int level: 1                    // size 0-2
        property int sel: -1                     // the selected mark
        property var draft: null                 // the mark being drawn
        property var cropDraft: null             // the crop being set (tool "crop")
        property int editing: -1                 // the text mark being typed
        property bool exporting: false
        property bool busy: false
        readonly property real unit: Math.max(1, Math.max(iw, ih) / 1000)
        readonly property real stroke: [2, 4, 8][level] * unit
        readonly property var inks: ["#e5484d", "#ffb224", "#46a758", "#3e63dd", "#cdc4ba", "#0b0a09"]
        readonly property var tools: [
            { id: "select", icon: "mouse-pointer-2", tip: "Select and move · V", key: Qt.Key_V },
            { id: "pen", icon: "pen-tool", tip: "Pen · P", key: Qt.Key_P },
            { id: "marker", icon: "highlighter", tip: "Marker · M", key: Qt.Key_M },
            { id: "line", icon: "minus", tip: "Line · L (Shift: 45°)", key: Qt.Key_L },
            { id: "arrow", icon: "move-up-right", tip: "Arrow · A (Shift: 45°)", key: Qt.Key_A },
            { id: "box", icon: "square", tip: "Box · B (Shift: square)", key: Qt.Key_B },
            { id: "oval", icon: "circle", tip: "Oval · O (Shift: circle)", key: Qt.Key_O },
            { id: "number", icon: "hash", tip: "Numbers · N", key: Qt.Key_N },
            { id: "text", icon: "type", tip: "Text · T", key: Qt.Key_T },
            { id: "hide", icon: "grid-3x3", tip: "Hide (pixelate) · H", key: Qt.Key_H },
            { id: "crop", icon: "crop", tip: "Crop · C (Enter applies)", key: Qt.Key_C },
        ]
        property string tip: ""
        property string toast: ""
        Timer { id: toastOff; interval: 1800; onTriggered: win.toast = "" }
        function say(t) { toast = t; toastOff.restart(); }

        // ── sessions and undo ───────────────────────────────────────────
        function snap() { return JSON.stringify({ marks: marks, crop: crop, rot: rot, flip: flip }); }
        function restore(s) { const o = JSON.parse(s); marks = o.marks; crop = o.crop; rot = o.rot; flip = o.flip; sel = -1; }
        function change(fn) {
            undoList = undoList.concat([snap()]).slice(-80);
            redoList = [];
            fn();
            dirty = true;
        }
        function undo() {
            commitText();
            if (tool === "crop" && cropDraft) { cropDraft = null; tool = "select"; return; }
            if (!undoList.length) return;
            redoList = redoList.concat([snap()]);
            restore(undoList[undoList.length - 1]);
            undoList = undoList.slice(0, -1);
            dirty = true;
        }
        function redo() {
            if (!redoList.length) return;
            undoList = undoList.concat([snap()]);
            restore(redoList[redoList.length - 1]);
            redoList = redoList.slice(0, -1);
            dirty = true;
        }
        function stash() {
            commitText();
            const all = Object.assign({}, Shot.sessions);
            all[path] = { state: snap(), undo: undoList, redo: redoList, tool: tool, ink: ink, level: level };
            Shot.sessions = all;
        }
        function load() {
            const s = Shot.sessions[path];
            marks = []; crop = null; rot = 0; flip = false; undoList = []; redoList = []; sel = -1; draft = null; cropDraft = null; editing = -1;
            if (s) { restore(s.state); undoList = s.undo; redoList = s.redo; tool = s.tool; ink = s.ink; level = s.level; }
            fitView();
        }
        onPathChanged: if (path) load()
        Component.onCompleted: load()

        function setTool(t) {
            commitText();
            if (tool === "crop" && t !== "crop") cropDraft = null;
            tool = t;
            if (t === "crop") cropDraft = Object.assign({}, cr);
            if (t !== "select") sel = -1;
        }
        function applyCrop() {
            if (!cropDraft) return;
            const c = cropDraft;
            const full = c.x <= 0 && c.y <= 0 && c.w >= iw && c.h >= ih;
            change(() => { win.crop = full ? null : { x: Math.round(c.x), y: Math.round(c.y), w: Math.round(c.w), h: Math.round(c.h) }; });
            cropDraft = null; tool = "select";
            fitView();
        }
        function turn() { commitText(); change(() => { win.rot = (win.rot + 90) % 360; }); fitView(); }
        function mirror() { commitText(); change(() => { win.flip = !win.flip; }); }
        function removeSel() {
            if (sel < 0) return;
            const i = sel;
            change(() => { win.marks = win.marks.filter((m, j) => j !== i); });
            sel = -1;
        }
        function setInk(c) {
            ink = c;
            if (sel >= 0) { const i = sel; change(() => { const l = win.marks.slice(); l[i] = Object.assign({}, l[i], { c: c }); win.marks = l; }); }
        }
        function setLevel(l) {
            level = l;
            if (sel >= 0) { const i = sel; change(() => { const ms = win.marks.slice(); ms[i] = Object.assign({}, ms[i], { s: win.stroke }); win.marks = ms; }); }
        }

        // ── text ────────────────────────────────────────────────────────
        function commitText() {
            if (editing < 0) return;
            const i = editing, t = typing.text;
            editing = -1;
            const l = marks.slice();
            if (!t.trim()) l.splice(i, 1);
            else l[i] = Object.assign({}, l[i], { t: t, w: typing.contentWidth, h: typing.contentHeight });
            marks = l;
            dirty = true;
            body.forceActiveFocus();
        }

        // ── out ─────────────────────────────────────────────────────────
        // the paper as one file; then how = "copy" · "save"
        function finish(how) {
            if (busy) return;
            commitText();
            if (tool === "crop") applyCrop();
            busy = true; exporting = true; sel = -1;
            const size = Qt.size(Math.round(paperBox.width), Math.round(paperBox.height));
            Qt.callLater(() => paperBox.grabToImage(r => {
                win.exporting = false;
                const f = Shot.fresh();
                if (!r.saveToFile(f)) { win.busy = false; win.say("Could not write the picture"); return; }
                if (how === "copy") {
                    Shot.keep(f, "copy", () => { win.busy = false; win.say("Copied"); });
                } else if (Shot.made.indexOf(win.path) >= 0 && f.slice(-3) === win.path.slice(-3)) {
                    // a shot of this session: the edited one takes its place
                    overwrite.command = ["cp", "--", f, win.path];
                    overwrite.running = true;
                } else {
                    Shot.keep(f, "save", p => { win.busy = false; win.dirty = false; win.say("Saved as " + p.slice(p.lastIndexOf("/") + 1)); });
                }
            }, size));
        }
        Process {
            id: overwrite
            onExited: code => { win.busy = false; if (code === 0) { win.dirty = false; win.say("Saved"); } else win.say("Could not save over " + win.name); }
        }
        // mail, phones, cards, keys: read from the picture and hidden
        function hidePrivate() {
            if (busy) return;
            busy = true; say("Looking for private things…");
            finder.command = [Shot.script, "private", path];
            finder.running = true;
        }
        Process {
            id: finder
            stdout: StdioCollector {
                onStreamFinished: {
                    win.busy = false;
                    let r = {};
                    try { r = JSON.parse(text.trim()); } catch (e) { r = { error: "no answer" }; }
                    if (r.error === "tesseract") { win.say("This needs tesseract"); return; }
                    if (r.error) { win.say("Could not read the picture"); return; }
                    const boxes = (r.boxes || []).filter(b => !win.marks.some(m => m.k === "hide" && Math.abs(m.a[0] - b.x) < 2 && Math.abs(m.a[1] - b.y) < 2));
                    if (!boxes.length) { win.say("Nothing private found"); return; }
                    win.change(() => { win.marks = win.marks.concat(boxes.map(b => ({ k: "hide", c: "#000000", s: 0, a: [b.x, b.y], b: [b.x + b.w, b.y + b.h] }))); });
                    win.say(boxes.length === 1 ? "Hid 1 thing" : "Hid " + boxes.length + " things");
                }
            }
        }

        // ── the view: fit, Ctrl + wheel zooms, the middle button drags ──
        property real zoom: 1
        property real panX: 0
        property real panY: 0
        readonly property real fit: Math.min((view.width - Theme.px(48)) / paperBox.width, (view.height - Theme.px(48)) / paperBox.height, 1)
        readonly property real vs: Math.max(0.05, fit * zoom)
        function fitView() { zoom = 1; panX = 0; panY = 0; }

        // ── layout ──────────────────────────────────────────────────────
        Item {
            id: body
            anchors.fill: parent
            focus: true
            Keys.onPressed: ev => {
                const ctrl = ev.modifiers & Qt.ControlModifier, shift = ev.modifiers & Qt.ShiftModifier, k = ev.key;
                if (ctrl && k === Qt.Key_Z && !shift) win.undo();
                else if (ctrl && (k === Qt.Key_Y || k === Qt.Key_Z && shift)) win.redo();
                else if (ctrl && k === Qt.Key_C) win.finish("copy");
                else if (ctrl && k === Qt.Key_S) win.finish("save");
                else if (ctrl && k === Qt.Key_0) win.fitView();
                else if (k === Qt.Key_Delete || k === Qt.Key_Backspace) win.removeSel();
                else if ((k === Qt.Key_Return || k === Qt.Key_Enter) && win.tool === "crop") win.applyCrop();
                else if (k === Qt.Key_Escape) { if (win.tool === "crop") win.setTool("select"); else win.sel = -1; }
                else if (k === Qt.Key_R && !ctrl) win.turn();
                else if (k >= Qt.Key_1 && k <= Qt.Key_3 && !ctrl) win.setLevel(k - Qt.Key_1);
                else if (!ctrl) {
                    const t = win.tools.find(t => t.key === k);
                    if (!t) return;
                    win.setTool(t.id);
                } else return;
                ev.accepted = true;
            }

            // the bar
            Rectangle {
                id: top
                width: parent.width; height: Theme.px(52)
                color: Theme.base
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink4 }
                Row {
                    x: Theme.s3; anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Repeater {
                        model: win.tools
                        ToolButton {
                            required property var modelData
                            icon: modelData.icon; on: win.tool === modelData.id
                            onClicked: win.setTool(modelData.id)
                            onHoveredChanged: win.tip = hovered ? modelData.tip : ""
                        }
                    }
                    Item { width: Theme.s3; height: 1 }
                    // the colours
                    Repeater {
                        model: win.inks
                        Item {
                            id: sw
                            required property string modelData
                            width: Theme.px(26); height: Theme.px(34)
                            Rectangle {
                                anchors.centerIn: parent
                                width: Theme.px(win.ink === sw.modelData ? 18 : 14); height: width
                                radius: width / 2; color: sw.modelData
                                border.width: 1; border.color: win.ink === sw.modelData ? Theme.ink : Theme.ink4
                                Behavior on width { NumberAnimation { duration: Theme.mFast } }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.setInk(sw.modelData) }
                        }
                    }
                    Item { width: Theme.s2; height: 1 }
                    // the size
                    Repeater {
                        model: 3
                        Item {
                            id: lv
                            required property int index
                            width: Theme.px(28); height: Theme.px(34)
                            Rectangle { anchors.fill: parent; anchors.topMargin: 2; anchors.bottomMargin: 2; color: win.level === lv.index ? Theme.press : lvHit.containsMouse ? Theme.hover : "transparent" }
                            Rectangle { anchors.centerIn: parent; width: Theme.px([4, 7, 11][lv.index]); height: width; radius: width / 2; color: win.level === lv.index ? Theme.ink : Theme.ink3 }
                            MouseArea {
                                id: lvHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: win.setLevel(lv.index)
                                onContainsMouseChanged: win.tip = containsMouse ? "Size · " + (lv.index + 1) : ""
                            }
                        }
                    }
                }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: Theme.s3; anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    ToolButton { icon: "undo-2"; enabled: win.undoList.length > 0; onClicked: win.undo(); onHoveredChanged: win.tip = hovered ? "Undo · Ctrl Z" : "" }
                    ToolButton { icon: "redo-2"; enabled: win.redoList.length > 0; onClicked: win.redo(); onHoveredChanged: win.tip = hovered ? "Redo · Ctrl Shift Z" : "" }
                    ToolButton { icon: "rotate-cw"; onClicked: win.turn(); onHoveredChanged: win.tip = hovered ? "Turn · R" : "" }
                    ToolButton { icon: "flip-horizontal-2"; on: win.flip; onClicked: win.mirror(); onHoveredChanged: win.tip = hovered ? "Mirror" : "" }
                    ToolButton { icon: "eye-off"; enabled: !win.busy; onClicked: win.hidePrivate(); onHoveredChanged: win.tip = hovered ? "Hide private things: mail, phones, cards, keys, addresses" : "" }
                    Item { width: Theme.s2; height: 1 }
                    ToolButton { icon: "copy"; enabled: !win.busy; onClicked: win.finish("copy"); onHoveredChanged: win.tip = hovered ? "Copy · Ctrl C" : "" }
                    ToolButton {
                        icon: "save"; on: win.dirty; enabled: !win.busy; onClicked: win.finish("save")
                        onHoveredChanged: win.tip = hovered ? (Shot.made.indexOf(win.path) >= 0 ? "Save over the shot · Ctrl S" : "Save into the screenshots folder · Ctrl S") : ""
                    }
                }
            }

            // the picture
            Item {
                id: view
                anchors { top: top.bottom; bottom: foot.top; left: parent.left; right: parent.right }
                clip: true
                Grain { opacity: 0.05 }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.MiddleButton
                    property real sx: 0
                    property real sy: 0
                    onPressed: ev => { sx = ev.x - win.panX; sy = ev.y - win.panY; }
                    onPositionChanged: ev => { win.panX = ev.x - sx; win.panY = ev.y - sy; }
                    onWheel: ev => {
                        if (ev.modifiers & Qt.ControlModifier) win.zoom = Math.max(0.2, Math.min(8, win.zoom * (ev.angleDelta.y > 0 ? 1.15 : 1 / 1.15)));
                        else { win.panY += ev.angleDelta.y / 2; win.panX += ev.angleDelta.x / 2; }
                    }
                }
                // scaled for the view; paperBox inside is the picture at its own pixels (what is grabbed)
                Item {
                    id: scaler
                    width: paperBox.width; height: paperBox.height
                    x: Math.round((view.width - width) / 2 + win.panX); y: Math.round((view.height - height) / 2 + win.panY)
                    scale: win.vs
                    Rectangle {     // a hairline round the picture
                        anchors.fill: paperBox; anchors.margins: -1 / win.vs
                        color: "transparent"; border.width: 1 / win.vs; border.color: Theme.ink4
                        visible: !win.exporting
                    }
                    Item {
                        id: paperBox
                        readonly property bool cropping: win.tool === "crop"
                        readonly property var r: cropping ? { x: 0, y: 0, w: win.iw, h: win.ih } : win.cr
                        width: win.rot % 180 ? r.h : r.w
                        height: win.rot % 180 ? r.w : r.h
                        Item {
                            id: cropBox
                            width: paperBox.r.w; height: paperBox.r.h
                            anchors.centerIn: parent
                            rotation: win.rot
                            clip: true
                            transform: Scale { origin.x: cropBox.width / 2; xScale: win.flip ? -1 : 1 }
                            Item {
                                id: paper
                                x: -paperBox.r.x; y: -paperBox.r.y
                                width: win.iw; height: win.ih
                                Image {
                                    id: base
                                    source: win.path ? "file://" + win.path : ""
                                    cache: false
                                    smooth: true
                                    onStatusChanged: if (status === Image.Ready) win.fitView()
                                }
                                Repeater {
                                    model: win.marks
                                    Mark {
                                        required property var modelData
                                        required property int index
                                        width: paper.width; height: paper.height
                                        m: modelData; base: base
                                        visible: index !== win.editing
                                        selected: index === win.sel && !win.exporting
                                    }
                                }
                                Mark { width: paper.width; height: paper.height; m: win.draft; base: base; visible: !!win.draft }

                                // drawing
                                MouseArea {
                                    id: draw
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !paperBox.cropping
                                    cursorShape: win.tool === "select" ? (overMark >= 0 ? Qt.SizeAllCursor : Qt.ArrowCursor) : win.tool === "text" ? Qt.IBeamCursor : Qt.CrossCursor
                                    property int overMark: -1
                                    property var from: null
                                    property var orig: null
                                    property bool moved: false
                                    function pt(ev) { return [Math.round(ev.x * 10) / 10, Math.round(ev.y * 10) / 10]; }
                                    onPositionChanged: ev => {
                                        if (!pressed) { if (win.tool === "select") overMark = M.hit(win.marks, ev.x, ev.y, 6 * win.unit); return; }
                                        const p = pt(ev), shift = ev.modifiers & Qt.ShiftModifier;
                                        moved = true;
                                        if (win.tool === "select") {
                                            if (win.sel >= 0 && orig) { const l = win.marks.slice(); l[win.sel] = M.moved(orig, p[0] - from[0], p[1] - from[1]); win.marks = l; }
                                            return;
                                        }
                                        if (!win.draft) return;
                                        const d = Object.assign({}, win.draft);
                                        if (d.k === "pen" || d.k === "marker") {
                                            const n = d.p.length;
                                            if (Math.hypot(p[0] - d.p[n - 2], p[1] - d.p[n - 1]) < win.unit * 1.5) return;
                                            d.p = d.p.concat(p);
                                        } else if (d.k === "line" || d.k === "arrow") d.b = shift ? M.snap45(d.a, p) : p;
                                        else if (d.k === "box" || d.k === "oval" || d.k === "hide") d.b = shift ? M.square(d.a, p) : p;
                                        win.draft = d;
                                    }
                                    onPressed: ev => {
                                        win.commitText();
                                        const p = pt(ev);
                                        from = p; moved = false;
                                        if (ev.button !== Qt.LeftButton) return;
                                        if (win.tool === "select") {
                                            win.sel = M.hit(win.marks, ev.x, ev.y, 6 * win.unit);
                                            if (win.sel >= 0) { orig = win.marks[win.sel]; win.undoList = win.undoList.concat([win.snap()]).slice(-80); win.redoList = []; }
                                            return;
                                        }
                                        if (win.tool === "text") {
                                            const at = M.hit(win.marks, ev.x, ev.y, 4 * win.unit);
                                            if (at >= 0 && win.marks[at].k === "text") { win.editing = at; typing.text = win.marks[at].t; }
                                            else {
                                                const sz = M.textSize({ s: win.stroke });
                                                win.change(() => { win.marks = win.marks.concat([{ k: "text", c: win.ink, s: win.stroke, a: [p[0], p[1] - sz * 0.6], t: "" }]); });
                                                win.editing = win.marks.length - 1; typing.text = "";
                                            }
                                            typing.forceActiveFocus();
                                            return;
                                        }
                                        if (win.tool === "number") {
                                            const n = win.marks.reduce((a, m) => m.k === "number" ? Math.max(a, m.n) : a, 0) + 1;
                                            win.change(() => { win.marks = win.marks.concat([{ k: "number", c: win.ink, s: win.stroke, a: p, n: n }]); });
                                            return;
                                        }
                                        const k = win.tool;
                                        win.draft = k === "pen" || k === "marker" ? { k: k, c: win.ink, s: win.stroke, p: p }
                                                  : { k: k, c: win.ink, s: win.stroke, a: p, b: p };
                                    }
                                    onReleased: ev => {
                                        if (win.tool === "select") {
                                            if (win.sel >= 0 && !moved) win.undoList = win.undoList.slice(0, -1);      // only picked, not moved
                                            else if (moved) win.dirty = true;
                                            orig = null;
                                            return;
                                        }
                                        const d = win.draft;
                                        win.draft = null;
                                        if (!d) return;
                                        const b = M.bounds(d);
                                        if ((d.k === "pen" || d.k === "marker") ? d.p.length < 2 : (b.w < 3 * win.unit && b.h < 3 * win.unit)) return;
                                        win.change(() => { win.marks = win.marks.concat([d]); });
                                    }
                                }

                                // the text being typed, where its mark is
                                TextInput {
                                    id: typing
                                    visible: win.editing >= 0
                                    readonly property var m: win.editing >= 0 ? win.marks[win.editing] : null
                                    x: m ? m.a[0] : 0; y: m ? m.a[1] : 0
                                    color: m ? m.c : "white"
                                    font.family: Theme.fUi; font.pixelSize: m ? M.textSize(m) : 12; font.weight: Font.Medium
                                    selectionColor: Theme.ink4
                                    cursorDelegate: Rectangle { width: Math.max(2, win.unit * 2); color: typing.color }
                                    onAccepted: win.commitText()
                                    Keys.onEscapePressed: win.commitText()
                                }

                                // the crop being set: the rest dimmed, grips on the frame
                                Item {
                                    visible: paperBox.cropping && !!win.cropDraft
                                    anchors.fill: parent
                                    readonly property var c: win.cropDraft || { x: 0, y: 0, w: 0, h: 0 }
                                    Rectangle { color: Theme.scrim; x: 0; y: 0; width: parent.width; height: parent.c.y }
                                    Rectangle { color: Theme.scrim; x: 0; y: parent.c.y + parent.c.h; width: parent.width; height: parent.height - y }
                                    Rectangle { color: Theme.scrim; x: 0; y: parent.c.y; width: parent.c.x; height: parent.c.h }
                                    Rectangle { color: Theme.scrim; x: parent.c.x + parent.c.w; y: parent.c.y; width: parent.width - x; height: parent.c.h }
                                    Rectangle { x: parent.c.x; y: parent.c.y; width: parent.c.w; height: parent.c.h; color: "transparent"; border.width: Math.max(1, 1 / win.vs); border.color: Theme.ink }
                                    Repeater {
                                        model: 8
                                        Rectangle {
                                            id: cg
                                            required property int index
                                            readonly property real gx: [0, 0.5, 1, 1, 1, 0.5, 0, 0][index]
                                            readonly property real gy: [0, 0, 0, 0.5, 1, 1, 1, 0.5][index]
                                            readonly property var c: parent.c
                                            width: 9 / win.vs; height: width
                                            x: c.x + c.w * gx - width / 2; y: c.y + c.h * gy - height / 2
                                            color: Theme.ink; border.width: 1 / win.vs; border.color: Theme.base
                                            MouseArea {
                                                anchors.fill: parent; anchors.margins: -6 / win.vs
                                                cursorShape: [Qt.SizeFDiagCursor, Qt.SizeVerCursor, Qt.SizeBDiagCursor, Qt.SizeHorCursor][cg.index % 4]
                                                property var s: null
                                                property real px: 0
                                                property real py: 0
                                                onPressed: ev => { s = Object.assign({}, win.cropDraft); const p = mapToItem(paper, ev.x, ev.y); px = p.x; py = p.y; }
                                                onPositionChanged: ev => {
                                                    const p = mapToItem(paper, ev.x, ev.y), dx = p.x - px, dy = p.y - py, g = cg.index;
                                                    let l = s.x, t = s.y, r = s.x + s.w, b = s.y + s.h;
                                                    if (g === 0 || g === 6 || g === 7) l = Math.max(0, Math.min(r - 8, s.x + dx));
                                                    if (g === 2 || g === 3 || g === 4) r = Math.min(win.iw, Math.max(l + 8, r + dx));
                                                    if (g === 0 || g === 1 || g === 2) t = Math.max(0, Math.min(b - 8, s.y + dy));
                                                    if (g === 4 || g === 5 || g === 6) b = Math.min(win.ih, Math.max(t + 8, b + dy));
                                                    win.cropDraft = { x: l, y: t, w: r - l, h: b - t };
                                                }
                                            }
                                        }
                                    }
                                    // inside: drag it about; outside: draw a new one
                                    MouseArea {
                                        anchors.fill: parent
                                        z: -1
                                        property var s: null
                                        property real px: 0
                                        property real py: 0
                                        property bool fresh: false
                                        cursorShape: Qt.CrossCursor
                                        onPressed: ev => {
                                            s = Object.assign({}, win.cropDraft); px = ev.x; py = ev.y;
                                            fresh = !(ev.x > s.x && ev.x < s.x + s.w && ev.y > s.y && ev.y < s.y + s.h);
                                        }
                                        onPositionChanged: ev => {
                                            const cx = Math.max(0, Math.min(win.iw, ev.x)), cy = Math.max(0, Math.min(win.ih, ev.y));
                                            if (fresh) win.cropDraft = { x: Math.min(px, cx), y: Math.min(py, cy), w: Math.max(8, Math.abs(cx - px)), h: Math.max(8, Math.abs(cy - py)) };
                                            else win.cropDraft = { x: Math.max(0, Math.min(win.iw - s.w, s.x + ev.x - px)), y: Math.max(0, Math.min(win.ih - s.h, s.y + ev.y - py)), w: s.w, h: s.h };
                                        }
                                        onDoubleClicked: win.applyCrop()
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // the foot: what the pointer is over, the size, the zoom
            Rectangle {
                id: foot
                anchors.bottom: parent.bottom
                width: parent.width; height: Theme.px(30)
                color: Theme.base
                Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
                Text {
                    x: Theme.s4; anchors.verticalCenter: parent.verticalCenter
                    text: win.toast || win.tip || (win.tool === "crop" ? "Drag the frame or its grips · Enter applies · Esc leaves it as it was"
                          : win.tool === "select" ? "Click a mark to pick it · drag to move · Delete removes · a colour or size changes it"
                          : "Ctrl wheel zooms · the middle button drags · 1 2 3 sizes")
                    color: win.toast ? Theme.ink : Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.tSmall
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: Theme.s4; anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(paperBox.width) + " × " + Math.round(paperBox.height) + "   " + Math.round(win.vs * 100) + "%"
                    color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tSmall
                }
            }
        }
    }
}
