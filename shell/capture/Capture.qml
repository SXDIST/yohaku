pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// The screenshot overlay (Super Shift S, Print): the focused screen frozen (services/Shot), and on it
//   Area — drag a region, or click a window (the one under the pointer lights up); grips resize, inside moves,
//          arrows nudge (Shift: resize);
//   Text — the words on the screen (read in the background): drag across them, click one, double-click a
//          line, or drag a band over empty space; the text can be fixed, copied, translated or searched.
// Enter keeps the pick (nothing picked: the whole screen) as Settings → Screenshots says: copied, saved,
// a thumbnail in the corner. Ctrl C only copies, Ctrl S only saves, E opens the editor. Esc steps back.
// Exists only while open.
Lazy {
    id: lazy
    want: Shot.open
    exitMs: Theme.mFast

    PanelWindow {
        id: win
        screen: Shot.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "black"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "yohaku-shot"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        // frame pixels per logical pixel
        readonly property real k: frame.implicitWidth > 0 && width > 0 ? frame.implicitWidth / width : 1
        readonly property real fw: frame.implicitWidth || width
        readonly property real fh: frame.implicitHeight || height

        property string mode: Shot.startMode      // area · text · video (what to record)
        readonly property bool picking: mode !== "text"
        readonly property bool video: mode === "video"
        property var sel: null                    // the pick, frame px {x, y, w, h}; null: nothing
        property var hoverWin: null               // the window under the pointer (logical px)
        property real mx: -1
        property real my: -1
        property string tip: ""                   // the hovered button's words, for the hint line
        property bool busy: false                 // a picture is being made

        // text: a run of words (a…b in reading order) or a band's words; the text as picked (may be edited)
        property int ta: -1
        property int tb: -1
        property var band: null                   // frame px
        property var bandSet: ({})
        readonly property var picked: {
            const w = Shot.words, out = [];
            if (band) { for (let i = 0; i < w.length; i++) if (bandSet[i]) out.push(i); return out; }
            if (ta < 0) return out;
            for (let i = Math.min(ta, tb); i <= Math.max(ta, tb); i++) out.push(i);
            return out;
        }
        readonly property string pickedText: textOf(picked)
        function textOf(idx) {
            const w = Shot.words;
            let s = "", line = -1;
            for (const i of idx) {
                if (!w[i]) continue;
                if (line >= 0) s += w[i].line !== line ? "\n" : " ";
                s += w[i].t; line = w[i].line;
            }
            return s;
        }
        // the words inside a rectangle (frame px), or all of them
        function wordsIn(r) {
            const w = Shot.words, out = [];
            for (let i = 0; i < w.length; i++) {
                const cx = w[i].x + w[i].w / 2, cy = w[i].y + w[i].h / 2;
                if (!r || cx >= r.x && cx <= r.x + r.w && cy >= r.y && cy <= r.y + r.h) out.push(i);
            }
            return out;
        }
        function wordAt(fx, fy, near) {
            const w = Shot.words;
            let best = -1, bd = 1e9;
            for (let i = 0; i < w.length; i++) {
                const dx = Math.max(w[i].x - fx, 0, fx - w[i].x - w[i].w), dy = Math.max(w[i].y - fy, 0, fy - w[i].y - w[i].h);
                const d = dx + dy * 3;                  // a word on the same line before one below
                if (d < bd) { bd = d; best = i; }
            }
            return bd <= (near ? 1e9 : 4 * k) ? best : -1;
        }
        function clearText() { ta = -1; tb = -1; band = null; bandSet = {}; Shot.translation = ""; Shot.translateError = ""; card.edited = ""; }

        function setMode(m) {
            if (mode === m) return;
            mode = m; clearText();
            if (m === "text") Shot.readWords();
        }
        function stepBack() {
            if (mode === "text" && (picked.length || band)) clearText();
            else if (sel) sel = null;
            else Shot.close();
        }

        // ── making the picture ──────────────────────────────────────────
        // the pick (or the whole frame) as a file of its own, then kept: how = done · copy · save · edit · lens
        function finish(how) {
            if (busy) return;
            if (video) {
                // a recording: of the pick (logical px of this screen) or the whole screen
                if (how !== "done") return;
                const s = sel && (sel.w < fw - 1 || sel.h < fh - 1) ? { x: sel.x / k, y: sel.y / k, w: sel.w / k, h: sel.h / k } : null;
                Shot.record(win.screen, s);
                Shot.close();
                return;
            }
            const r = sel || { x: 0, y: 0, w: fw, h: fh };
            if (r.w < 2 || r.h < 2) return;
            busy = true;
            cut.r = r;
            cut.grabToImage(res => {
                const f = how === "lens" ? Shot.run + "/lens.png" : Shot.fresh();
                if (!res.saveToFile(f)) { busy = false; Shot.notify("The screenshot was not made", "Could not write " + f); return; }
                if (how === "lens") { Shot.lens(f); flash.say("Sent to Google Lens"); busy = false; return; }
                Shot.close();
                Shot.keep(f, how);
            }, Qt.size(Math.round(r.w), Math.round(r.h)));
        }
        // the sound meters run while Video mode is on screen
        Binding { target: Shot; property: "meterWanted"; value: win.video }
        function copyText() {
            const t = mode === "text" && picked.length ? (card.edited || pickedText) : textOf(wordsIn(sel));
            if (!t) { flash.say(Shot.reading ? "Still reading the text…" : "No text here"); Shot.readWords(); return; }
            Shot.copyText(t);
            flash.say("Text copied");
        }

        Connections { target: Shot; function onSaid(t) { flash.say(t); } }

        // ── the frozen screen ───────────────────────────────────────────
        Image {
            id: frame
            anchors.fill: parent
            source: Shot.frame ? "file://" + (Shot.pointer ? Shot.framePtr : Shot.frame) : ""
            asynchronous: false
            smooth: true
            mipmap: false
        }
        // the pick at its own pixels, drawn behind the frame: grabbed for the file
        Item {
            id: cut
            property var r: ({ x: 0, y: 0, w: 1, h: 1 })
            z: -1
            clip: true
            width: r.w / win.k; height: r.h / win.k
            Image {
                x: -cut.r.x / win.k; y: -cut.r.y / win.k
                width: win.width; height: win.height
                source: frame.source
                smooth: false
            }
        }

        // the dim around the pick (or the window under the pointer); text mode dims a little everywhere
        readonly property var lit: {
            if (mode === "text") return null;
            if (sel) return { x: sel.x / k, y: sel.y / k, w: sel.w / k, h: sel.h / k };
            if (hoverWin && !press.making) return hoverWin;
            return null;
        }
        Item {
            id: dim
            anchors.fill: parent
            opacity: lazy.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.mFast; easing.type: Easing.OutCubic } }
            readonly property color c: Qt.rgba(0, 0, 0, win.mode === "text" ? 0.38 : 0.5)
            readonly property var r: win.lit || { x: 0, y: 0, w: 0, h: 0 }
            Rectangle { color: dim.c; x: 0; y: 0; width: parent.width; height: dim.r.y }
            Rectangle { color: dim.c; x: 0; y: dim.r.y + dim.r.h; width: parent.width; height: parent.height - y }
            Rectangle { color: dim.c; x: 0; y: dim.r.y; width: dim.r.x; height: dim.r.h }
            Rectangle { color: dim.c; x: dim.r.x + dim.r.w; y: dim.r.y; width: parent.width - x; height: dim.r.h }
        }

        // the crosshair while nothing is picked
        Item {
            anchors.fill: parent
            visible: win.picking && !win.sel && !press.making && win.mx >= 0
            Rectangle { x: 0; y: Math.round(win.my); width: parent.width; height: 1; color: Theme.ink; opacity: 0.22 }
            Rectangle { x: Math.round(win.mx); y: 0; width: 1; height: parent.height; color: Theme.ink; opacity: 0.22 }
        }

        // the window under the pointer: its frame and its name
        Rectangle {
            visible: win.picking && !win.sel && !!win.hoverWin && !press.making
            x: win.hoverWin ? win.hoverWin.x : 0; y: win.hoverWin ? win.hoverWin.y : 0
            width: win.hoverWin ? win.hoverWin.w : 0; height: win.hoverWin ? win.hoverWin.h : 0
            color: "transparent"; border.width: 1; border.color: Theme.ink2
            Rectangle {
                x: 0; y: parent.height > Theme.px(60) ? Theme.s2 : -height - Theme.s1
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(winName.implicitWidth + Theme.s4, parent.width - Theme.s4); height: Theme.px(24)
                color: Theme.base; border.width: 1; border.color: Theme.ink4
                Text {
                    id: winName
                    anchors.centerIn: parent; width: parent.width - Theme.s3
                    horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                    text: win.hoverWin ? (win.hoverWin.title || win.hoverWin.app) : ""
                    color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.tSmall
                }
            }
        }

        // the words (text mode): faint where they are, filled where picked
        Repeater {
            model: win.mode === "text" ? Shot.words : []
            Rectangle {
                id: wordBox
                required property var modelData
                required property int index
                readonly property bool on: win.band ? !!win.bandSet[index] : win.ta >= 0 && index >= Math.min(win.ta, win.tb) && index <= Math.max(win.ta, win.tb)
                x: modelData.x / win.k - 2; y: modelData.y / win.k - 2
                width: modelData.w / win.k + 4; height: modelData.h / win.k + 4
                color: on ? Qt.rgba(205 / 255, 196 / 255, 186 / 255, 0.34) : Qt.rgba(205 / 255, 196 / 255, 186 / 255, 0.06)
                border.width: on ? 0 : 1; border.color: Qt.rgba(205 / 255, 196 / 255, 186 / 255, 0.18)
            }
        }
        Rectangle {     // the band
            visible: !!win.band
            x: win.band ? win.band.x / win.k : 0; y: win.band ? win.band.y / win.k : 0
            width: win.band ? win.band.w / win.k : 0; height: win.band ? win.band.h / win.k : 0
            color: "transparent"; border.width: 1; border.color: Theme.ink3
        }

        // ── the pointer ─────────────────────────────────────────────────
        MouseArea {
            id: press
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: win.mode === "text" ? Qt.IBeamCursor : grip >= 0 ? [Qt.SizeFDiagCursor, Qt.SizeVerCursor, Qt.SizeBDiagCursor, Qt.SizeHorCursor,
                         Qt.SizeFDiagCursor, Qt.SizeVerCursor, Qt.SizeBDiagCursor, Qt.SizeHorCursor][grip] : inside ? Qt.SizeAllCursor : Qt.CrossCursor
            property real px: 0
            property real py: 0
            property var start: null              // the pick when the press began
            property int grip: -1                 // 0 top-left, clockwise; 8 = moving it
            property bool inside: false
            property bool making: false           // dragging out a new pick
            property bool moved: false

            // which grip (or the inside) of the pick is under a point (logical px)
            function gripAt(x, y) {
                const s = win.sel;
                if (!s) return -1;
                const l = s.x / win.k, t = s.y / win.k, r = (s.x + s.w) / win.k, b = (s.y + s.h) / win.k, m = Theme.px(9);
                const nx = Math.abs(x - l) < m ? 0 : Math.abs(x - r) < m ? 2 : x > l && x < r ? 1 : -1;
                const ny = Math.abs(y - t) < m ? 0 : Math.abs(y - b) < m ? 2 : y > t && y < b ? 1 : -1;
                if (nx < 0 || ny < 0) return -1;
                return [[0, 7, 6], [1, -1, 5], [2, 3, 4]][nx][ny];
            }
            onPositionChanged: ev => {
                win.mx = ev.x; win.my = ev.y;
                if (!pressed) {
                    if (win.picking && !win.sel) {
                        const w = Shot.windows.find(r => ev.x >= r.x && ev.x < r.x + r.w && ev.y >= r.y && ev.y < r.y + r.h);
                        win.hoverWin = w || null;
                    }
                    grip = win.picking ? gripAt(ev.x, ev.y) : -1;
                    inside = grip === -1 && win.picking && !!win.sel && ev.x * win.k > win.sel.x && ev.x * win.k < win.sel.x + win.sel.w
                             && ev.y * win.k > win.sel.y && ev.y * win.k < win.sel.y + win.sel.h;
                    return;
                }
                if (!moved && Math.abs(ev.x - px) + Math.abs(ev.y - py) < 4) return;
                moved = true;
                const k = win.k, fx = Math.max(0, Math.min(win.fw, ev.x * k)), fy = Math.max(0, Math.min(win.fh, ev.y * k));
                if (win.mode === "text") {
                    if (win.band || win.ta < 0) {
                        const b = { x: Math.min(px * k, fx), y: Math.min(py * k, fy), w: Math.abs(fx - px * k), h: Math.abs(fy - py * k) };
                        const set = {};
                        for (let i = 0; i < Shot.words.length; i++) {
                            const w = Shot.words[i];
                            if (w.x < b.x + b.w && w.x + w.w > b.x && w.y < b.y + b.h && w.y + w.h > b.y) set[i] = true;
                        }
                        win.band = b; win.bandSet = set;
                    } else {
                        const i = win.wordAt(fx, fy, true);
                        if (i >= 0) win.tb = i;
                    }
                    return;
                }
                const s = start, dx = (ev.x - px) * k, dy = (ev.y - py) * k;
                if (making) {
                    win.sel = { x: Math.round(Math.min(px * k, fx)), y: Math.round(Math.min(py * k, fy)),
                                w: Math.round(Math.abs(fx - px * k)), h: Math.round(Math.abs(fy - py * k)) };
                } else if (grip === 8) {
                    win.sel = { x: Math.round(Math.max(0, Math.min(win.fw - s.w, s.x + dx))), y: Math.round(Math.max(0, Math.min(win.fh - s.h, s.y + dy))), w: s.w, h: s.h };
                } else if (grip >= 0) {
                    let l = s.x, t = s.y, r = s.x + s.w, b = s.y + s.h;
                    if (grip === 0 || grip === 6 || grip === 7) l = Math.max(0, Math.min(r - 4, s.x + dx));
                    if (grip === 2 || grip === 3 || grip === 4) r = Math.min(win.fw, Math.max(l + 4, s.x + s.w + dx));
                    if (grip === 0 || grip === 1 || grip === 2) t = Math.max(0, Math.min(b - 4, s.y + dy));
                    if (grip === 4 || grip === 5 || grip === 6) b = Math.min(win.fh, Math.max(t + 4, s.y + s.h + dy));
                    win.sel = { x: Math.round(l), y: Math.round(t), w: Math.round(r - l), h: Math.round(b - t) };
                }
            }
            onPressed: ev => {
                if (ev.button === Qt.RightButton) { win.stepBack(); return; }
                px = ev.x; py = ev.y; moved = false; start = win.sel;
                if (win.mode === "text") {
                    win.clearText();
                    const i = win.wordAt(ev.x * win.k, ev.y * win.k, false);
                    if (i >= 0) { win.ta = i; win.tb = i; }
                    return;
                }
                grip = gripAt(ev.x, ev.y);
                if (grip < 0 && inside) grip = 8;
                making = grip < 0;
            }
            onReleased: ev => {
                if (ev.button === Qt.RightButton) return;
                const wasMaking = making;
                making = false;
                if (win.mode === "text") return;
                if (!moved) {
                    // a click: the window under it, or nothing
                    if (wasMaking) {
                        const w = win.hoverWin;
                        win.sel = w ? { x: Math.round(w.x * win.k), y: Math.round(w.y * win.k), w: Math.round(w.w * win.k), h: Math.round(w.h * win.k) } : null;
                    }
                } else if (win.sel && (win.sel.w < 4 || win.sel.h < 4)) win.sel = null;
                win.hoverWin = null;
                grip = gripAt(ev.x, ev.y);
            }
            onDoubleClicked: ev => {
                if (win.mode === "text") {
                    const i = win.wordAt(ev.x * win.k, ev.y * win.k, false);
                    if (i < 0) return;
                    const line = Shot.words[i].line;
                    let a = i, b = i;
                    while (a > 0 && Shot.words[a - 1].line === line) a--;
                    while (b < Shot.words.length - 1 && Shot.words[b + 1].line === line) b++;
                    win.ta = a; win.tb = b;
                } else if (win.sel && inside) win.finish("done");
            }
            onExited: { win.mx = -1; if (!pressed) win.hoverWin = null; }
        }

        // the pick's frame, grips and size
        Item {
            visible: win.picking && !!win.sel
            x: win.sel ? win.sel.x / win.k : 0; y: win.sel ? win.sel.y / win.k : 0
            width: win.sel ? win.sel.w / win.k : 0; height: win.sel ? win.sel.h / win.k : 0
            Rectangle { anchors.fill: parent; anchors.margins: -1; color: "transparent"; border.width: 1; border.color: Theme.ink }
            Repeater {
                model: 8
                Rectangle {
                    required property int index
                    readonly property real gx: [0, 0.5, 1, 1, 1, 0.5, 0, 0][index]
                    readonly property real gy: [0, 0, 0, 0.5, 1, 1, 1, 0.5][index]
                    width: Theme.px(7); height: width
                    x: Math.round(parent.width * gx - width / 2); y: Math.round(parent.height * gy - height / 2)
                    color: Theme.ink; border.width: 1; border.color: Theme.base
                }
            }
            Rectangle {
                readonly property bool below: parent.y + parent.height + height + Theme.s3 < win.height - bar.height - Theme.px(80)
                x: Math.max(-parent.x + Theme.s2, Math.min(win.width - parent.x - width - Theme.s2, 0))
                y: below ? parent.height + Theme.s2 : -height - Theme.s2
                width: dims.implicitWidth + Theme.s3; height: Theme.px(22)
                color: Theme.base; border.width: 1; border.color: Theme.ink4
                Text {
                    id: dims
                    anchors.centerIn: parent
                    text: win.sel ? win.sel.w + " × " + win.sel.h : ""
                    color: Theme.ink2; font.family: Theme.fMono; font.pixelSize: Theme.tSmall
                }
            }
        }

        // ── the text card (text mode, something picked) ─────────────────
        Panel {
            id: card
            property string edited: ""            // the text as fixed by hand ("" = as read)
            readonly property string text: edited || win.pickedText
            readonly property string url: {
                const m = /(https?:\/\/[^\s]+|www\.[^\s]+\.[a-z]{2,}[^\s]*)/i.exec(text);
                return m ? (m[1].indexOf("http") === 0 ? m[1] : "https://" + m[1]) : "";
            }
            visible: win.mode === "text" && win.picked.length > 0 && !press.pressed
            width: Math.min(Theme.px(620), win.width - Theme.px(64))
            height: cardCol.implicitHeight + Theme.s4 * 2
            anchors.horizontalCenter: parent.horizontalCenter
            y: bar.y - height - Theme.s3
            MouseArea { anchors.fill: parent }
            Column {
                id: cardCol
                x: Theme.s4; y: Theme.s4; width: parent.width - Theme.s4 * 2
                spacing: Theme.s3
                Flickable {
                    width: parent.width; height: Math.min(textEdit.implicitHeight, Theme.px(150))
                    contentHeight: textEdit.implicitHeight; clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    TextEdit {
                        id: textEdit
                        width: parent.width
                        text: win.pickedText
                        wrapMode: TextEdit.Wrap; selectByMouse: true
                        color: Theme.ink; selectionColor: Theme.ink4; selectedTextColor: Theme.ink
                        font.family: Theme.fUi; font.pixelSize: Theme.tBody
                        onTextChanged: if (activeFocus) card.edited = text
                        Keys.onEscapePressed: body.forceActiveFocus()
                    }
                }
                Text {
                    visible: Shot.translating || !!Shot.translation || !!Shot.translateError
                    width: parent.width; wrapMode: Text.Wrap
                    text: Shot.translating ? "Translating…" : Shot.translateError || Shot.translation
                    color: Shot.translateError ? Theme.signal : Theme.ink2
                    font.family: Theme.fUi; font.pixelSize: Theme.tBody; font.italic: Shot.translating
                    MouseArea { anchors.fill: parent; enabled: !!Shot.translation; cursorShape: Qt.PointingHandCursor; onClicked: Shot.copyText(Shot.translation) }
                }
                Row {
                    spacing: Theme.s1
                    ToolButton { icon: "copy"; tip: "Copy the text · Ctrl C"; onClicked: { Shot.copyText(card.text); } }
                    ToolButton { icon: "languages"; tip: "Translate"; onClicked: Shot.translate(card.text) }
                    ToolButton { icon: "search"; tip: "Search the web"; visible: Prefs.webSearch !== "off"; onClicked: { Shot.searchText(card.text); Shot.close(); } }
                    ToolButton { icon: "external-link"; tip: "Open " + card.url; visible: !!card.url; onClicked: { Shot.openUrl(card.url); Shot.close(); } }
                }
            }
            Connections { target: win; function onPickedTextChanged() { card.edited = ""; Shot.translation = ""; Shot.translateError = ""; } }
        }

        // ── the bar ─────────────────────────────────────────────────────
        Panel {
            id: bar
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - height - Theme.px(36) + (lazy.shown ? 0 : Theme.px(12))
            opacity: lazy.shown ? 1 : 0
            Behavior on y { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
            Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
            width: row.implicitWidth + Theme.s2 * 2
            height: Theme.px(50)
            MouseArea { anchors.fill: parent; hoverEnabled: true }
            Row {
                id: row
                anchors.centerIn: parent
                spacing: Theme.s1
                Item {
                    width: modes.implicitWidth + Theme.s2; height: Theme.px(34)
                    Seg {
                        id: modes
                        anchors.verticalCenter: parent.verticalCenter
                        options: [{ value: "area", text: "Area" }, { value: "text", text: "Text" }, { value: "video", text: "Video" }]
                        value: win.mode
                        onPicked: v => win.setMode(v)
                    }
                }
                ToolButton { icon: "monitor"; tip: (win.video ? "Record the whole screen" : "The whole screen") + " · Space"; onClicked: { win.sel = null; win.finish("done"); } }
                ToolButton { icon: "mouse-pointer-2"; tip: "The pointer in the shot · P"; visible: !win.video; on: Shot.pointer; onClicked: Shot.pointer = !Shot.pointer }
                // the recording's sounds, each on or off (Settings keeps them), each with its level live
                Rectangle { visible: win.video; width: 1; height: Theme.px(22); anchors.verticalCenter: parent.verticalCenter; color: Theme.ink4 }
                SoundToggle {
                    visible: win.video
                    icon: "volume-2"; iconOff: "volume-x"; level: Shot.sysLevel; on: Shot.sysOn
                    tip: (on ? "Recording what you hear" : "Not recording what you hear") + " · S"
                    onClicked: Shot.setSound(!Shot.sysOn, Shot.micOn)
                }
                SoundToggle {
                    visible: win.video
                    icon: "mic"; iconOff: "mic-off"; level: Shot.micLevel; on: Shot.micOn
                    tip: (on ? "Recording the microphone" : "Not recording the microphone") + (Shot.micName ? " (" + Shot.micName + ")" : "") + " · M"
                    onClicked: Shot.setSound(Shot.sysOn, !Shot.micOn)
                }
                Rectangle { width: 1; height: Theme.px(22); anchors.verticalCenter: parent.verticalCenter; color: Theme.ink4 }
                ToolButton { visible: !win.video; icon: "scan-text"; tip: "Copy the text in it · Ctrl Shift C"; onClicked: win.copyText() }
                ToolButton { visible: !win.video; icon: "scan-search"; tip: "Search the picture with Google Lens (sends it to Google)"; onClicked: win.finish("lens") }
                ToolButton { visible: !win.video; icon: "pencil"; tip: "Edit · E"; onClicked: win.finish("edit") }
                Rectangle { visible: !win.video; width: 1; height: Theme.px(22); anchors.verticalCenter: parent.verticalCenter; color: Theme.ink4 }
                ToolButton { visible: !win.video; icon: "copy"; tip: "Copy only · Ctrl C"; onClicked: win.finish("copy") }
                ToolButton { visible: !win.video; icon: "save"; tip: "Save only · Ctrl S"; onClicked: win.finish("save") }
                ToolButton {
                    visible: !win.video
                    icon: "check"; on: true
                    tip: (Prefs.data.shotCopy && Prefs.data.shotDisk ? "Copy and save" : Prefs.data.shotDisk ? "Save" : "Copy") + " · Enter"
                    onClicked: win.finish("done")
                }
                ToolButton {
                    visible: win.video
                    icon: "circle-dot"; on: true; danger: true
                    tip: "Start recording " + (win.sel ? "the region" : "the whole screen") + " · Enter"
                    onClicked: win.finish("done")
                }
                ToolButton { icon: "x"; tip: "Close · Esc"; onClicked: Shot.close() }
            }
        }
        // the hint line: what the hovered button does, or what to do now
        Text {
            id: hint
            anchors.horizontalCenter: parent.horizontalCenter
            y: bar.y + bar.height + Theme.s2
            opacity: bar.opacity
            readonly property string what: {
                for (let i = 0; i < row.children.length; i++) { const c = row.children[i]; if (c.hovered && c.tip) return c.tip; }
                if (win.mode === "text") {
                    if (Shot.readError === "tesseract") return "Text needs tesseract: install it with your package manager";
                    if (Shot.readError) return "The text could not be read: " + Shot.readError;
                    if (Shot.reading) return "Reading the text…";
                    if (!Shot.words.length) return "No text found on this screen";
                    return win.picked.length ? win.picked.length + (win.picked.length === 1 ? " word" : " words") + " · Ctrl C copies"
                                             : "Drag across words · double-click a line · drag over empty space for a band";
                }
                if (win.video) return win.sel ? "Enter starts recording it · drag the grips · Super Shift R again stops"
                                              : "Drag what to record or click a window · Space records the whole screen";
                return win.sel ? "Enter keeps it · drag the grips · arrows nudge, Shift resizes"
                               : "Drag a region or click a window · Space for the whole screen";
            }
            text: flash.text || what
            color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.tSmall
            style: Text.Outline; styleColor: Qt.rgba(0, 0, 0, 0.6)
        }
        // the running hairline while the words are read (after 300 ms, as everywhere)
        Rectangle {
            id: runLine
            visible: win.mode === "text" && Shot.reading && waited.done
            anchors.bottom: bar.top; x: bar.x; width: bar.width; height: 1; color: "transparent"; clip: true
            Rectangle {
                width: parent.width * 0.3; height: 1; color: Theme.ink2
                NumberAnimation on x { from: -runLine.width * 0.3; to: runLine.width; duration: 1100; loops: Animation.Infinite; running: runLine.visible }
            }
            Timer { id: waited; property bool done: false; interval: 300; running: Shot.reading; onTriggered: done = true }
        }
        QtObject {
            id: flash
            property string text: ""
            function say(t) { text = t; flashOff.restart(); }
            property Timer off: Timer { id: flashOff; interval: 1600; onTriggered: flash.text = "" }
        }

        // ── keys ────────────────────────────────────────────────────────
        Item {
            id: body
            anchors.fill: parent
            focus: true
            Keys.onPressed: ev => {
                const ctrl = ev.modifiers & Qt.ControlModifier, shift = ev.modifiers & Qt.ShiftModifier;
                const k = ev.key;
                if (k === Qt.Key_Escape) win.stepBack();
                else if (win.video && !ctrl && k === Qt.Key_S) Shot.setSound(!Shot.sysOn, Shot.micOn);
                else if (win.video && !ctrl && k === Qt.Key_M) Shot.setSound(Shot.sysOn, !Shot.micOn);
                else if (win.video && (k === Qt.Key_C || k === Qt.Key_S || k === Qt.Key_E || k === Qt.Key_P)) {}
                else if (ctrl && shift && k === Qt.Key_C) win.copyText();
                else if (ctrl && k === Qt.Key_C) { if (win.mode === "text" && win.picked.length) win.copyText(); else win.finish("copy"); }
                else if (ctrl && k === Qt.Key_S) { if (!win.video) win.finish("save"); }
                else if (k === Qt.Key_Return || k === Qt.Key_Enter) { if (win.mode === "text" && win.picked.length) win.copyText(); else win.finish("done"); }
                else if (k === Qt.Key_Space) { win.sel = null; win.finish("done"); }
                else if (k === Qt.Key_E) win.finish("edit");
                else if (k === Qt.Key_P) Shot.pointer = !Shot.pointer;
                else if (ctrl && k === Qt.Key_A) { if (win.mode === "text" && Shot.words.length) { win.clearText(); win.ta = 0; win.tb = Shot.words.length - 1; } }
                else if (k === Qt.Key_T) win.setMode("text");
                else if (k === Qt.Key_A) win.setMode("area");
                else if (k === Qt.Key_V) win.setMode("video");
                else if (win.sel && (k === Qt.Key_Left || k === Qt.Key_Right || k === Qt.Key_Up || k === Qt.Key_Down)) {
                    const d = (ctrl ? 10 : 1) * Math.max(1, Math.round(win.k));
                    const dx = k === Qt.Key_Left ? -d : k === Qt.Key_Right ? d : 0, dy = k === Qt.Key_Up ? -d : k === Qt.Key_Down ? d : 0;
                    const s = win.sel;
                    win.sel = shift ? { x: s.x, y: s.y, w: Math.max(4, Math.min(win.fw - s.x, s.w + dx)), h: Math.max(4, Math.min(win.fh - s.y, s.h + dy)) }
                                    : { x: Math.max(0, Math.min(win.fw - s.w, s.x + dx)), y: Math.max(0, Math.min(win.fh - s.h, s.y + dy)), w: s.w, h: s.h };
                } else return;
                ev.accepted = true;
            }
        }
    }
}
