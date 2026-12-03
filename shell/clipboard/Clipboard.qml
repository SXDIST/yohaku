pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.components
import qs.services
import "clip.js" as C
import "../services/binds.js" as B

// The clipboard's history (Super+V): what was copied, newest first, in chapters by day (Today, Yesterday, This
// week, Before); pinned entries carry a pin, stay through the limit and through Clear history, and have a tab of
// their own. The launcher's frame: tabs, a query line (every word must be in the entry, its app or its kind), the
// list on the left, the chosen entry whole on the right. Removing writes a line away (a caret backspaces it, the
// empty line closes); Clear history writes away every line that is not pinned, from the bottom up.
// services/Clip keeps the history (scripts/yohaku-clip); this window reads its index.json only while open.
//
//   ↵ paste (Settings → Clipboard: or copy) · ⇧↵ the other · ⇥ pin · Del remove · ⌃1…9 that one · ⌃O open · ⌃E draw
//   ⌃⇥ next tab · ↑↓ PgUp PgDn move · Esc clear the query, then close
Lazy {
    id: lazy
    exitMs: Math.round(700 * Theme._m) + Theme.mSlow     // the close plays the open backwards (components/Reverse)
    want: Ui.open === "clipboard"

    PanelWindow {
        id: win
        screen: Ui.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "yohaku-clipboard"
        WlrLayershell.keyboardFocus: panel.leaving ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
        mask: panel.leaving ? passThrough : null
        property Region passThrough: Region {}

        // ── the history ─────────────────────────────────────────────────
        property var items: []                    // index.json's, newest first
        property var byId: ({})
        property bool loaded: false
        // what this window did and the file does not say yet: removed ids, pins turned
        property var gone: ({})
        property var pinOver: ({})
        FileView {
            id: file
            path: Clip.index
            blockLoading: true
            printErrors: false
            watchChanges: true
            onFileChanged: reload()
            onLoaded: win.load(text())
            onLoadFailed: win.load("")
        }
        property bool ready: false                // the window is made: the list can be built
        Component.onCompleted: { ready = true; rebuild(); }
        function load(t) {
            let d = null;
            try { d = t ? JSON.parse(t) : { items: [] }; } catch (e) { return; }      // half written: the next change brings it
            const list = d.items || [], map = {}, ids = {};
            for (const it of list) { map[it.id] = it; ids[it.id] = true; }
            // the file caught up: forget what it now says itself
            const g = {}, p = {};
            for (const id in gone) if (ids[id]) g[id] = true;
            for (const id in pinOver) if (map[id] && !!map[id].pinned !== pinOver[id]) p[id] = pinOver[id];
            gone = g; pinOver = p;
            items = list; byId = map; loaded = true;
            if (ready) rebuild();
        }
        function pinned(it) { return it.id in pinOver ? pinOver[it.id] : !!it.pinned; }
        readonly property var live: items.filter(it => !gone[it.id])
        readonly property string newest: live.length ? live.reduce((a, b) => b.at > a.at ? b : a).id : ""
        readonly property int loose: live.filter(it => !pinned(it)).length

        // app ids → names, as the launcher would call them
        property var names: ({})
        function appName(id) {
            if (!id) return "";
            if (!(id in names)) {
                const e = DesktopEntries.heuristicLookup(id);
                names[id] = e && e.name ? e.name : id;
            }
            return names[id];
        }

        property real clock: Date.now()
        Timer { interval: 30000; repeat: true; running: true; onTriggered: win.clock = Date.now() }

        // ── what is shown ───────────────────────────────────────────────
        readonly property var tabs: ["All", "Pinned", "Text", "Pictures"]
        property int tab: 0
        // the query's words. build() splits the text itself: onTextChanged runs before this binding catches up,
        // and a list built from it would lag a keystroke behind (an emptied query still filtering by the last word)
        function wordsOf(t) { return t.toLowerCase().split(/\s+/).filter(w => w); }
        readonly property var words: wordsOf(input.text)
        property int shown: 0                     // entries that match
        function tabOk(it) {
            return tab === 0 || (tab === 1 ? pinned(it) : tab === 2 ? it.kind !== "image" : it.kind === "image");
        }
        // [{key, rid, title, count, n, first}]: chapters (rid "") and entries
        function build() {
            const out = [], w = wordsOf(input.text);
            const list = live.filter(it => tabOk(it) && C.matches(it, w, appName(it.app)));
            shown = list.length;
            let n = 0;
            const entry = it => out.push({ key: "i:" + it.id, rid: it.id, title: "", count: 0, n: ++n, first: out.length === 0 });
            if (w.length || tab === 1) {
                // found ones, or the pinned: no chapters; a search puts the pinned first
                const p = list.filter(it => pinned(it)), l = list.filter(it => !pinned(it));
                (tab === 1 ? list : p.concat(l)).forEach(entry);
                return out;
            }
            let ch = "";
            for (const it of list) {
                const c = C.chapter(it.at, clock);
                if (c !== ch) {
                    ch = c;
                    out.push({ key: "h:" + c, rid: "", title: C.CHAPTER[c], count: list.filter(x => C.chapter(x.at, clock) === c).length, n: 0, first: out.length === 0 });
                }
                entry(it);
            }
            return out;
        }

        // the list's model follows build() by inserting, moving and removing, so lines that stay keep their
        // delegate (a line being written away goes on), and the list can animate what comes and goes
        ListModel { id: rows }
        property bool quiet: true                 // no add / displace animation: the first fill (the rows Arrive), lines already closed
        function rebuild() {
            const next = build();
            const keys = {};
            for (const r of next) keys[r.key] = true;
            for (let i = rows.count - 1; i >= 0; i--) if (!keys[rows.get(i).key]) rows.remove(i);
            for (let i = 0; i < next.length; i++) {
                const r = next[i];
                if (i < rows.count && rows.get(i).key === r.key) {
                    const o = rows.get(i);
                    if (o.count !== r.count || o.n !== r.n || o.first !== r.first || o.title !== r.title) rows.set(i, r);
                    continue;
                }
                let j = -1;
                for (let k = i + 1; k < rows.count; k++) if (rows.get(k).key === r.key) { j = k; break; }
                if (j >= 0) { rows.move(j, i, 1); rows.set(i, r); }
                else rows.insert(i, r);
            }
            // the chosen one stays chosen; gone, the one now in its place
            let s = selId ? indexOf(selId) : -1;
            if (s < 0) s = firstEntry(Math.min(Math.max(sel, 0), rows.count - 1));
            sel = s;
            loud.restart();
        }
        Timer { id: loud; interval: 120; onTriggered: win.quiet = false }
        function indexOf(id) { for (let i = 0; i < rows.count; i++) if (rows.get(i).rid === id) return i; return -1; }
        // the first entry at or after i (else before it)
        function firstEntry(i) {
            for (let k = Math.max(0, i); k < rows.count; k++) if (rows.get(k).rid && !wiping[rows.get(k).rid]) return k;
            for (let k = Math.min(i, rows.count - 1); k >= 0; k--) if (rows.get(k).rid && !wiping[rows.get(k).rid]) return k;
            return -1;
        }
        function requery() { selId = ""; sel = -1; rebuild(); sel = firstEntry(0); list.positionViewAtBeginning(); }

        property int sel: -1
        property string selId: ""
        onSelChanged: {
            selId = sel >= 0 && sel < rows.count ? rows.get(sel).rid : "";
            if (sel >= 0) {
                if (sel <= 1) list.positionViewAtBeginning();
                else list.positionViewAtIndex(sel, ListView.Contain);
            }
        }
        readonly property var chosen: selId && byId[selId] && !gone[selId] ? byId[selId] : null
        property var pointer: null
        function move(d) {
            let i = sel;
            do { i += d; } while (i >= 0 && i < rows.count && (!rows.get(i).rid || wiping[rows.get(i).rid]));
            if (i >= 0 && i < rows.count) sel = i;
        }
        function page(d) {
            const n = Math.max(1, Math.floor(list.height / Theme.px(60)) - 1);
            for (let k = 0; k < n; k++) { const before = sel; move(d); if (sel === before) break; }
        }

        // ── doing things ────────────────────────────────────────────────
        // ↵: paste, or only copy (Settings → Clipboard → Choosing pastes); ⇧↵ the other
        function accept(id, other) {
            if (!id || !byId[id]) return;
            const paste = Prefs.data.clipPaste !== !!other;
            Ui.close();
            if (paste) Clip.paste(id); else Clip.copy(id);
        }
        function togglePin(id) {
            const it = byId[id];
            if (!it || wiping[id]) return;
            const on = !pinned(it);
            const p = Object.assign({}, pinOver);
            p[id] = on;
            pinOver = p;
            Clip.pin(id, on);
            if (tab === 1 && !on) {           // leaving the Pinned tab: it goes the way a removed one does, and stays
                wipe([id], "unpin");
                return;
            }
            rebuild();
        }
        function open(id) {
            const it = byId[id];
            if (!it) return;
            const k = C.kindOf(it), t = (it.text || "").trim();
            let target = "";
            if (k === "image") target = Clip.dir + "/" + it.file;
            else if (k === "link") target = /^\w+:\/\//.test(t) ? t : "https://" + t;
            else if (k === "email") target = "mailto:" + t;
            else if (k === "path") target = t.split("\n")[0].trim().replace(/^~(?=\/)/, Quickshell.env("HOME"));
            if (!target) return;
            Ui.close();
            Niri.spawn(["xdg-open", target]);
        }
        function edit(id) {
            const it = byId[id];
            if (!it || it.kind !== "image") return;
            Ui.close();
            Shot.take("edit", Clip.dir + "/" + it.file);
        }
        function remove(id) {
            if (!id || wiping[id]) return;
            const i = indexOf(id);
            wipe([id], "remove");
            if (sel === i) { move(1); if (sel === i) move(-1); if (sel === i) sel = -1; }
        }
        function act(what) {
            const id = selId;
            if (what === "paste") accept(id, false);
            else if (what === "copy") accept(id, true);
            else if (what === "pin") togglePin(id);
            else if (what === "open") open(id);
            else if (what === "edit") edit(id);
            else if (what === "remove") remove(id);
        }
        // Clear history asks once more: the first press says what it will do, a second within 4 s does it
        property bool arming: false
        Timer { id: disarm; interval: 4000; onTriggered: win.arming = false }
        function clearAll() {
            if (!loose) return;
            if (!arming) { arming = true; disarm.restart(); return; }
            arming = false; disarm.stop();
            wipe(live.filter(it => !pinned(it)).map(it => it.id), "clear");
        }

        // ── writing lines away (as the notifications column does): the lines of `ids` in view go from the bottom
        // up, a chapter goes with its last line, and the store is told once the last caret is done
        property var wiping: ({})
        property int wipeTop: 0
        property int wipeEnd: 0
        property bool wipeClears: false           // all that is not pinned: one `clear` instead of a list
        property var wipeKeep: ({})               // unpinned on the Pinned tab: they leave the list, not the history
        readonly property int wipeStep: 26
        // how: "remove" · "clear" · "unpin"
        function wipe(ids, how) {
            ids = ids.filter(id => !wiping[id]);
            if (!ids.length) return;
            const w = Object.assign({}, wiping);
            for (const id of ids) w[id] = true;
            const top = Math.max(0, list.indexAt(0, list.contentY + list.topMargin));
            let end = list.indexAt(0, list.contentY + list.height - 1);
            if (end < 0) end = rows.count - 1;
            let lo = -1, hi = -1;
            for (let i = top; i <= end && i < rows.count; i++) if (w[rows.get(i).rid] || isEmptied(i, w)) { if (lo < 0) lo = i; hi = i; }
            wipeTop = Math.max(0, lo); wipeEnd = Math.max(0, hi);
            wipeClears = wipeClears || how === "clear";
            if (how === "unpin") { const k = Object.assign({}, wipeKeep); for (const id of ids) k[id] = true; wipeKeep = k; }
            wiping = w;
            wipeAll.interval = Math.round(((wipeEnd - wipeTop) * wipeStep + 600 + Theme.mBase + 400) * Theme._m) + 1;
            wipeAll.restart();
        }
        // a chapter whose every line is going
        function isEmptied(i, w) {
            const r = i >= 0 && i < rows.count ? rows.get(i) : null;   // a delegate on its way out asks with a stale index
            if (!r || r.rid) return false;
            let any = false;
            for (let k = i + 1; k < rows.count && rows.get(k).rid; k++) { if (!w[rows.get(k).rid]) return false; any = true; }
            return any;
        }
        function wipeDelay(i) { return (wipeEnd - Math.max(wipeTop, Math.min(wipeEnd, i))) * wipeStep; }
        property int writing: 0
        function wiped() { Qt.callLater(() => { if (win.writing <= 0 && Object.keys(win.wiping).length) win.finishWipe(); }); }
        function finishWipe() {
            wipeAll.stop();
            const ids = Object.keys(wiping).filter(id => !wipeKeep[id]);
            const g = Object.assign({}, gone);
            for (const id of ids) g[id] = true;
            if (wipeClears) Clip.clear(); else Clip.remove(ids);
            wiping = ({}); writing = 0; wipeClears = false; wipeKeep = ({});
            gone = g;
            quiet = true;                         // the lines closed already: nothing more to move
            rebuild();
        }
        Timer { id: wipeAll; onTriggered: win.finishWipe() }
        Component.onDestruction: if (Object.keys(wiping).length) finishWipe()

        // ── look ────────────────────────────────────────────────────────
        Rectangle {
            anchors.fill: parent
            color: Theme.scrim
            opacity: panel.gone ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
            MouseArea { anchors.fill: parent; onClicked: Ui.close() }
        }

        Panel {
            id: panel
            leaving: !lazy.shown
            width: Math.min(Theme.px(1240), parent.width - Theme.px(48))
            height: col.implicitHeight
            x: Math.round((parent.width - width) / 2)
            y: Math.max(Theme.px(40), Math.min(Theme.px(200), Math.round((parent.height - height) / 2))) + (panel.gone ? Theme.px(10) : 0)
            opacity: panel.gone ? 0 : 1
            Behavior on y { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: panel.out ? Theme.easeOut : Theme.easeEmph } }
            Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
            MouseArea { anchors.fill: parent }

            Column {
                id: col
                width: parent.width

                // tabs
                Item {
                    width: parent.width; height: Theme.px(48)
                    Row {
                        id: tabRow
                        x: Theme.px(28); height: parent.height
                        spacing: Theme.px(26)
                        Repeater {
                            model: win.tabs
                            TypeOn {
                                required property string modelData
                                required property int index
                                anchors.verticalCenter: parent.verticalCenter
                                label: true; to: modelData; delay: 40 + index * 90; step: 30
                                color: index === win.tab ? Theme.ink : Theme.ink3
                                Behavior on color { ColorAnimation { duration: Theme.mBase } }
                                MouseArea { anchors.fill: parent; anchors.margins: -10; cursorShape: Qt.PointingHandCursor
                                    onClicked: { win.tab = parent.index; win.requery(); } }
                            }
                        }
                    }
                    Rectangle {   // one underline, slides between tabs
                        readonly property Item at: tabRow.children[win.tab] || null
                        x: tabRow.x + (at ? at.x : 0); width: at ? at.width - Theme.tLabel * 0.22 : 0
                        anchors.bottom: parent.bottom
                        height: 1; color: Theme.ink
                        Behavior on x { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
                        Behavior on width { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
                    }
                    Text {
                        anchors { right: parent.right; rightMargin: Theme.px(28); verticalCenter: parent.verticalCenter }
                        text: "貼"; color: Theme.ink3
                        font.family: Theme.fCjk; font.pixelSize: Theme.px(15)
                    }
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink4 }
                }

                // query
                Item {
                    width: parent.width; height: Theme.px(96)
                    Icon {
                        x: Theme.px(28); anchors.verticalCenter: parent.verticalCenter
                        name: "search"; size: Theme.px(20); color: Theme.ink3
                    }
                    TextInput {
                        id: input
                        x: Theme.px(28 + 20 + 18)
                        width: parent.width - x - counter.width - Theme.px(28 + 18)
                        anchors.verticalCenter: parent.verticalCenter
                        focus: true
                        color: Theme.ink
                        selectionColor: Theme.ink4
                        selectedTextColor: Theme.ink
                        font.family: Theme.fDisplay; font.pixelSize: Theme.px(40); font.weight: Font.Light
                        clip: true
                        cursorDelegate: Rectangle {
                            width: 1; color: Theme.ink
                            SequentialAnimation on opacity {
                                loops: Animation.Infinite
                                PauseAnimation { duration: 600 }
                                NumberAnimation { to: 0; duration: 1 }
                                PauseAnimation { duration: 500 }
                                NumberAnimation { to: 1; duration: 1 }
                            }
                        }
                        onTextChanged: win.requery()
                        TypeOn {
                            visible: !input.text
                            to: ["Paste…", "Pinned…", "Find in text…", "Pictures…"][win.tab]
                            color: Theme.ink3
                            font: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(40), weight: Font.Light, italic: true })
                            delay: 60; step: 50
                        }
                        Keys.onPressed: ev => {
                            const k = ev.key, ctrl = ev.modifiers & Qt.ControlModifier, shift = ev.modifiers & Qt.ShiftModifier;
                            if (k === Qt.Key_Escape) { if (win.arming) win.arming = false; else if (input.text) input.text = ""; else Ui.close(); }
                            else if (k === Qt.Key_Down || (k === Qt.Key_N && ctrl)) win.move(1);
                            else if (k === Qt.Key_Up || (k === Qt.Key_P && ctrl)) win.move(-1);
                            else if (k === Qt.Key_PageDown) win.page(1);
                            else if (k === Qt.Key_PageUp) win.page(-1);
                            else if ((k === Qt.Key_Tab || k === Qt.Key_Backtab) && ctrl) { win.tab = (win.tab + (k === Qt.Key_Backtab || shift ? win.tabs.length - 1 : 1)) % win.tabs.length; win.requery(); }
                            else if (k === Qt.Key_Tab) win.togglePin(win.selId);
                            else if (k === Qt.Key_Return || k === Qt.Key_Enter) win.accept(win.selId, shift);
                            else if (k === Qt.Key_Delete && shift) win.clearAll();
                            else if (k === Qt.Key_Delete) win.remove(win.selId);
                            else if (k === Qt.Key_O && ctrl) win.open(win.selId);
                            else if (k === Qt.Key_E && ctrl) win.edit(win.selId);
                            else if (ctrl && k >= Qt.Key_1 && k <= Qt.Key_9) {
                                const n = k - Qt.Key_0;
                                for (let i = 0; i < rows.count; i++) if (rows.get(i).n === n) { win.accept(rows.get(i).rid, shift); break; }
                            }
                            else return;
                            ev.accepted = true;
                        }
                    }
                    Text {
                        id: counter
                        anchors { right: parent.right; rightMargin: Theme.px(28); verticalCenter: parent.verticalCenter; verticalCenterOffset: Theme.px(8) }
                        text: (input.text || win.tab ? win.shown + " / " : "") + win.live.length
                        color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tLabel
                        renderType: Text.NativeRendering
                    }
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink4 }
                }

                // body: the list on the left, the chosen entry on the right
                Item {
                    width: parent.width
                    height: Math.min(Theme.px(600), panel.parent.height - Theme.px(48 + 96 + 52 + 80))   // fits a short screen

                    ScrollList {
                        id: list
                        width: Theme.px(700); height: parent.height
                        topMargin: Theme.s2; bottomMargin: Theme.s2
                        clip: true
                        notch: Theme.px(60) * 2
                        model: rows
                        property bool settled: false
                        Timer { interval: 600; running: true; onTriggered: list.settled = true }
                        // a query typed or wiped, another tab, a new copy: lines that come fade and rise into place one
                        // after another (as they Arrive on open), lines that stay slide to their new place, lines that
                        // go fade quickly where they were
                        add: Transition {
                            id: comeIn
                            enabled: !win.quiet
                            SequentialAnimation {
                                PropertyAction { property: "opacity"; value: 0 }
                                PauseAnimation { duration: Math.round(Math.min(12, Math.max(0, comeIn.ViewTransition.index - (comeIn.ViewTransition.targetIndexes[0] || 0))) * 18 * Theme._m) }
                                ParallelAnimation {
                                    NumberAnimation { property: "opacity"; to: 1; duration: Theme.mBase; easing.type: Easing.OutCubic }
                                    NumberAnimation { property: "y"; from: comeIn.ViewTransition.destination.y + Theme.px(4); to: comeIn.ViewTransition.destination.y
                                                      duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph }
                                }
                            }
                        }
                        remove: Transition {
                            enabled: !win.quiet
                            NumberAnimation { property: "opacity"; to: 0; duration: Theme.mFast; easing.type: Easing.InCubic }
                        }
                        displaced: Transition {
                            enabled: !win.quiet
                            NumberAnimation { property: "y"; duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph }
                            NumberAnimation { property: "opacity"; to: 1; duration: Theme.mFast }      // one caught fading in or out
                        }
                        move: Transition {
                            enabled: !win.quiet
                            NumberAnimation { property: "y"; duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph }
                            NumberAnimation { property: "opacity"; to: 1; duration: Theme.mFast }
                        }
                        delegate: ClipRow {
                            id: row
                            required property int index
                            required property string rid
                            required property string title
                            required property int count
                            required property int n
                            required property bool first
                            width: list.width
                            height: implicitHeight
                            it: rid ? win.byId[rid] || null : null
                            head: title
                            many: count
                            lead: first
                            number: n
                            current: index === win.sel
                            now: rid !== "" && rid === win.newest
                            words: win.words
                            clock: win.clock
                            dir: Clip.dir
                            app: it ? win.appName(it.app) : ""
                            pinned: !!it && win.pinned(it)
                            wiping: rid ? !!win.wiping[rid] : win.isEmptied(index, win.wiping)
                            wipeDelay: win.wipeDelay(index)
                            onWipeBegan: win.writing++
                            onWiped: { win.writing--; win.wiped(); }
                            Arrive { on: !list.settled; delay: 120 + Math.min(row.index, 12) * 22 }
                            onActivated: win.accept(rid, false)
                            onPinClicked: win.togglePin(rid)
                            onThrown: win.remove(rid)
                            // only a pointer that really moves chooses: rows sliding under a still one, or the
                            // list opening under it, do not
                            onHovered: p => {
                                if (win.pointer && (p.x !== win.pointer.x || p.y !== win.pointer.y) && win.sel !== row.index) win.sel = row.index;
                                win.pointer = p;
                            }
                        }
                    }

                    // nothing to show: say why
                    Column {
                        visible: rows.count === 0 && win.loaded
                        x: Theme.px(28); y: Theme.px(28)
                        width: list.width - Theme.px(56)
                        spacing: Theme.px(10)
                        TypeOn {
                            to: input.text.trim() ? "Nothing like “" + input.text.trim() + "”."
                                : win.tab === 1 ? "Nothing pinned yet."
                                : win.live.length ? (win.tab === 3 ? "No pictures." : "No text.")
                                : "Whatever you copy will wait here."
                            color: Theme.ink2
                            font: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(18), italic: true })
                            caret: true; delay: 200; step: 24
                        }
                        Text {
                            width: parent.width
                            wrapMode: Text.Wrap
                            text: !Clip.wanted ? "Keeping a history is off: Settings → Clipboard."
                                : win.tab === 1 && !input.text.trim() ? "⇥ pins the chosen entry: it stays through the limit and through Clear history."
                                : ""
                            visible: text !== ""
                            color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.tSmall
                        }
                    }

                    Rectangle { x: list.width; width: 1; height: parent.height; color: Theme.ink4 }

                    ClipPreview {
                        x: list.width + 1
                        width: parent.width - x; height: parent.height
                        clip: true
                        it: win.chosen
                        dir: Clip.dir
                        app: win.chosen ? win.appName(win.chosen.app) : ""
                        clock: win.clock
                        pinned: !!win.chosen && win.pinned(win.chosen)
                        now: !!win.chosen && win.chosen.id === win.newest
                        onAct: what => win.act(what)
                    }
                }

                // keys, Clear history
                Item {
                    width: parent.width; height: Theme.px(52)
                    Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
                    Row {
                        x: Theme.px(28); anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.px(22)
                        Repeater {
                            model: [["↵", Prefs.data.clipPaste ? "Paste" : "Copy"], ["⇥", "Pin"], ["Del", "Remove"], ["⌃⇥", "Tabs"]]
                            Row {
                                required property var modelData
                                spacing: Theme.s2
                                Key { text: parent.modelData[0]; anchors.verticalCenter: parent.verticalCenter }
                                Label { text: parent.modelData[1]; anchors.verticalCenter: parent.verticalCenter }
                            }
                        }
                    }
                    Row {
                        anchors { right: parent.right; rightMargin: Theme.px(28); verticalCenter: parent.verticalCenter }
                        spacing: Theme.px(22)
                        // asks once more; the pinned ones stay
                        Text {
                            id: clearWord
                            visible: win.loose > 0 || win.arming
                            anchors.verticalCenter: parent.verticalCenter
                            text: win.arming ? "Clear " + C.count(win.loose, "entry", "entries") + "? Pinned ones stay" : "Clear history"
                            color: win.arming ? Theme.signal : clearHit.containsMouse ? Theme.ink : Theme.ink2
                            Behavior on color { ColorAnimation { duration: Theme.mFast } }
                            font.family: Theme.fUi; font.pixelSize: Theme.tSmall
                            Rectangle { anchors.top: parent.bottom; anchors.topMargin: Theme.px(3); width: parent.width; height: 1; color: win.arming ? Theme.signal : Theme.ink3; visible: clearHit.containsMouse || win.arming }
                            MouseArea { id: clearHit; anchors.fill: parent; anchors.margins: -Theme.px(8); hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: win.clearAll() }
                        }
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.s1
                            Repeater {
                                model: B.pretty(B.keyOf("clipboard", Prefs.binds), Ui.modKey)
                                Key { required property string modelData; text: modelData; anchors.verticalCenter: parent.verticalCenter }
                            }
                        }
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.s2
                            Key { text: "ESC"; anchors.verticalCenter: parent.verticalCenter }
                            Label { text: "Close"; anchors.verticalCenter: parent.verticalCenter }
                        }
                    }
                }
            }
        }
    }
}
