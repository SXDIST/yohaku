pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services
import "../services/binds.js" as B

// Notifications: the bar's bell (or its key) opens a column the height of the screen at its right edge, the
// start panel's mirror: on the left what is left of the day, on the right what came in. On top how many and since
// when, then Do not disturb, then everything the history keeps, by app (the app that spoke last first), newest
// first. At the foot, the settings and Clear all. Opening it shows everything: the cards go, nothing is held.
// Clear all, an app's Clear, × and Del write the lines away before they go: a caret backspaces each, bottom up.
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

        Component.onCompleted: { Notifs.cards.clear(); Notifs.held = 0; }

        readonly property var loc: Qt.locale("en_GB")
        property real now: Date.now()
        Timer { interval: 30000; repeat: true; running: true; onTriggered: win.now = Date.now() }
        function hm(t) { return Qt.formatTime(new Date(t), Prefs.clock24 ? "HH:mm" : "h:mm AP"); }

        // ── by app, the app that spoke last first; within one, newest first
        readonly property var rows: {
            const notes = Notifs.history.slice().reverse(), by = {}, order = [];
            for (const n of notes) {
                const app = n.appName || "Notification";
                if (!by[app]) {
                    const e = (n.desktopEntry && DesktopEntries.byId(n.desktopEntry)) || DesktopEntries.heuristicLookup(app);
                    const icon = n.appIcon && !n.appIcon.startsWith("/") && !n.appIcon.startsWith("file:") ? n.appIcon : e ? e.icon : "";
                    by[app] = { kind: "app", app: app, icon: icon || "", ids: [], notes: [] };
                    order.push(by[app]);
                }
                by[app].ids.push(n.id);
                by[app].notes.push({ kind: "note", id: n.id, n: n });
            }
            const out = [];
            order.forEach((a, i) => { a.first = i === 0; out.push(a); for (const r of a.notes) out.push(r); });
            return out;
        }
        readonly property int count: Notifs.history.length
        // the chosen one stays chosen when the list changes under it (one went, one came), and goes if it went
        property int selId: -1
        onSelChanged: selId = sel >= 0 && sel < rows.length && rows[sel].kind === "note" ? rows[sel].id : -1
        onRowsChanged: sel = selId >= 0 ? rows.findIndex(r => r.kind === "note" && r.id === selId) : -1

        // "Four notifications, / since 9:14."
        readonly property string countLine: {
            const w = ["", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten", "Eleven", "Twelve"];
            if (!count) return "Nothing new.";
            return (w[count] || String(count)) + (count === 1 ? " notification" : " notifications") + (sinceLine ? "," : ".");
        }
        readonly property string sinceLine: {
            let t = 0;
            for (const n of Notifs.history) { const x = Notifs.time(n.id); if (x && (!t || x < t)) t = x; }
            if (!t) return "";
            const day = new Date(now); day.setHours(0, 0, 0, 0);
            if (t >= day.getTime()) return "since " + hm(t) + ".";
            if (t >= day.getTime() - 86400000) return "since yesterday.";
            if (t >= day.getTime() - 6 * 86400000) return "since " + loc.toString(new Date(t), "dddd") + ".";
            return "since " + loc.toString(new Date(t), "d MMMM") + ".";
        }

        property int sel: -1
        // chosen by the pointer: it goes when the pointer leaves; one chosen by the keys stays
        property bool selByPointer: false
        function move(d) {
            let i = sel < 0 ? (d > 0 ? -1 : rows.length) : sel;
            do { i += d; } while (i >= 0 && i < rows.length && (rows[i].kind !== "note" || wiping[rows[i].id]));
            if (i < 0 || i >= rows.length) return;
            sel = i;
            selByPointer = false;
            list.positionViewAtIndex(i, ListView.Contain);
            if (i === 1) list.positionViewAtBeginning();          // the first app's name stays in view
        }
        function activate(r) {
            if (!r || r.kind !== "note") return;
            const a = Array.from(r.n.actions).find(x => x.identifier === "default");
            if (a) { a.invoke(); Ui.close(); }
        }
        // × or Del: written away like a Clear; Del's choice moves on to the next one (or the one above)
        function dismiss(r) {
            if (!r || r.kind !== "note" || wiping[r.id]) return;
            const keys = sel >= 0 && !selByPointer, i = rows.indexOf(r);
            wipe([r.id]);
            if (!keys || i < 0) return;
            sel = i;
            move(1);
            if (sel === i) move(-1);
            if (sel === i) sel = -1;
        }

        // ── Clear, ×, Del: the lines of `ids` are written away (InboxRow.wiping), the lowest in view first, and the
        // notifications go together once the last is gone (going one by one would rebuild the list each time)
        property var wiping: ({})               // id → true
        property int wipeTop: 0                 // the highest and lowest of its rows in view when it started
        property int wipeEnd: 0
        readonly property int wipeStep: 30      // ms between one line's caret and the next one up's
        function wipe(ids) {
            ids = ids.filter(id => !wiping[id]);
            if (!ids.length) return;
            const w = Object.assign({}, wiping);
            for (const id of ids) w[id] = true;
            const fresh = {};
            for (const id of ids) fresh[id] = true;
            const top = Math.max(0, list.indexAt(0, list.contentY + list.topMargin));
            let end = list.indexAt(0, list.contentY + list.height - 1);
            if (end < 0) end = rows.length - 1;
            let lo = -1, hi = -1;
            for (let i = top; i <= end && i < rows.length; i++) {
                const r = rows[i];
                if (r.kind === "note" ? fresh[r.id] : r.ids.some(id => fresh[id]) && r.ids.every(id => w[id])) { if (lo < 0) lo = i; hi = i; }
            }
            wipeTop = Math.max(0, lo);
            wipeEnd = Math.max(0, hi);
            sel = -1;
            wiping = w;
            // the rows report back; this only makes sure, should one never get to it
            wipeAll.interval = Math.round(((wipeEnd - wipeTop) * wipeStep + 600 + Theme.mBase + 400) * Theme._m) + 1;
            wipeAll.restart();
        }
        // below the view the caret starts at once (nobody sees it), above it last
        function wipeDelay(i) { return (wipeEnd - Math.max(wipeTop, Math.min(wipeEnd, i))) * wipeStep; }
        property int writing: 0                 // rows whose caret has not finished yet
        function wiped() { Qt.callLater(() => { if (win.writing <= 0 && Object.keys(win.wiping).length) win.finishWipe(); }); }
        function finishWipe() {
            wipeAll.stop();
            const ids = Object.keys(wiping);
            wiping = ({});
            writing = 0;
            for (const id of ids) Notifs.dismiss(Number(id));
        }
        Timer { id: wipeAll; onTriggered: win.finishWipe() }
        // closed halfway: what was being cleared still goes
        Component.onDestruction: if (Object.keys(wiping).length) finishWipe()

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
                else if (k === Qt.Key_Return || k === Qt.Key_Enter) win.activate(win.rows[win.sel]);
                else if (k === Qt.Key_Delete || k === Qt.Key_Backspace) win.dismiss(win.rows[win.sel]);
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
                model: win.rows
                property bool settled: false
                Timer { interval: 700; running: true; onTriggered: list.settled = true }
                delegate: InboxRow {
                    required property var modelData
                    required property int index
                    row: modelData
                    width: list.width
                    height: implicitHeight
                    now: win.now
                    current: index === win.sel
                    wiping: modelData.kind === "app" ? modelData.ids.every(id => !!win.wiping[id]) : !!win.wiping[modelData.id]
                    wipeDelay: win.wipeDelay(index)
                    onCleared: win.wipe(modelData.ids)
                    onThrown: win.dismiss(modelData)
                    onWipeBegan: win.writing++
                    onWiped: { win.writing--; win.wiped(); }
                    Arrive { on: !list.settled; delay: 260 + Math.min(index, 24) * 18 }
                    onActivated: win.activate(modelData)
                    onHovered: { win.sel = index; win.selByPointer = true; }
                    onUnhovered: if (win.sel === index && win.selByPointer) win.sel = -1
                }
            }
            TypeOn {
                x: Theme.px(64); y: list.y + Theme.px(22)
                to: win.count === 0 ? "Whatever comes will wait here." : ""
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
                            onClicked: win.wipe(Notifs.history.map(n => n.id)) }
                    }
                }
            }
        }
    }
}
