pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.components
import qs.services
import "../launcher/search.js" as Search

// Start: the page's margin (余白) that 余 in the bar opens, a column the height of the screen at its left edge.
// On top, what is left (余): the day as dots, the half hours gone and the ones to come, and where you left off.
// Then an index, as a book has: the apps in chapters by what they are for, no icons, the workspace an app
// is open on at the end of its dotted line, and the home folders as the last chapter. Typing filters the index
// in place. At the foot the files used lately as footnotes, and the session in words.
// Lives only while open (see control/Control.qml for why it is a full-screen layer).
//
//   type: filter · ↑↓ move · ↵ open (no match: the launcher takes the words) · ⇥ the launcher · Esc clear, close
//   right click: an app is kept in the first chapter or let go; a footnote opens its folder
Lazy {
    id: lazy
    exitMs: Math.round(700 * Theme._m) + Theme.mSlow     // the close plays the open backwards (components/Reverse)
    required property var bar
    want: Ui.open === "start" && Ui.screen === bar.screen

    PanelWindow {
        id: win
        screen: lazy.bar.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Normal
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "yohaku-start"
        // closing, the keyboard goes back at once, unless the launcher is taking over: then the keys typed before
        // its window is there are passed on (the launcher is on the layer above and takes the focus when it maps)
        WlrLayershell.keyboardFocus: panel.leaving && !handing ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
        mask: panel.leaving ? passThrough : null
        property Region passThrough: Region {}
        property bool handing: false
        function toLauncher(q) { handing = true; Ui.launch(q); }
        // the launcher closed again: the keys are nobody's to pass on
        Connections { target: Ui; function onOpenChanged() { if (Ui.open !== "launcher") win.handing = false; } }

        MouseArea { anchors.fill: parent; onClicked: Ui.close() }

        Component.onCompleted: { Weather.watch(); prepare(); }
        Component.onDestruction: Weather.unwatch()

        readonly property string home: Quickshell.env("HOME")
        readonly property var loc: Qt.locale("en_GB")
        property real now: Date.now()
        Timer { interval: 30000; repeat: true; running: true; onTriggered: win.now = Date.now() }
        function hm(t) { return Qt.formatTime(new Date(t), Prefs.clock24 ? "HH:mm" : "h:mm AP"); }

        // ── what is left ────────────────────────────────────────────────
        readonly property string dayLine: {
            const h = new Date(now).getHours();
            const part = h >= 5 && h < 12 ? "morning" : h >= 12 && h < 18 ? "afternoon" : h >= 18 && h < 23 ? "evening" : "night";
            return loc.toString(new Date(now), "dddd") + " " + part;
        }
        // who: the first name from the account's full name (passwd), else the login name
        readonly property string user: Quickshell.env("USER") || ""
        property string realName: ""
        FileView {
            path: "/etc/passwd"; printErrors: false
            onLoaded: {
                const line = text().split("\n").find(l => l.startsWith(win.user + ":"));
                win.realName = line ? (line.split(":")[4] || "").split(",")[0].trim() : "";
            }
        }
        readonly property string firstName: {
            if (Ui.demo) return "Mira";
            const n = (realName || user).split(/\s+/)[0];
            return n ? n[0].toUpperCase() + n.slice(1) : "";
        }
        readonly property var today: Weather.days.length ? Weather.days[0] : null
        readonly property string leftLine: {
            const end = new Date(now); end.setHours(24, 0, 0, 0);
            const m = Math.max(0, Math.round((end.getTime() - now) / 60000));
            let s = Math.floor(m / 60) + " h " + String(m % 60).padStart(2, "0") + " m left";
            if (today && now < today.rise) s += " · sunrise " + hm(today.rise);
            else if (today && now < today.set) s += " · sunset " + hm(today.set);
            return s;
        }

        // ── apps and places, as chapters ────────────────────────────────
        readonly property var entries: DesktopEntries.applications.values
        property var apps: []
        property var places: []
        onEntriesChanged: Qt.callLater(prepare)
        Connections { target: Launches; function onPinsChanged() { Qt.callLater(win.rebuild); } }
        function prepare() {
            const list = Search.prepareApps(entries);
            const ws = {};
            for (const w of Niri.windowList()) { const id = String(w.appId).toLowerCase(); if (!(id in ws)) ws[id] = w.ws; }
            for (const a of list) {
                const id = [a.klass, a.key.toLowerCase(), a.name.toLowerCase()].find(k => k in ws);
                a.ws = id ? ws[id] : 0;
            }
            apps = list;
            rebuild();
        }
        // the chapters' names, and their order when nothing has been used yet
        readonly property var chapterNames: ({ kept: "Kept", terminal: "Terminal", code: "Code", web: "The web", chat: "Talk",
            media: "Listening and watching", graphics: "Pictures", office: "Writing", game: "Play", files: "Files",
            network: "Network", tool: "Tools", system: "System", settings: "Settings", app: "Everything else", places: "Places" })
        readonly property var chapterOrder: ["kept", "terminal", "code", "web", "chat", "media", "graphics", "office", "game",
                                             "files", "network", "tool", "system", "settings", "app"]
        function roman(n) {
            const r = [[10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]];
            let s = "";
            for (const [v, l] of r) while (n >= v) { s += l; n -= v; }
            return s;
        }

        property var rows: []
        property int sel: -1
        property int matches: 0
        function rebuild() {
            const q = input.text.trim(), uses = Launches.uses;
            let rank = null;
            if (q) {
                rank = {};
                // the launcher's search, but an index shows every match at once: what matched only by its generic
                // name or keywords stays only among the best few
                Search.run(q, apps, uses, 400).filter((r, i) => r.hl.length || i < 6).forEach((r, i) => rank[r.item.key] = { i: i, hl: r.hl });
            }
            const groups = {};
            for (const a of apps) {
                if (rank && !(a.key in rank)) continue;
                const ch = Launches.pinned(a.key) ? "kept" : a.cat;
                (groups[ch] = groups[ch] || []).push(a);
            }
            const ql = q.toLowerCase();
            const pl = places.filter(p => !q || p.name.toLowerCase().indexOf(ql) >= 0);
            const score = ch => groups[ch].reduce((s, a) => s + (uses[a.key] || 0), 0);
            const best = ch => Math.min.apply(null, groups[ch].map(a => rank[a.key].i));
            const order = Object.keys(groups).sort((x, y) => {
                if (rank) return best(x) - best(y);                        // the best match's chapter first
                if (x === "kept" || y === "kept") return x === "kept" ? -1 : 1;
                return score(y) - score(x) || chapterOrder.indexOf(x) - chapterOrder.indexOf(y);
            });
            const out = [];
            let n = 0;
            // the folders: last, unless one's name starts with what was typed ("dow": Downloads before the apps)
            const placesFirst = !!q && pl.some(p => p.name.toLowerCase().startsWith(ql));
            const pushPlaces = () => {
                out.push({ kind: "chapter", n: roman(++n), title: chapterNames.places });
                for (const p of pl) {
                    const at = q ? p.name.toLowerCase().indexOf(ql) : -1;
                    out.push({ kind: "place", name: p.name, path: p.path, glyph: p.glyph, side: "",
                               hl: at < 0 ? [] : Array.from({ length: ql.length }, (_, k) => at + k) });
                }
            };
            if (pl.length && placesFirst) pushPlaces();
            for (const ch of order) {
                const list = groups[ch].slice().sort((a, b) => rank ? rank[a.key].i - rank[b.key].i
                    : (uses[b.key] || 0) - (uses[a.key] || 0) || a.name.localeCompare(b.name));
                out.push({ kind: "chapter", n: roman(++n), title: chapterNames[ch] || ch });
                for (const a of list)
                    out.push({ kind: "app", app: a, name: a.name, icon: a.icon, hl: rank ? rank[a.key].hl : [],
                               side: a.ws ? String(a.ws).padStart(2, "0") : Launches.pinned(a.key) ? "kept" : "" });
            }
            if (pl.length && !placesFirst) pushPlaces();
            rows = out;
            matches = out.filter(r => r.kind !== "chapter").length;
            sel = q ? out.findIndex(r => r.kind !== "chapter") : -1;
            list.positionViewAtBeginning();
        }
        function move(d) {
            if (!rows.length) return;
            let i = sel < 0 ? (d > 0 ? -1 : rows.length) : sel;
            do { i += d; } while (i >= 0 && i < rows.length && rows[i].kind === "chapter");
            if (i < 0 || i >= rows.length) return;
            sel = i;
            list.positionViewAtIndex(i, ListView.Contain);
            if (i === 1) list.positionViewAtBeginning();          // the first chapter's title stays in view
        }
        function activate(r) {
            if (!r) return;
            if (r.kind === "app") launch(r.app);
            else if (r.kind === "place") openDir(r.path);
        }
        function keep(r) {
            if (r.kind !== "app") return;
            Launches.togglePin(r.app.key);
        }
        function launch(a) {
            Launches.count(a.key);
            const e = a.entry;
            let argv = Search.toArray(e.command);
            if (!argv.length) e.execute();
            else {
                if (e.runInTerminal) argv = Prefs.termArgv(argv);
                if (e.workingDirectory) argv = ["env", "-C", e.workingDirectory].concat(argv);
                Niri.spawn(argv);
            }
            Ui.close();
        }
        // a file with its default app; a folder in the file manager Settings → Default apps names (else the
        // system's); the trash with whatever handles trash:///
        function openPath(p) { Niri.spawn(["xdg-open", p]); Ui.close(); }
        function openDir(d) {
            const fm = Prefs.files && d !== "trash:///" ? Prefs.files.split(/\s+/).filter(a => a) : [];
            Niri.spawn(fm.length ? fm.concat([d]) : ["xdg-open", d]);
            Ui.close();
        }

        // ── recent files (~/.local/share/recently-used.xbel) and the home folders ─
        property var recent: []
        property var _recentAll: []
        property var _placesAll: []
        FileView {
            path: win.home + "/.local/share/recently-used.xbel"; printErrors: false
            onLoaded: {
                const seen = {}, out = [];
                for (const chunk of text().split("<bookmark ").slice(1)) {
                    const href = (chunk.match(/href="([^"]+)"/) || [])[1] || "";
                    if (!href.startsWith("file://")) continue;
                    let p; try { p = decodeURIComponent(href.slice(7).replace(/&amp;/g, "&")); } catch (e) { continue; }
                    if (seen[p]) continue;
                    seen[p] = true;
                    out.push({ path: p, t: Date.parse((chunk.match(/modified="([^"]+)"/) || [])[1] || "") || 0 });
                }
                out.sort((a, b) => b.t - a.t);
                win._recentAll = out.slice(0, 30);
                win.checkFiles();
            }
        }
        FileView {
            path: win.home + "/.config/user-dirs.dirs"; printErrors: false
            onLoaded: win.readDirs(text())
            onLoadFailed: win.readDirs("")
        }
        function readDirs(t) {
            const dirs = {}, re = /^XDG_(\w+)_DIR="([^"]*)"/gm;
            for (let m = re.exec(t); m; m = re.exec(t)) dirs[m[1]] = m[2].replace(/^\$HOME/, home);
            const want = [["", "Home", "house", home], ["DOWNLOAD", "Downloads", "download"], ["DOCUMENTS", "Documents", "file-text"],
                          ["PICTURES", "Pictures", "image"], ["MUSIC", "Music", "music-2"], ["VIDEOS", "Videos", "video"],
                          ["PROJECTS", "Projects", "folder-code"]];
            _placesAll = want.map(w => ({ name: w[1], glyph: w[2], path: w[3] || dirs[w[0]] || "" })).filter((p, i) => p.path && (i === 0 || p.path !== home));
            checkFiles();
        }
        // one look at the disk for both lists: only what still exists is shown
        function checkFiles() {
            if (!_recentAll.length && !_placesAll.length) return;
            exists.command = ["sh", "-c", 'for f; do [ -e "$f" ] && printf "%s\\n" "$f"; done; exit 0', "sh"]
                .concat(_placesAll.map(p => p.path)).concat(_recentAll.map(r => r.path));
            exists.running = false; exists.running = true;
        }
        Process {
            id: exists
            stdout: StdioCollector {
                onStreamFinished: {
                    const ok = {};
                    for (const l of this.text.split("\n")) if (l) ok[l] = true;
                    win.places = win._placesAll.filter(p => ok[p.path]).concat([{ name: "Trash", glyph: "trash-2", path: "trash:///" }]);
                    win.recent = win._recentAll.filter(r => ok[r.path]).slice(0, 4).map(r => {
                        const i = r.path.lastIndexOf("/"), dir = r.path.slice(0, Math.max(1, i));
                        return { name: r.path.slice(i + 1), dir: dir, path: r.path, t: r.t,
                                 hint: dir === win.home ? "~" : dir.slice(dir.lastIndexOf("/") + 1) };
                    });
                    win.rebuild();
                }
            }
        }
        function ago(t) {
            const s = (now - t) / 1000;
            if (s < 3600) return Math.max(1, Math.round(s / 60)) + " min ago";
            if (s < 86400) return Math.round(s / 3600) + " h ago";
            if (s < 2 * 86400) return "yesterday";
            if (s < 7 * 86400) return Math.round(s / 86400) + " days ago";
            return "on " + loc.toString(new Date(t), "d MMMM");
        }
        function short(s, n) { return s.length <= n ? s : s.slice(0, Math.ceil(n * 0.6)) + "…" + s.slice(s.length - Math.floor(n * 0.4)); }
        readonly property var leftOff: recent.length ? recent[0] : null
        readonly property var notes: recent.slice(1)

        // ── the session, in words: lock acts at once, the rest asks for a second click ─
        readonly property var actions: [["lock", "Lock", "lock"], ["suspend", "Sleep", "moon"], ["logout", "Log out", "log-out"],
                                         ["reboot", "Restart", "rotate-ccw"], ["poweroff", "Power off", "power"]]
        property string armed: ""
        Timer { id: disarm; interval: 3000; onTriggered: win.armed = "" }
        function session(key) {
            if (key !== "lock" && Prefs.powerConfirm && armed !== key) { armed = key; disarm.restart(); return; }
            armed = "";
            Ui.session(key);
        }

        // ── look ────────────────────────────────────────────────────────
        Panel {
            id: panel
            leaving: !lazy.shown
            // the margin: from the screen's edge, under the bar to the bottom; only its inner hairline shows
            x: -1; y: -1
            width: Theme.px(452); height: parent.height + 2
            clip: true
            MouseArea { anchors.fill: parent }       // clicks on the panel stay on the panel

            opacity: panel.gone ? 0 : 1
            transform: Translate { x: panel.gone ? -Theme.s5 : 0; Behavior on x { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: panel.out ? Theme.easeOut : Theme.easeEmph } } }
            Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }

            // the margin's marks (the search, the power) sit on one axis with the index's icons
            readonly property real mark: Theme.px(33)

            // ── the face beside the title, as a book's frontispiece: ~/.face in dots (the covers' look, 28 across),
            // else the mark; a click opens Settings → Account
            Item {
                id: face
                width: Theme.px(84); height: width
                x: head.x + head.width - width; y: head.y + Theme.px(4)
                Arrive { delay: 30 }
                Cover {
                    anchors.fill: parent
                    visible: hasFace.ok
                    source: hasFace.ok ? "file://" + win.home + "/.face" : ""
                    dotSize: Theme.px(2); gap: Theme.px(1); texels: 28
                }
                Text {
                    anchors.centerIn: parent
                    visible: !hasFace.ok
                    text: "余"; color: Theme.ink3
                    font.family: Theme.fCjk; font.pixelSize: Theme.px(40)
                }
                FileView { id: hasFace; property bool ok: false; path: Ui.demo ? "" : win.home + "/.face"; printErrors: false; onLoaded: ok = true }
                Rectangle { anchors.fill: parent; anchors.margins: -Theme.px(4); color: "transparent"; border.width: 1; border.color: Theme.ink4; visible: faceHit.containsMouse }
                MouseArea { id: faceHit; anchors.fill: parent; anchors.margins: -Theme.px(4); hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Ui.showSettings("account") }
            }

            // ── what is left
            Column {
                id: head
                x: Theme.px(64); y: Theme.px(30)
                width: parent.width - x - Theme.px(28)
                spacing: Theme.px(14)
                // "Tuesday morning," / "Arima." beside the face
                Item {
                    width: parent.width; height: face.height + Theme.px(4)
                    Column {
                        width: parent.width - face.width - Theme.px(16)
                        spacing: Theme.px(2)
                        TypeOn {
                            to: win.dayLine + (win.firstName ? "," : ".")
                            font: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(26), italic: true, weight: Font.Light, variableAxes: { "wght": 300, "opsz": 36 } })
                            caret: !win.firstName; delay: 40; step: 38
                        }
                        TypeOn {
                            visible: !!win.firstName
                            to: win.firstName + "."
                            font: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(26), italic: true, weight: Font.Light, variableAxes: { "wght": 300, "opsz": 36 } })
                            caret: true; delay: 40 + win.dayLine.length * 38; step: 38
                        }
                    }
                }
                Column {
                    spacing: Theme.px(9)
                    DayDots { now: win.now; rise: win.today ? win.today.rise : 0; set: win.today ? win.today.set : 0 }
                    TypeOn {
                        to: win.leftLine
                        color: Theme.ink3
                        font: Qt.font({ family: Theme.fMono, pixelSize: Theme.px(11.5) })
                        delay: 300; step: 22
                    }
                }
                // where you left off: the file used last
                Item {
                    visible: !!win.leftOff
                    width: parent.width; height: offText.height + Theme.px(4)
                    TypeOn {
                        id: offText
                        width: Math.min(implicitWidth, parent.width)
                        to: win.leftOff ? "Left off at " + win.short(win.leftOff.name, 30) + ", " + win.ago(win.leftOff.t) + "." : ""
                        color: offHit.containsMouse ? Theme.ink : Theme.ink2
                        font: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(15), italic: true })
                        delay: 520; step: 18
                    }
                    Rectangle { anchors.top: offText.bottom; anchors.topMargin: Theme.px(2); width: offText.width; height: 1; color: Theme.ink3; visible: offHit.containsMouse }
                    MouseArea {
                        id: offHit
                        anchors.fill: offText
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: m => { if (m.button === Qt.RightButton) win.openDir(win.leftOff.dir); else win.openPath(win.leftOff.path); }
                    }
                }
            }

            // ── the line to type into
            Item {
                id: query
                y: head.y + head.height + Theme.px(26)
                width: parent.width; height: Theme.px(64)
                Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink4 }
                Icon { x: panel.mark - 8; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 16; color: Theme.ink3 }
                TextInput {
                    id: input
                    x: Theme.px(64); width: parent.width - x - count.width - Theme.px(44)
                    anchors.verticalCenter: parent.verticalCenter
                    focus: true
                    Component.onCompleted: forceActiveFocus()
                    color: Theme.ink
                    selectionColor: Theme.ink4; selectedTextColor: Theme.ink
                    font.family: Theme.fDisplay; font.pixelSize: Theme.px(24); font.weight: Font.Light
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
                    onTextChanged: win.rebuild()
                    TypeOn {
                        visible: !input.text
                        to: "Find in the index…"
                        color: Theme.ink3
                        font: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(24), weight: Font.Light, italic: true })
                        delay: 200; step: 34
                    }
                    Keys.onPressed: ev => {
                        const k = ev.key, q = input.text.trim();
                        if (win.handing) {
                            if (k === Qt.Key_Backspace) Ui.launcherQuery = Ui.launcherQuery.slice(0, -1);
                            else if (/^[^\x00-\x1f\x7f]+$/.test(ev.text)) Ui.launch(ev.text);
                            ev.accepted = true;
                            return;
                        }
                        if (k === Qt.Key_Escape) { if (input.text) input.text = ""; else Ui.close(); }
                        else if (k === Qt.Key_Down || (k === Qt.Key_N && ev.modifiers & Qt.ControlModifier)) win.move(1);
                        else if (k === Qt.Key_Up || (k === Qt.Key_P && ev.modifiers & Qt.ControlModifier)) win.move(-1);
                        else if (k === Qt.Key_Tab) win.toLauncher(input.text);
                        else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                            if (win.sel >= 0) win.activate(win.rows[win.sel]);
                            else if (q) win.toLauncher(input.text);     // nothing here: the launcher has the web and the terminal
                        }
                        else return;
                        ev.accepted = true;
                    }
                }
                Text {
                    id: count
                    anchors { right: parent.right; rightMargin: Theme.px(28); verticalCenter: parent.verticalCenter }
                    text: win.matches
                    color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tLabel
                    renderType: Text.NativeRendering
                }
            }

            // ── the index
            ScrollList {
                id: list
                y: query.y + query.height
                width: parent.width
                height: foot.y - y
                clip: true
                topMargin: Theme.px(6); bottomMargin: Theme.px(18)
                notch: Theme.px(30) * 3
                model: win.rows
                property bool settled: false
                Timer { interval: 700; running: true; onTriggered: list.settled = true }
                delegate: IndexRow {
                    required property var modelData
                    required property int index
                    row: modelData
                    width: list.width
                    height: modelData.kind === "chapter" ? Theme.px(index === 0 ? 40 : 50) : Theme.px(30)
                    current: index === win.sel
                    Arrive { on: !list.settled; delay: 200 + Math.min(index, 24) * 18 }
                    onActivated: win.activate(modelData)
                    onAlt: win.keep(modelData)
                    onHovered: win.sel = index
                }
                // nothing matched: say so, and where the words can still go
                Column {
                    visible: !win.matches && input.text.trim() !== ""
                    x: Theme.px(64); y: Theme.px(20)
                    spacing: Theme.px(8)
                    Text {
                        text: "Nothing called “" + input.text.trim() + "” in the index."
                        color: Theme.ink2; font.family: Theme.fDisplay; font.italic: true; font.pixelSize: Theme.px(16)
                    }
                    Row {
                        spacing: Theme.s2
                        Key { text: "↵"; anchors.verticalCenter: parent.verticalCenter }
                        Label { text: "The launcher: the web, a terminal"; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
            }

            // ── foot: footnotes, then the session
            Column {
                id: foot
                y: parent.height - height
                width: parent.width
                Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
                Item { width: 1; height: Theme.px(10); visible: win.notes.length > 0 }
                Repeater {
                    model: win.notes
                    Item {
                        id: note
                        required property var modelData
                        required property int index
                        width: foot.width; height: Theme.px(28)
                        Arrive { delay: 420 + note.index * 30 }
                        Rectangle { anchors.fill: parent; color: Theme.hover; opacity: noteHit.containsMouse ? 1 : 0 }
                        Text {
                            anchors { right: parent.left; rightMargin: -Theme.px(50); baseline: noteName.baseline }
                            text: "¹²³⁴⁵"[note.index + 0]
                            color: Theme.ink3; font.family: Theme.fDisplay; font.pixelSize: Theme.px(15)
                        }
                        Text {
                            id: noteName
                            x: Theme.px(64); anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, parent.width - x - noteWhen.width - Theme.px(120))
                            text: note.modelData.name
                            elide: Text.ElideMiddle
                            color: noteHit.containsMouse ? Theme.ink : Theme.ink2
                            font.family: Theme.fUi; font.pixelSize: Theme.tSmall
                        }
                        Text {
                            anchors { left: noteName.right; leftMargin: Theme.px(8); right: noteWhen.left; rightMargin: Theme.px(8); baseline: noteName.baseline }
                            text: note.modelData.hint
                            elide: Text.ElideRight
                            color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.tSmall
                        }
                        Text {
                            id: noteWhen
                            anchors { right: parent.right; rightMargin: Theme.px(28); baseline: noteName.baseline }
                            text: win.ago(note.modelData.t)
                            color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tLabel
                            renderType: Text.NativeRendering
                        }
                        MouseArea {
                            id: noteHit
                            anchors.fill: parent
                            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: m => { if (m.button === Qt.RightButton) win.openDir(note.modelData.dir); else win.openPath(note.modelData.path); }
                        }
                    }
                }
                Item { width: 1; height: Theme.px(10); visible: win.notes.length > 0 }
                Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
                // the session: words, and the question in their place while one waits for its second click
                Item {
                    width: parent.width; height: Theme.px(56)
                    // each action its icon and its word; the first icon sits on the margin's axis
                    Row {
                        visible: !win.armed
                        x: panel.mark - 7; anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.px(16)
                        Repeater {
                            model: win.actions
                            Item {
                                id: act
                                required property var modelData
                                width: actRow.implicitWidth; height: actRow.implicitHeight
                                Row {
                                    id: actRow
                                    spacing: Theme.px(6)
                                    Icon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: act.modelData[2]; size: 14
                                        color: actHit.containsMouse ? Theme.ink : Theme.ink3
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: act.modelData[1]
                                        color: actHit.containsMouse ? Theme.ink : Theme.ink3
                                        font.family: Theme.fUi; font.pixelSize: Theme.tSmall
                                        Rectangle { anchors.top: parent.bottom; anchors.topMargin: Theme.px(3); width: parent.width; height: 1; color: Theme.ink3; visible: actHit.containsMouse }
                                    }
                                }
                                MouseArea { id: actHit; anchors.fill: parent; anchors.margins: -Theme.px(6); hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.session(act.modelData[0]) }
                            }
                        }
                    }
                    // waiting for the second click: the action's icon in the signal colour on the axis
                    Icon {
                        visible: !!win.armed
                        x: panel.mark - 7; anchors.verticalCenter: parent.verticalCenter
                        name: (win.actions.find(a => a[0] === win.armed) || ["", "", "power"])[2]; size: 14; color: Theme.signal
                    }
                    Row {
                        visible: !!win.armed
                        x: Theme.px(64); anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.px(18)
                        Text {
                            id: ask
                            text: ({ suspend: "Sleep now?", logout: "Log out now?", reboot: "Restart now?", poweroff: "Power off now?" })[win.armed] || ""
                            color: Theme.signal; font.family: Theme.fDisplay; font.italic: true; font.pixelSize: Theme.px(15)
                        }
                        Text {
                            text: "Click again"
                            anchors.baseline: ask.baseline
                            color: againHit.containsMouse ? Theme.ink : Theme.ink2
                            font.family: Theme.fUi; font.pixelSize: Theme.tSmall
                            MouseArea { id: againHit; anchors.fill: parent; anchors.margins: -Theme.px(6); hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.session(win.armed) }
                        }
                    }
                }
            }
        }
    }
}
