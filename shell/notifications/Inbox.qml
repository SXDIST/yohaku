pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import qs
import qs.components
import qs.services
import "../services/binds.js" as B

// Notifications: the bar's bell (or its key) opens a column the height of the screen at its right edge, the
// start panel's mirror: on the left what is left of the day, on the right what came in. On top how many and since
// when, then Do not disturb, then everything the history keeps, by app (the app that spoke last first), newest
// first. At the foot, the settings and Clear all. Opening it shows everything: the cards go, nothing is held.
// Clear all, an app's Clear, × and Del write the lines away before they go: a caret backspaces each, bottom up,
// and each closes on its own; lines that come or go by themselves while it is open grow in and fold away.
// Lives only while open (see control/Control.qml for why it is a full-screen layer).
//
//   ↑↓ move · ↵ open · Del throw away · Esc close
Lazy {
    id: lazy
    exitMs: Math.round(700 * Theme._m) + Theme.mSlow     // the close plays the open backwards (components/Reverse)
    required property var bar
    want: Ui.open === "notifs" && Ui.screen === bar.screen

    PanelWindow {
        id: win
        screen: lazy.bar.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Normal
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "yohaku-notifs"
        WlrLayershell.keyboardFocus: panel.leaving ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
        mask: panel.leaving ? passThrough : null
        property Region passThrough: Region {}

        MouseArea { anchors.fill: parent; onClicked: Ui.close() }

        Component.onCompleted: { Notifs.cards.clear(); Notifs.held = 0; sync(); ready = true; }

        readonly property var loc: Qt.locale("en_GB")
        property real now: Date.now()
        Timer { interval: 30000; repeat: true; running: true; onTriggered: win.now = Date.now() }
        function hm(t) { return Qt.formatTime(new Date(t), Prefs.clock24 ? "HH:mm" : "h:mm AP"); }

        // ── the lines: by app, newest first within one. A ListModel changed line by line (never rebuilt), so a
        // line keeps its delegate, its animation and the view its place while others come and go. `keys` and
        // `lines` mirror it ("app:Name" / "n:12" and their roles). The apps keep their order while it is open:
        // one that speaks again does not jump to the top under the reader; a new one comes in at the top.
        ListModel { id: lineModel }
        property var keys: []
        property var lines: []
        property var order: []                  // the apps, top down
        property var icons: ({})                // app → icon name
        property bool ready: false              // lines added after this grow in
        Connections { target: Notifs; function onHistoryChanged() { Qt.callLater(win.sync); } }

        function want() {
            const notes = Notifs.history.slice().reverse(), by = {}, fresh = [];
            for (const n of notes) {
                const app = n.appName || "Notification";
                if (!by[app]) {
                    by[app] = [];
                    if (order.indexOf(app) < 0) fresh.push(app);
                    if (!(app in icons)) {
                        const e = (n.desktopEntry && DesktopEntries.byId(n.desktopEntry)) || DesktopEntries.heuristicLookup(app);
                        icons[app] = (n.appIcon && !n.appIcon.startsWith("/") && !n.appIcon.startsWith("file:") ? n.appIcon : e ? e.icon : "") || "";
                    }
                }
                by[app].push(n);
            }
            order = fresh.concat(order.filter(a => by[a]));
            // an app's name is wanted while one of its lines stays: once all are going it goes too (and is not brought
            // back should its short name be written away before its lines are)
            const out = [];
            let first = true;
            order.forEach(app => {
                if (by[app].some(n => !leaving["n:" + n.id])) {
                    out.push({ key: "app:" + app, kind: "app", app: app, icon: icons[app], nid: -1, summary: "", body: "",
                               critical: false, stamp: 0, count: by[app].length, first: first });
                    first = false;
                }
                for (const n of by[app])
                    out.push({ key: "n:" + n.id, kind: "note", app: app, icon: "", nid: n.id, summary: n.summary || "",
                               body: (n.body || "").trim(), critical: n.urgency === NotificationUrgency.Critical,
                               stamp: Notifs.time(n.id), count: 0, first: false });
            });
            return out;
        }
        function same(a, b) {
            for (const k in a) if (k !== "born" && a[k] !== b[k]) return false;
            return true;
        }
        // brings the model to what the history holds; a line that is going stays where it is until it is gone, and one
        // whose notification went by itself (closed by its app, the oldest past the history's length) goes quickly
        function sync() {
            const rows = want(), wanted = {};
            for (const r of rows) wanted[r.key] = true;
            const now = Date.now();
            let w = null;
            for (const k of keys) if (!wanted[k] && !leaving[k]) { w = w || Object.assign({}, leaving); w[k] = { at: now, quick: true }; }
            if (w) leaving = w;
            let prev = null;
            for (let i = 0; i < keys.length; i++) {
                const k = keys[i];
                if (wanted[k]) { prev = k; continue; }
                const at = prev === null ? 0 : rows.findIndex(r => r.key === prev) + 1;
                rows.splice(at, 0, lines[i]);
                prev = k;
            }
            for (let i = 0; i < rows.length; i++) {
                const r = rows[i];
                const j = keys.indexOf(r.key, i);
                if (j < 0) {
                    r.born = ready ? now : 0;
                    lineModel.insert(i, r);
                    keys.splice(i, 0, r.key);
                    lines.splice(i, 0, r);
                    continue;
                }
                if (j !== i) {
                    lineModel.move(j, i, 1);
                    keys.splice(i, 0, keys.splice(j, 1)[0]);
                    lines.splice(i, 0, lines.splice(j, 1)[0]);
                }
                if (!same(r, lines[i])) { r.born = lines[i].born; lineModel.set(i, r); lines[i] = r; }
            }
            if (keys.length > rows.length) { lineModel.remove(rows.length, keys.length - rows.length); keys.length = rows.length; lines.length = rows.length; }
            recount();
        }

        // what the head says: the notifications that are not going
        property int count: 0
        property real since: 0
        function recount() {
            let c = 0, t = 0;
            for (let i = 0; i < keys.length; i++) {
                const l = lines[i];
                if (l.kind !== "note" || leaving[l.key]) continue;
                c++;
                if (l.stamp && (!t || l.stamp < t)) t = l.stamp;
            }
            count = c;
            since = t;
        }

        // "Four notifications, / since 9:14."
        readonly property string countLine: {
            const w = ["", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten", "Eleven", "Twelve"];
            if (!count) return "Nothing new.";
            return (w[count] || String(count)) + (count === 1 ? " notification" : " notifications") + (sinceLine ? "," : ".");
        }
        readonly property string sinceLine: {
            const t = count ? since : 0;
            if (!t) return "";
            const day = new Date(now); day.setHours(0, 0, 0, 0);
            if (t >= day.getTime()) return "since " + hm(t) + ".";
            if (t >= day.getTime() - 86400000) return "since yesterday.";
            if (t >= day.getTime() - 6 * 86400000) return "since " + loc.toString(new Date(t), "dddd") + ".";
            return "since " + loc.toString(new Date(t), "d MMMM") + ".";
        }

        // ── the chosen line, by key: it stays chosen while others come and go. Chosen by the pointer it goes when
        // the pointer leaves; one chosen by the keys stays
        property string selKey: ""
        property bool selByPointer: false
        function move(d) {
            let i = keys.indexOf(selKey);
            if (i < 0) i = d > 0 ? -1 : keys.length;
            do { i += d; } while (i >= 0 && i < keys.length && (lines[i].kind !== "note" || leaving[keys[i]]));
            if (i < 0 || i >= keys.length) return;
            selKey = keys[i];
            selByPointer = false;
            reveal(i);
        }
        // glides the line into view (the first app's name too, above its first line)
        function reveal(i) {
            const it = list.itemAtIndex(i);
            if (!it) { list.positionViewAtIndex(i, ListView.Contain); return; }
            const above = i > 0 && lines[i - 1].kind === "app" ? list.itemAtIndex(i - 1) : null;
            const top = (above ? above.y : it.y) - list.topMargin, bot = it.y + it.height + list.bottomMargin;
            if (top < list.contentY) list.scrollTo(top);
            else if (bot > list.contentY + list.height) list.scrollTo(bot - list.height);
        }
        function activate(key) {
            const i = keys.indexOf(key);
            if (i < 0 || lines[i].kind !== "note" || leaving[key]) return;
            const n = Notifs.get(lines[i].nid);
            const a = n ? Array.from(n.actions).find(x => x.identifier === "default") : null;
            if (a) { a.invoke(); Ui.close(); }
        }
        // × or Del: written away like a Clear; Del's choice moves on to the next one (or the one above)
        function dismiss(key) {
            const i = keys.indexOf(key);
            if (i < 0 || lines[i].kind !== "note" || leaving[key]) return;
            const byKeys = selKey === key && !selByPointer;
            wipe([key]);
            if (!byKeys) return;
            selKey = key;
            move(1);
            if (selKey === key) move(-1);
            if (selKey === key) selKey = "";
        }
        function clearApp(app) { wipe(keys.filter((k, i) => lines[i].app === app)); }
        function clearAll() { wipe(keys.slice()); }

        // ── going. Clear, Clear all, × and Del write the lines in view away, the lowest first (InboxRow.leave); each
        // closes when its words are gone and is dropped then, its notification dismissed. Lines out of view go at once
        // (nobody would see them go, and the view would only wait for them). A chapter goes with the last of its lines.
        property var leaving: ({})              // key → {at: ms when its caret starts, quick: no caret}
        readonly property int wipeStep: 30      // ms between one line's caret and the next one up's
        function wipe(ks) {
            const w = Object.assign({}, leaving), add = {};
            for (const k of ks) if (!w[k] && keys.indexOf(k) >= 0) add[k] = true;
            for (let i = 0; i < keys.length; i++) {
                if (lines[i].kind !== "app" || w[keys[i]] || add[keys[i]]) continue;
                let all = true;
                for (let j = i + 1; j < keys.length && lines[j].kind === "note"; j++) if (!w[keys[j]] && !add[keys[j]]) { all = false; break; }
                if (all) add[keys[i]] = true;
            }
            const idx = Object.keys(add).map(k => keys.indexOf(k)).sort((a, b) => a - b);
            if (!idx.length) return;
            const seen = idx.filter(i => inView(i)), unseen = idx.filter(i => !inView(i)).map(i => keys[i]);
            const now = Date.now();
            seen.forEach((i, r) => { w[keys[i]] = { at: now + (seen.length - 1 - r) * wipeStep, quick: false }; });
            if (add[selKey]) selKey = "";
            leaving = w;
            drop(unseen);
            recount();
            watchdog.start();
            Qt.callLater(win.sync);             // the next app's name may now be the first
        }
        function inView(i) {
            const it = list.itemAtIndex(i);
            return !!it && it.height > 0 && it.y + it.height > list.contentY && it.y < list.contentY + list.height;
        }
        // lines that are gone: out of the model, out of `leaving`, their notifications dismissed
        function drop(ks) {
            if (!ks.length) return;
            const w = Object.assign({}, leaving), nids = [];
            for (const k of ks) {
                delete w[k];
                const i = keys.indexOf(k);
                if (i < 0) continue;
                if (lines[i].kind === "note") nids.push(lines[i].nid);
                lineModel.remove(i);
                keys.splice(i, 1);
                lines.splice(i, 1);
            }
            leaving = w;
            for (const id of nids) Notifs.dismiss(id);
        }
        // a line reports it closed; dropped after this turn (never while a delegate is being made or animated)
        property var closed: []
        function gone(key) { closed.push(key); Qt.callLater(win.dropClosed); }
        function dropClosed() { const ks = closed; closed = []; drop(ks); recount(); Qt.callLater(win.sync); }
        // should a line never close (its delegate was dropped by the view halfway, the window is busy), it goes anyway
        Timer {
            id: watchdog
            interval: 250; repeat: true
            onTriggered: {
                const now = Date.now(), late = [], most = Math.round((600 + 320 + 240) * Theme._m) + 1500;
                for (const k in win.leaving) if (now > win.leaving[k].at + most) late.push(k);
                win.drop(late);
                if (late.length) win.recount();
                if (!Object.keys(win.leaving).length) stop();
            }
        }
        // closed halfway: what was being cleared still goes
        Component.onDestruction: {
            for (const k in leaving) { const i = keys.indexOf(k); if (i >= 0 && lines[i].kind === "note") Notifs.dismiss(lines[i].nid); }
        }

        // ── look ────────────────────────────────────────────────────────
        Panel {
            id: panel
            leaving: !lazy.shown
            // the margin of the right side: from the screen's edge, under the bar to the bottom
            width: Theme.px(452); height: parent.height + 2
            x: parent.width - width + 1; y: -1
            clip: true
            focus: true
            Component.onCompleted: forceActiveFocus()
            MouseArea { anchors.fill: parent }       // clicks on the panel stay on the panel

            opacity: panel.gone ? 0 : 1
            transform: Translate { x: panel.gone ? Theme.s5 : 0; Behavior on x { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: panel.out ? Theme.easeOut : Theme.easeEmph } } }
            Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }

            readonly property real mark: Theme.px(33)

            Keys.onPressed: ev => {
                const k = ev.key;
                if (k === Qt.Key_Escape) Ui.close();
                else if (k === Qt.Key_Down || (k === Qt.Key_N && ev.modifiers & Qt.ControlModifier)) win.move(1);
                else if (k === Qt.Key_Up || (k === Qt.Key_P && ev.modifiers & Qt.ControlModifier)) win.move(-1);
                else if (k === Qt.Key_Return || k === Qt.Key_Enter) win.activate(win.selKey);
                else if (k === Qt.Key_Delete || k === Qt.Key_Backspace) win.dismiss(win.selKey);
                else return;
                ev.accepted = true;
            }

            // ── how many, since when
            Column {
                id: head
                x: Theme.px(64); y: Theme.px(30)
                width: parent.width - x - Theme.px(28)
                spacing: Theme.px(2)
                TypeOn {
                    to: win.countLine
                    font: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(26), italic: true, weight: Font.Light, variableAxes: { "wght": 300, "opsz": 36 } })
                    caret: !win.sinceLine; delay: 40; step: 38
                }
                TypeOn {
                    visible: !!win.sinceLine || typing     // after a Clear it backspaces before it goes
                    to: win.sinceLine
                    font: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(26), italic: true, weight: Font.Light, variableAxes: { "wght": 300, "opsz": 36 } })
                    caret: true; delay: 40 + win.countLine.length * 38; step: 38
                }
            }

            // ── Do not disturb: the whole band switches it
            Item {
                id: dnd
                y: head.y + head.height + Theme.px(26)
                width: parent.width; height: Theme.px(64)
                Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink4 }
                Rectangle { anchors.fill: parent; anchors.topMargin: 1; anchors.bottomMargin: 1; color: dndHit.pressed ? Theme.press : Theme.hover; opacity: dndHit.containsMouse ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.mFast } } }
                Icon { x: panel.mark - 8; anchors.verticalCenter: parent.verticalCenter; name: Notifs.dnd ? "bell-off" : "bell"; size: 16; color: Notifs.dnd ? Theme.ink : Theme.ink3 }
                Column {
                    x: Theme.px(64); anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.px(3)
                    TypeOn {
                        to: "Do not disturb"
                        color: Notifs.dnd ? Theme.ink : Theme.ink2
                        font: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(20), weight: Font.Light, italic: true })
                        delay: 200; step: 30
                    }
                    Text {
                        text: !Notifs.dnd ? "Cards come as they arrive" : Prefs.notifCritical ? "Only urgent ones come as cards; the rest wait here" : "They all wait here"
                        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.tSmall
                    }
                }
                Switch {
                    anchors { right: parent.right; rightMargin: Theme.px(28); verticalCenter: parent.verticalCenter }
                    checked: Notifs.dnd; hot: dndHit.containsMouse
                    onToggled: Prefs.dnd = !Prefs.dnd
                }
                MouseArea { id: dndHit; anchors.fill: parent; z: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Prefs.dnd = !Prefs.dnd }
            }

            // ── what came in
            ScrollList {
                id: list
                y: dnd.y + dnd.height
                width: parent.width
                height: foot.y - y
                clip: true
                topMargin: Theme.px(6); bottomMargin: Theme.px(18)
                notch: Theme.px(30) * 3
                model: lineModel
                // a screen's worth made beyond each edge: a line that goes keeps its delegate while the view moves a little
                cacheBuffer: Math.max(0, height)
                property bool settled: false
                Timer { interval: 700; running: true; onTriggered: list.settled = true }
                delegate: InboxRow {
                    id: line
                    required property int index
                    width: list.width
                    height: implicitHeight
                    now: win.now
                    current: key === win.selKey
                    leave: win.leaving[key] || null
                    onCleared: win.clearApp(app)
                    onThrown: win.dismiss(key)
                    onGone: win.gone(key)
                    Arrive { on: !list.settled && !line.born; delay: 260 + Math.min(line.index, 24) * 18 }
                    onActivated: win.activate(key)
                    onHovered: { win.selKey = key; win.selByPointer = true; }
                    onUnhovered: if (win.selKey === key && win.selByPointer) win.selKey = ""
                }
            }
            TypeOn {
                x: Theme.px(64); y: list.y + Theme.px(22)
                to: lineModel.count === 0 ? "Whatever comes will wait here." : ""
                color: Theme.ink3
                font: Qt.font({ family: Theme.fDisplay, italic: true, pixelSize: Theme.px(15) })
                caret: true; delay: 300; step: 30
            }

            // ── foot: the settings, the key, Clear all
            Item {
                id: foot
                y: parent.height - height
                width: parent.width; height: Theme.px(56)
                Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
                Row {
                    id: setRow
                    x: panel.mark - 7; anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.px(6)
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "settings"; size: 14; color: setHit.containsMouse ? Theme.ink : Theme.ink3 }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Settings"
                        color: setHit.containsMouse ? Theme.ink : Theme.ink3
                        font.family: Theme.fUi; font.pixelSize: Theme.tSmall
                        Rectangle { anchors.top: parent.bottom; anchors.topMargin: Theme.px(3); width: parent.width; height: 1; color: Theme.ink3; visible: setHit.containsMouse }
                    }
                }
                MouseArea {
                    id: setHit
                    anchors.fill: setRow; anchors.margins: -Theme.px(8)
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: Ui.showSettings("notifications")
                }
                Row {
                    anchors { right: parent.right; rightMargin: Theme.px(28); verticalCenter: parent.verticalCenter }
                    spacing: Theme.px(18)
                    // the column's own key, as Settings → Shortcuts has it
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.s1
                        Repeater {
                            model: B.pretty(B.keyOf("notifs", Prefs.binds), Ui.modKey)
                            Key { required property string modelData; text: modelData; anchors.verticalCenter: parent.verticalCenter }
                        }
                    }
                    Text {
                        visible: win.count > 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Clear all"
                        color: clearHit.containsMouse ? Theme.ink : Theme.ink2
                        font.family: Theme.fUi; font.pixelSize: Theme.tSmall
                        Rectangle { anchors.top: parent.bottom; anchors.topMargin: Theme.px(3); width: parent.width; height: 1; color: Theme.ink3; visible: clearHit.containsMouse }
                        MouseArea { id: clearHit; anchors.fill: parent; anchors.margins: -Theme.px(8); hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: win.clearAll() }
                    }
                }
            }
        }
    }
}
