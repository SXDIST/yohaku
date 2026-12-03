pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services
import "search.js" as Search

// Launcher: apps and open windows, fuzzy search, a calculator in the query line. Rows carry the app's icon
// in bone; the right side previews the selected item, its icon as a halftone of dots like the wallpaper.
// Exists only while open; the app list is prepared once per open, then each keystroke is one fuzzysort pass.
// The desktop entries themselves are scanned once at idle after start (shell.qml), so it opens at once.
//
//   ↵ open · ⇥ actions of the selected row · ↑↓ move · ⌃⇥ next tab · Esc close
//   ⇧↵ with no match runs the query in a terminal
Lazy {
    id: lazy
    exitMs: Math.round(700 * Theme._m) + Theme.mSlow     // the close plays the open backwards (components/Reverse)
    want: Ui.open === "launcher"

    PanelWindow {
        id: win
        screen: Ui.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "yohaku-launcher"
        // closing takes about as long as opening: the keyboard and the pointer go back at once
        WlrLayershell.keyboardFocus: panel.leaving ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
        mask: panel.leaving ? passThrough : null
        property Region passThrough: Region {}

        readonly property int limit: 50
        // the panel has one height whatever is shown: nine rows tall (lower than Settings), fewer on a short
        // screen (or at a large scale), so the whole panel fits; the body is exactly that many rows
        readonly property int visibleRows: Math.max(3, Math.min(9, Math.floor((height - Theme.px(64 + 48 + 96 + 52) - Theme.s2 * 2) / Theme.px(64))))
        readonly property real bodyH: visibleRows * Theme.px(64) + Theme.s2 * 2
        property int tab: 0                       // 0 apps · 1 windows
        property var apps: []
        property var windows: []
        property var results: []
        property int total: 0
        property real calcValue: NaN
        property int sel: 0
        property bool actions: false              // ⇥: the rows are the selected item's actions
        property var actionRows: []
        property var pointer: null                // last pointer position over the list, in window space
        property var actItem: null                // the item whose actions the rows show
        property bool settled: false              // rows created after the opening animation do not fade in
        Timer { interval: 400; running: true; onTriggered: win.settled = true }

        // ── data ────────────────────────────────────────────────────────
        function countUse(key) { Launches.count(key); }

        // desktop entries are scanned asynchronously and arrive one by one: prepare once per batch
        readonly property var entries: DesktopEntries.applications.values
        // (a change also comes with the window itself, carrying the list prepared on completion: skip it)
        property var preparedFrom: []
        onEntriesChanged: Qt.callLater(() => {
            const a = entries || [], b = preparedFrom;
            if (a.length !== b.length || a.some((e, i) => e !== b[i])) prepare();
        })
        Component.onCompleted: { win.typedOn(); prepare(); }
        // typed into the start panel: the query goes on from there
        Connections { target: Ui; function onLauncherQueryChanged() { win.typedOn(); } }
        function typedOn() {
            if (!Ui.launcherQuery) return;
            input.insert(input.cursorPosition, Ui.launcherQuery);
            Ui.launcherQuery = "";
        }

        function prepare() {
            preparedFrom = Array.from(entries || []);
            apps = Search.prepareApps(entries);
            const open = Niri.windowList();
            windows = Search.prepareWindows(open);
            // "open on 02": which workspace an app already has a window on, and how many it has
            const where = {}, many = {};
            for (const w of open) {
                const id = w.appId.toLowerCase();
                if (!(id in where)) where[id] = w.ws;
                many[id] = (many[id] || 0) + 1;
            }
            const byId = {};
            for (const a of apps) {
                const id = [a.klass, a.key.toLowerCase(), a.name.toLowerCase()].find(k => k in where);
                a.openOn = id ? where[id] : 0;
                a.windows = id ? many[id] : 0;
                byId[a.klass] = byId[a.key.toLowerCase().replace(/\.desktop$/, "")] = a;
            }
            for (const w of windows) {                // a window shows its app's icon
                const a = byId[w.win.appId.toLowerCase()];
                w.icon = a ? a.icon : w.win.appId;
                w.app = a ? a.name : w.win.appId;
            }
            refresh();
        }

        function refresh() {
            const q = input.text.trim();
            const pool = tab === 0 ? apps : windows;
            total = pool.length;
            const v = tab === 0 ? Search.calc(q) : null;
            calcValue = v === null ? NaN : v;
            results = Search.run(q, pool, Prefs.launcherSort === "name" ? ({}) : Launches.uses, limit);
            actions = false;
            sel = 0;
        }

        function describe(it) {
            if (it.kind === "window") return it.win.appId + (it.win.ws ? " · on " + String(it.win.ws).padStart(2, "0") : "");
            const d = it.generic || it.comment;
            return it.openOn ? (d ? d + " · " : "") + "open on " + String(it.openOn).padStart(2, "0") : d;
        }

        // rows the list shows: calculator, results, or the selected item's actions
        readonly property var rows: {
            if (actions) return actionRows;
            const out = [];
            if (!isNaN(calcValue)) out.push({ kind: "calc", name: "= " + calcValue, desc: "Copy to clipboard", cat: "calc", hl: [] });
            for (const r of results) out.push({ kind: r.item.kind, item: r.item, name: r.item.name, desc: describe(r.item), cat: r.item.cat, hl: r.hl });
            return out;
        }

        function openActions() {
            const r = rows[sel];
            if (!r || !r.item || r.item.kind !== "app") return;
            const it = r.item, out = [{ kind: "act", name: "Open", desc: it.name, cat: "", run: () => launch(it) }];
            if (it.openOn) out.push({ kind: "act", name: "Go to window", desc: "on " + String(it.openOn).padStart(2, "0"), cat: "", run: () => goTo(it) });
            const acts = it.entry.actions || [];
            for (let i = 0; i < acts.length; i++) {
                const a = acts[i];
                out.push({ kind: "act", name: a.name, desc: it.name, cat: "", run: () => { countUse(it.key); spawnAction(a); } });
            }
            actionRows = out; actItem = it; actions = true; sel = 0;
        }

        // ── doing things ────────────────────────────────────────────────
        function launch(it) {
            countUse(it.key);
            const e = it.entry;
            let argv = Search.toArray(e.command);
            if (!argv.length) { e.execute(); return; }
            if (e.runInTerminal) argv = Prefs.termArgv(argv);
            if (e.workingDirectory) argv = ["env", "-C", e.workingDirectory].concat(argv);
            Niri.spawn(argv);
        }
        // through niri, as launch() does: niri's environment follows Settings (the cursor theme, for X11
        // apps), while the shell's own stays as it was when the shell started
        function spawnAction(a) {
            const argv = Search.toArray(a.command);
            if (argv.length) Niri.spawn(argv); else a.execute();
        }
        function goTo(it) {
            const w = Niri.windowList().find(w => w.appId.toLowerCase() === it.klass || w.appId.toLowerCase() === it.key.toLowerCase());
            if (w) Niri.focusWindow(w.id);
        }
        function accept(shift) {
            const r = rows[sel];
            if (!r) {
                const q = input.text.trim();
                if (!q) return;
                // in a terminal: it stays open after the command, until Enter
                if (shift || !Prefs.webUrl(q)) Niri.spawn(Prefs.termArgv(["sh", "-c", q + '; printf "\\n[%s] " "$?"; read _']));
                else Niri.spawn(Prefs.browser ? Prefs.browser.split(/\s+/).filter(a => a).concat([Prefs.webUrl(q)]) : ["xdg-open", Prefs.webUrl(q)]);
            } else if (r.kind === "calc") Quickshell.execDetached(["wl-copy", String(calcValue)]);
            else if (r.kind === "act") r.run();
            else if (r.kind === "window") { countUse(r.item.key); Niri.focusWindow(r.item.win.id); }
            else launch(r.item);
            Ui.close();
        }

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
            width: Math.min(Theme.px(1240), parent.width - Theme.px(48))   // a small screen (or a large scale) narrows it
            height: col.implicitHeight
            x: Math.round((parent.width - width) / 2)
            // centred on the screen like Settings
            y: Math.max(Theme.px(24), Math.round((parent.height - height) / 2)) + (panel.gone ? Theme.px(10) : 0)
            opacity: panel.gone ? 0 : 1
            Behavior on y { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: panel.out ? Theme.easeOut : Theme.easeEmph } }
            Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
            MouseArea { anchors.fill: parent }   // clicks on the panel don't reach the scrim

            Column {
                id: col
                width: parent.width

                // tabs
                Item {
                    width: parent.width; height: Theme.px(48)
                    Row {
                        id: tabs
                        x: Theme.px(28); height: parent.height
                        spacing: Theme.px(26)
                        Repeater {
                            model: ["Apps", "Windows"]
                            TypeOn {
                                required property string modelData
                                required property int index
                                anchors.verticalCenter: parent.verticalCenter
                                label: true; to: modelData; delay: 40 + index * 110; step: 30
                                color: index === win.tab ? Theme.ink : Theme.ink3
                                Behavior on color { ColorAnimation { duration: Theme.mBase } }
                                MouseArea { anchors.fill: parent; anchors.margins: -10; onClicked: { win.tab = parent.index; win.refresh(); } }
                            }
                        }
                    }
                    Rectangle {   // one underline, slides between tabs
                        readonly property Item at: tabs.children[win.tab] || null
                        x: tabs.x + (at ? at.x : 0); width: at ? at.width - Theme.tLabel * 0.22 : 0
                        anchors.bottom: parent.bottom
                        height: 1; color: Theme.ink
                        Behavior on x { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
                        Behavior on width { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
                    }
                    Text {
                        anchors { right: parent.right; rightMargin: Theme.px(28); verticalCenter: parent.verticalCenter }
                        text: "開"; color: Theme.ink3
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
                        onTextChanged: win.refresh()
                        // the hint types itself as the launcher opens (components/TypeOn, the OSD's way); Ctrl Tab
                        // backspaces it and types the other tab's
                        TypeOn {
                            visible: !input.text
                            to: win.tab === 0 ? "Open…" : "Go to…"
                            color: Theme.ink3
                            font: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(40), weight: Font.Light, italic: true })
                            delay: 60; step: 50
                        }
                        Keys.onPressed: ev => {
                            const n = win.rows.length;
                            if (ev.key === Qt.Key_Escape) { if (win.actions) win.actions = false; else Ui.close(); }
                            else if (ev.key === Qt.Key_Down || (ev.key === Qt.Key_N && ev.modifiers & Qt.ControlModifier)) { if (n) win.sel = (win.sel + 1) % n; }
                            else if (ev.key === Qt.Key_Up || (ev.key === Qt.Key_P && ev.modifiers & Qt.ControlModifier)) { if (n) win.sel = (win.sel - 1 + n) % n; }
                            else if (ev.key === Qt.Key_Tab && ev.modifiers & Qt.ControlModifier) { win.tab = 1 - win.tab; win.refresh(); }
                            else if (ev.key === Qt.Key_Tab || ev.key === Qt.Key_Backtab) { if (win.actions) win.actions = false; else win.openActions(); }
                            else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) win.accept(ev.modifiers & Qt.ShiftModifier);
                            else return;
                            ev.accepted = true;
                        }
                    }
                    Text {
                        id: counter
                        anchors { right: parent.right; rightMargin: Theme.px(28); verticalCenter: parent.verticalCenter; verticalCenterOffset: Theme.px(8) }
                        text: win.actions ? "actions" : (input.text ? win.results.length + " / " : "") + win.total
                        color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tLabel
                        renderType: Text.NativeRendering
                    }
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink4 }
                }

                // body: the rows on the left, the selected item on the right
                Item {
                    width: parent.width
                    height: win.bodyH

                    Column {
                        id: leftCol
                        width: Theme.px(700)

                        // nothing matched: say so and offer what the query could still mean
                        Column {
                            visible: !win.rows.length && input.text.trim() !== ""
                            width: parent.width
                            topPadding: Theme.px(22); bottomPadding: Theme.px(10)
                            // typed too: another query backspaces to what the two share and types the rest
                            Item {
                                width: parent.width; height: nothingCalled.height + Theme.px(14)
                                TypeOn {
                                    id: nothingCalled
                                    x: Theme.px(28)
                                    to: "Nothing called “" + input.text.trim() + "”."
                                    color: Theme.ink2
                                    font: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(18), italic: true })
                                    step: 22
                                }
                            }
                            Repeater {
                                model: (Prefs.webSearch === "off" ? [] : [{ icon: "search", text: "Search the web for “" + input.text.trim() + "”", key: "↵" }])
                                        .concat([{ icon: "external-link", text: "Run “" + input.text.trim() + "” in a terminal", key: Prefs.webSearch === "off" ? "↵" : "⇧↵" }])
                                Item {
                                    required property var modelData
                                    required property int index
                                    width: parent.width; height: Theme.px(40)
                                    Rectangle { anchors.fill: parent; color: Theme.raised; visible: parent.index === 0 }
                                    Rectangle { width: 2; height: parent.height; color: Theme.ink; visible: parent.index === 0 }
                                    Icon { x: Theme.px(28); anchors.verticalCenter: parent.verticalCenter; name: parent.modelData.icon; color: Theme.ink3 }
                                    Text {
                                        x: Theme.px(28 + 16 + 14); anchors.verticalCenter: parent.verticalCenter
                                        text: parent.modelData.text; color: parent.index === 0 ? Theme.ink : Theme.ink2
                                        font.family: Theme.fUi; font.pixelSize: Theme.px(14)
                                    }
                                    Key { anchors { right: parent.right; rightMargin: Theme.px(28); verticalCenter: parent.verticalCenter } text: parent.modelData.key }
                                }
                            }
                        }

                        // results
                        ScrollList {
                            id: list
                            width: parent.width
                            readonly property int rowH: Theme.px(64)
                            height: Math.min(count, win.visibleRows) * rowH + (count ? Theme.s2 * 2 : 0)
                            topMargin: count ? Theme.s2 : 0; bottomMargin: topMargin
                            clip: true
                            interactive: count > win.visibleRows
                            notch: rowH * 2
                            model: win.rows
                            currentIndex: win.sel
                            highlightMoveDuration: 0
                            highlightFollowsCurrentItem: true
                            // the range is in view space, where the rows start below topMargin: a fully shown row is inside it
                            preferredHighlightBegin: topMargin; preferredHighlightEnd: height - bottomMargin
                            highlightRangeMode: ListView.ApplyRange
                            Behavior on height { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeOut } }

                            highlight: Rectangle {
                                color: Theme.raised
                                Rectangle { width: 2; height: parent.height; color: Theme.ink }
                            }
                            delegate: Item {
                                id: row
                                required property var modelData
                                required property int index
                                readonly property bool current: ListView.isCurrentItem
                                width: list.width; height: list.rowH
                                // on open the rows arrive one after another, 24 ms apart (and go back the same way on close)
                                Arrive { on: !win.settled; delay: 60 + row.index * 24 }
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    // only a pointer that really moves selects: Qt also sends hover events when
                                    // rows slide under a still pointer, and those must not steal the selection
                                    onPositionChanged: m => {
                                        const p = mapToItem(null, m.x, m.y);
                                        // and only a row shown whole: one peeking past the edge would scroll the list
                                        // under the pointer, and the next row would peek in its place
                                        const top = row.y - list.contentY, whole = top >= list.topMargin - 0.5
                                                    && top + row.height <= list.height - list.bottomMargin + 0.5;
                                        if (whole && win.pointer && (p.x !== win.pointer.x || p.y !== win.pointer.y)) win.sel = row.index;
                                        win.pointer = p;
                                    }
                                    onClicked: { win.sel = row.index; win.accept(false); }
                                }
                                Text {
                                    x: Theme.px(28); y: Theme.px(17)
                                    text: String(row.index + 1).padStart(2, "0")
                                    color: row.current ? Theme.ink2 : Theme.ink3
                                    font.family: Theme.fMono; font.pixelSize: Theme.tLabel
                                    renderType: Text.NativeRendering
                                }
                                AppIcon {
                                    x: Theme.px(28 + 30 + 18); anchors.verticalCenter: parent.verticalCenter
                                    width: Theme.px(32); height: width
                                    icon: row.modelData.item ? row.modelData.item.icon || "" : ""
                                    opacity: row.current ? 1 : 0.55
                                    Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
                                }
                                Column {
                                    x: Theme.px(28 + 30 + 18 + 32 + 18); y: Theme.px(13)
                                    width: parent.width - x - cat.width - Theme.px(28 + 14)
                                    spacing: Theme.px(4)
                                    Text {
                                        width: parent.width
                                        text: Search.highlight(row.modelData.name || "", row.modelData.hl)
                                        textFormat: Text.StyledText
                                        elide: Text.ElideRight
                                        color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.tTitle
                                    }
                                    Text {
                                        width: parent.width
                                        text: row.modelData.desc || ""
                                        elide: Text.ElideRight
                                        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
                                    }
                                }
                                Label {
                                    id: cat
                                    anchors { right: parent.right; rightMargin: Theme.px(28); verticalCenter: parent.verticalCenter }
                                    text: row.modelData.cat || ""
                                    color: row.current ? Theme.ink2 : Theme.ink3
                                }
                            }
                        }
                    }
                    Rectangle { x: leftCol.width; width: 1; height: parent.height; color: Theme.ink4 }

                    Preview {
                        id: preview
                        height: win.bodyH
                        x: leftCol.width + 1
                        width: parent.width - x
                        row: win.actions ? null : win.rows[win.sel] || null
                        item: win.actions ? win.actItem : (row && row.item ? row.item : null)
                        calc: win.calcValue
                        uses: item ? Launches.uses[item.key] || 0 : 0
                        last: item ? Launches.last[item.key] || 0 : 0
                    }
                }

                // keys
                Item {
                    width: parent.width; height: Theme.px(52)
                    Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
                    Row {
                        x: Theme.px(28); anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.px(22)
                        Repeater {
                            model: win.actions ? [["↵", "Run"], ["⇥", "Back"], ["↑↓", "Move"]] : [["↵", "Open"], ["⇥", "Actions"], ["↑↓", "Move"]]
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
                        spacing: Theme.s2
                        Key { text: "ESC"; anchors.verticalCenter: parent.verticalCenter }
                        Label { text: "Close"; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
            }
        }
    }
}
