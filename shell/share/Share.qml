pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// Screen sharing (services/Cast, scripts/yohaku-screencast): an app asks to see the screen, and this is where you
// choose what it sees. Laid out as the wallpaper chooser: the tabs are what kind (whole screens, single windows),
// the pictures of them as dot thumbnails on the left, the chosen one on the right, large, with what it is and who
// will see it. Nothing is shared until Share (or Enter); Esc, a click outside or another popup say no. A window
// is shared on its own, wherever it is (another workspace, behind others): niri draws it for the cast.
//
//   ↵ share · ←→↑↓ move · ⇥ / ⇧⇥ screens / windows · ␣ mark (when the app takes several) · Esc cancel
Lazy {
    id: lazy
    exitMs: Math.round(700 * Theme._m) + Theme.mSlow
    want: Ui.open === "share" && Cast.ask !== null

    PanelWindow {
        id: win
        screen: Ui.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "yohaku-share"
        WlrLayershell.keyboardFocus: panel.leaving ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
        mask: panel.leaving ? passThrough : null
        property Region passThrough: Region {}

        // ── the request ─────────────────────────────────────────────────
        readonly property var ask: Cast.ask || ({ app: {}, screens: [], windows: [], kinds: [] })
        readonly property var app: ask.app || {}
        readonly property string appName: app.name || "An app"
        readonly property var kinds: {
            const k = ask.kinds || ["screens", "windows"], out = [];
            if (k.indexOf("screens") >= 0) out.push(["screens", "Screens"]);
            if (k.indexOf("windows") >= 0) out.push(["windows", "Windows"]);
            return out;
        }
        property int tab: 0
        readonly property string kind: kinds[tab] ? kinds[tab][0] : "screens"
        readonly property bool windows: kind === "windows"
        readonly property var items: (windows ? ask.windows : ask.screens) || []
        // the chosen one on each tab: the screen with the focused window, the focused window (the portal lists it first)
        property int selScreen: {
            const w = (ask.windows || []).find(x => x.focused), s = ask.screens || [];
            const i = w ? s.findIndex(x => x.name === w.output) : -1;
            return Math.max(0, i);
        }
        property int selWindow: 0
        readonly property int sel: windows ? selWindow : selScreen
        readonly property var it: items[sel] || null
        function setSel(i) { if (windows) selWindow = i; else selScreen = i; }

        // several at once, for an app that takes them: marked ones, else the chosen one
        readonly property bool multiple: !!ask.multiple
        property var marked: []
        function keyOf(k, i) { return k === "windows" ? "w" + i.id : "s" + i.name; }
        function targetOf(k, i) { return k === "windows" ? { kind: "window", id: i.id } : { kind: "screen", name: i.name }; }
        function isMarked(k, i) { return marked.indexOf(keyOf(k, i)) >= 0; }
        function mark() {
            if (!multiple || !it) return;
            const key = keyOf(kind, it), m = marked.slice(), at = m.indexOf(key);
            if (at >= 0) m.splice(at, 1); else m.push(key);
            marked = m;
        }
        readonly property bool persist: (ask.persist || 0) > 1    // the app may keep the choice beyond this run
        property bool remember: true

        function share() {
            let t = [];
            if (multiple && marked.length) {
                for (const k of ["screens", "windows"]) for (const i of ask[k] || []) if (isMarked(k, i)) t.push(targetOf(k, i));
            } else if (it) t = [targetOf(kind, it)];
            if (t.length) Cast.answer(t, persist && remember);
        }
        function move(d) {
            const n = items.length;
            if (!n) return;
            setSel(Math.max(0, Math.min(n - 1, sel + d)));
            grid.reveal(false);
        }
        function cycle(d) { if (kinds.length > 1) tab = (tab + d + kinds.length) % kinds.length; }
        onKindChanged: Qt.callLater(() => grid.reveal(true))

        property bool settled: false
        Timer { interval: 500; running: true; onTriggered: win.settled = true }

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
            width: Theme.px(1120)
            height: col.implicitHeight
            x: Math.round((parent.width - width) / 2)
            y: Math.round((parent.height - height) / 2) + (panel.gone ? Theme.px(10) : 0)
            opacity: panel.gone ? 0 : 1
            Behavior on y { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: panel.out ? Theme.easeOut : Theme.easeEmph } }
            Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
            MouseArea { anchors.fill: parent }   // clicks on the panel don't reach the scrim

            focus: true
            Keys.onPressed: ev => {
                const k = ev.key;
                if (k === Qt.Key_Escape) Ui.close();
                else if (k === Qt.Key_Return || k === Qt.Key_Enter) win.share();
                else if (k === Qt.Key_Space) win.mark();
                else if (k === Qt.Key_Backtab || (k === Qt.Key_Tab && ev.modifiers & Qt.ShiftModifier)) win.cycle(-1);
                else if (k === Qt.Key_Tab) win.cycle(1);
                else if (k === Qt.Key_Right || k === Qt.Key_L) win.move(1);
                else if (k === Qt.Key_Left || k === Qt.Key_H) win.move(-1);
                else if (k === Qt.Key_Down || k === Qt.Key_J) win.move(grid.cols);
                else if (k === Qt.Key_Up || k === Qt.Key_K) win.move(-grid.cols);
                else if (k === Qt.Key_Home) win.move(-win.items.length);
                else if (k === Qt.Key_End) win.move(win.items.length);
                else return;
                ev.accepted = true;
            }

            Column {
                id: col
                width: parent.width

                // ── tabs: what kind ─────────────────────────────────────
                Item {
                    width: parent.width; height: Theme.px(48)
                    Row {
                        id: tabs
                        x: Theme.px(28); height: parent.height
                        spacing: Theme.px(26)
                        Repeater {
                            model: win.kinds
                            TypeOn {
                                required property var modelData
                                required property int index
                                anchors.verticalCenter: parent.verticalCenter
                                label: true; to: modelData[1]; delay: 40 + index * 110; step: 30
                                color: index === win.tab ? Theme.ink : tabHit.containsMouse ? Theme.ink2 : Theme.ink3
                                Behavior on color { ColorAnimation { duration: Theme.mBase } }
                                MouseArea { id: tabHit; anchors.fill: parent; anchors.margins: -10; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor; onClicked: win.tab = parent.index }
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
                    // who asks
                    Row {
                        anchors { right: kanji.left; rightMargin: Theme.px(22); verticalCenter: parent.verticalCenter }
                        spacing: Theme.px(8)
                        AppIcon {
                            visible: !!win.app.icon
                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.px(14); height: width
                            icon: win.app.icon || ""
                            color: Theme.ink3
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: win.appName + " asks to see your screen"
                            color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tLabel
                            renderType: Text.NativeRendering
                        }
                    }
                    Text {
                        id: kanji
                        anchors { right: parent.right; rightMargin: Theme.px(28); verticalCenter: parent.verticalCenter }
                        text: "映"; color: Theme.ink3
                        font.family: Theme.fCjk; font.pixelSize: Theme.px(15)
                    }
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink4 }
                }

                // ── body: what can be shared, and the chosen one ────────
                Item {
                    id: body
                    width: parent.width
                    // one height for both tabs, so the panel does not jump when they change
                    height: Math.max(side.implicitHeight, Theme.px(540))

                    ScrollList {
                        id: grid
                        width: Theme.px(720)
                        readonly property int cols: win.windows ? 3 : 2
                        readonly property int pad: Theme.px(28)
                        readonly property int gap: Theme.px(18)
                        readonly property int cellW: Math.floor((width - 2 * pad - (cols - 1) * gap) / cols)
                        readonly property int cellH: Math.round(cellW * 10 / 16) + Theme.px(46)
                        readonly property int rowH: cellH + gap
                        readonly property int rows: Math.ceil(win.items.length / cols)
                        height: body.height
                        topMargin: Theme.px(24); bottomMargin: Theme.px(24)
                        clip: true
                        notch: rowH
                        model: rows
                        function reveal(now) {
                            const r = Math.floor(win.sel / cols), top = r * rowH, bottom = top + cellH;
                            let to = NaN;
                            if (top - topMargin < contentY) to = top - topMargin;
                            else if (bottom + bottomMargin > contentY + height) to = bottom + bottomMargin - height;
                            if (isNaN(to)) return;
                            if (now) contentY = to; else scrollTo(to);
                        }
                        delegate: Item {
                            id: line
                            required property int index
                            width: grid.width; height: grid.rowH
                            Arrive { on: !win.settled; delay: 80 + line.index * 40 }
                            Row {
                                x: grid.pad
                                spacing: grid.gap
                                Repeater {
                                    model: Math.max(0, Math.min(grid.cols, win.items.length - line.index * grid.cols))
                                    Source {
                                        required property int index
                                        readonly property int at: line.index * grid.cols + index
                                        width: grid.cellW; height: grid.cellH
                                        it: win.items[at] || null
                                        isWindow: win.windows
                                        chosen: at === win.sel
                                        marked: win.multiple && !!it && win.isMarked(win.kind, it)
                                        ready: Cast.thumbs > 0
                                        onPicked: win.setSel(at)
                                        onActivated: { win.setSel(at); win.share(); }
                                    }
                                }
                            }
                        }
                    }
                    // nothing of this kind: say so
                    Text {
                        visible: win.items.length === 0
                        x: grid.pad; y: grid.topMargin + Theme.px(8)
                        width: grid.width - 2 * grid.pad; wrapMode: Text.WordWrap
                        text: win.windows ? "No windows open." : "No screens to share."
                        color: Theme.ink2; font.family: Theme.fDisplay; font.pixelSize: Theme.px(18); font.italic: true
                    }
                    Rectangle { x: grid.width; width: 1; height: parent.height; color: Theme.ink4 }

                    // ── the chosen one ──────────────────────────────────
                    Column {
                        id: side
                        x: grid.width + 1 + Theme.px(32)
                        width: parent.width - x - Theme.px(32)
                        topPadding: Theme.px(24); bottomPadding: Theme.px(24)

                        // the picture, whole: a tall window stands in the frame, a wide screen fills it
                        Item {
                            id: frame
                            width: parent.width; height: Math.round(width * 10 / 16)
                            readonly property real aspect: win.it && win.it.w > 0 && win.it.h > 0 ? win.it.w / win.it.h : 16 / 10
                            Rectangle { anchors.fill: parent; color: Theme.bg }
                            Item {
                                id: fit
                                width: Math.min(frame.width, Math.round(frame.height * frame.aspect))
                                height: Math.min(frame.height, Math.round(frame.width / frame.aspect))
                                anchors.centerIn: parent
                                Behavior on width { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
                                Behavior on height { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
                                Cover {
                                    anchors.fill: parent
                                    source: Cast.thumbs > 0 && win.it && win.it.thumb ? "file://" + win.it.thumb : ""
                                    texels: 320
                                    duration: 420
                                }
                            }
                            Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: Theme.ink4 }
                            Ticks { color: Theme.ink3 }
                            // the pictures are being taken: a running hairline along the bottom, after 300 ms
                            Item {
                                id: busy
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
                                height: 1; clip: true
                                readonly property bool want: Cast.thumbs === 0 && win.items.length > 0
                                property bool on: false
                                onWantChanged: { if (want) late.restart(); else { late.stop(); on = false; } }
                                Component.onCompleted: if (want) late.restart()
                                Timer { id: late; interval: 300; onTriggered: busy.on = true }
                                opacity: on ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
                                Rectangle {
                                    width: parent.width * 0.28; height: 1; color: Theme.ink2
                                    NumberAnimation on x { running: busy.on; loops: Animation.Infinite; from: -busy.width * 0.28; to: busy.width; duration: 1100; easing.type: Easing.InOutQuad }
                                }
                            }
                        }

                        Item { width: 1; height: Theme.px(22) }
                        // its name types itself: from one to the next only what differs
                        TypeOn {
                            width: Math.min(implicitWidth, parent.width); clip: true
                            to: !win.it ? "" : win.windows ? (win.it.title || win.it.appId || "Untitled") : win.it.name
                            step: 18; delay: 120
                            color: Theme.ink
                            font: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(24), weight: Font.Light })
                        }
                        Item { width: 1; height: Theme.px(8) }
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            text: {
                                const i = win.it;
                                if (!i) return "";
                                const size = i.w && i.h ? i.w + " × " + i.h : "";
                                if (win.windows) return [i.appId, i.ws ? "workspace " + i.ws : "", size].filter(s => s).join(" · ");
                                return [[i.make, i.model].filter(s => s).join(" "), size].filter(s => s).join(" · ");
                            }
                            color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11.5)
                            renderType: Text.NativeRendering
                        }

                        Item { width: 1; height: Theme.px(26) }
                        Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
                        Item { width: 1; height: Theme.px(18) }

                        // who will see what
                        Text {
                            width: parent.width; wrapMode: Text.WordWrap
                            text: {
                                const n = win.multiple && win.marked.length > 1 ? win.marked.length : 0;
                                if (n) return win.appName + " will see the " + n + " you marked.";
                                return win.windows ? win.appName + " will see this window, and only it, wherever it is."
                                                   : win.appName + " will see everything on this screen.";
                            }
                            color: Theme.ink2; font.family: Theme.fDisplay; font.italic: true; font.pixelSize: Theme.px(15)
                            lineHeight: 1.15
                            height: Math.max(implicitHeight, Theme.px(40))     // two lines' room on both tabs
                        }
                        Item { width: 1; height: Theme.px(18) }
                        // Remember: only when the app asks to keep the choice across its runs
                        Item {
                            visible: win.persist
                            width: parent.width; height: visible ? Theme.px(24) : 0
                            Label { anchors.verticalCenter: parent.verticalCenter; text: "Next time, without asking" }
                            Switch {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                checked: win.remember
                                onToggled: on => win.remember = on
                            }
                        }
                        Item { width: 1; height: win.persist ? Theme.px(22) : Theme.px(4) }
                        // Share: the one bone button; Cancel beside it
                        Row {
                            spacing: Theme.px(10)
                            Rectangle {
                                id: shareBtn
                                readonly property bool can: !!win.it || win.marked.length > 0
                                width: Theme.px(132); height: Theme.px(34)
                                color: !can ? "transparent" : shareHit.pressed ? Qt.darker(Theme.ink, 1.12) : shareHit.containsMouse ? Qt.lighter(Theme.ink, 1.06) : Theme.ink
                                border.width: can ? 0 : 1; border.color: Theme.ink4
                                scale: shareHit.pressed ? 0.98 : 1
                                Behavior on color { ColorAnimation { duration: Theme.mFast } }
                                Behavior on scale { NumberAnimation { duration: Theme.mFast } }
                                Text {
                                    anchors.centerIn: parent
                                    text: "Share"
                                    color: shareBtn.can ? Theme.base : Theme.ink3
                                    font.family: Theme.fUi; font.pixelSize: Theme.tLabel; font.weight: Font.DemiBold
                                    font.capitalization: Font.AllUppercase; font.letterSpacing: Theme.tLabel * 0.18
                                }
                                MouseArea { id: shareHit; anchors.fill: parent; enabled: shareBtn.can; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor; onClicked: win.share() }
                            }
                            Rectangle {
                                width: Theme.px(104); height: Theme.px(34)
                                color: cancelHit.pressed ? Theme.press : cancelHit.containsMouse ? Theme.hover : "transparent"
                                border.width: 1; border.color: cancelHit.containsMouse ? Theme.ink3 : Theme.ink4
                                Behavior on color { ColorAnimation { duration: Theme.mFast } }
                                Text {
                                    anchors.centerIn: parent
                                    text: "Cancel"
                                    color: cancelHit.containsMouse ? Theme.ink : Theme.ink2
                                    font.family: Theme.fUi; font.pixelSize: Theme.tLabel; font.weight: Font.Medium
                                    font.capitalization: Font.AllUppercase; font.letterSpacing: Theme.tLabel * 0.18
                                }
                                MouseArea { id: cancelHit; anchors.fill: parent; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor; onClicked: Ui.close() }
                            }
                        }
                    }
                }

                // ── keys ────────────────────────────────────────────────
                Item {
                    width: parent.width; height: Theme.px(52)
                    Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
                    Row {
                        x: Theme.px(28); anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.px(22)
                        Repeater {
                            model: [["↵", "Share"]].concat(win.kinds.length > 1 ? [["⇥", "Screens / windows"]] : [])
                                .concat([["←→↑↓", "Move"]]).concat(win.multiple ? [["␣", "Mark"]] : [])
                            Row {
                                required property var modelData
                                spacing: Theme.s2
                                Key { text: parent.modelData[0]; anchors.verticalCenter: parent.verticalCenter }
                                Label { text: parent.modelData[1]; anchors.verticalCenter: parent.verticalCenter }
                            }
                        }
                    }
                    Text {
                        anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter }
                        visible: win.items.length > 0
                        text: String(win.sel + 1).padStart(2, "0") + " / " + String(win.items.length).padStart(2, "0")
                        color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tLabel
                        renderType: Text.NativeRendering
                    }
                    Row {
                        anchors { right: parent.right; rightMargin: Theme.px(28); verticalCenter: parent.verticalCenter }
                        spacing: Theme.s2
                        Key { text: "ESC"; anchors.verticalCenter: parent.verticalCenter }
                        Label { text: "Cancel"; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
            }
        }
    }
}
