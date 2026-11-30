pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.components
import qs.services
import "pages.js" as P

// Settings: everything in one window. A window of its own (niri floats it, see niri/config.kdl), so it
// sits with the other windows, Alt Tabs and closes with Mod Q; it exists only while open.
// Left: search and the pages; right: the page. Changes apply at once; Ctrl Z takes them back.
//
//   / or Ctrl F search · Esc leaves the search · ↑↓ or Ctrl PgUp/PgDn previous / next page ·
//   PgUp/PgDn Home/End scroll · Ctrl Z undo
Lazy {
    id: lazy
    want: Ui.settings
    exitMs: 0

    FloatingWindow {
        id: win
        readonly property var page: P.BY_ID[Ui.settingsPage] || P.PAGES[0]
        title: "Settings — " + (query.text ? "Search" : page.title)
        implicitWidth: Theme.px(1360); implicitHeight: Theme.px(900)
        minimumSize: Qt.size(Theme.px(860), Theme.px(560))
        color: Theme.base
        visible: true
        onClosed: Ui.settings = false
        Component.onDestruction: Edits.forget()

        property string niriV: ""
        Process { running: true; command: ["niri", "--version"]; stdout: StdioCollector { onStreamFinished: win.niriV = text.trim().split(" ")[1] || "" } }

        property string flashKey: ""
        Timer { id: unflash; interval: 1400; onTriggered: win.flashKey = "" }
        function go(id, key) {
            query.text = "";
            if (Ui.settingsPage !== id) { Ui.settingsPage = id; enter.restart(); }
            flick.contentY = 0;
            if (key) { flashKey = key; unflash.restart(); scrollTo.restart(); }
        }
        // after the page is laid out: bring the found row into view
        Timer {
            id: scrollTo; interval: 60
            onTriggered: {
                const r = view.rowItem(win.flashKey);
                if (!r) return;
                const y = r.mapToItem(content, 0, 0).y;
                flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, y + content.y - flick.height / 3));
            }
        }
        function undo() {
            const key = Edits.undo();
            if (!key) return;
            // show where it happened
            for (const p of P.PAGES) for (const g of p.groups) for (const r of g.rows)
                if (r.key === key) { if (!query.text) go(p.id, key); return; }
        }
        // pages for hardware this computer has (Tablet & touch only with one)
        readonly property var pages: P.PAGES.filter(p => !p.when || p.when(Prefs, Probe))
        function step(d) {
            const i = pages.indexOf(win.page), n = pages.length;
            go(pages[(i + d + n) % n].id);
        }
        Component.onCompleted: { Probe.need("dev"); Probe.need("has"); }

        Item {
            id: body
            anchors.fill: parent
            focus: true
            Keys.onPressed: ev => {
                const ctrl = ev.modifiers & Qt.ControlModifier;
                if (ctrl && ev.key === Qt.Key_Z) win.undo();
                else if ((ctrl && ev.key === Qt.Key_F) || ev.key === Qt.Key_Slash) query.forceActiveFocus();
                else if (ctrl && ev.key === Qt.Key_PageDown || !ctrl && ev.key === Qt.Key_Down && !query.text) win.step(1);
                else if (ctrl && ev.key === Qt.Key_PageUp || !ctrl && ev.key === Qt.Key_Up && !query.text) win.step(-1);
                else if (ev.key === Qt.Key_PageDown) flick.scrollBy(flick.height * 0.85);
                else if (ev.key === Qt.Key_PageUp) flick.scrollBy(-flick.height * 0.85);
                else if (ev.key === Qt.Key_Home) flick.scrollBy(-flick.contentHeight);
                else if (ev.key === Qt.Key_End) flick.scrollBy(flick.contentHeight);
                else if (ev.key === Qt.Key_Escape && query.text) query.text = "";
                else return;
                ev.accepted = true;
            }
            // a click on empty space takes the keyboard back from a text field
            MouseArea { anchors.fill: parent; onPressed: ev => { body.forceActiveFocus(); ev.accepted = false; } }

            Grain { opacity: 0.06 }

            // ── side: search and the pages ─────────────────────────────────
            Item {
                id: side
                width: Theme.px(300); height: parent.height
                Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.ink4 }

                Item {
                    id: top
                    x: Theme.px(24); y: Theme.px(22); width: parent.width - Theme.px(48); height: Theme.px(18)
                    Label { anchors.verticalCenter: parent.verticalCenter; text: "Settings" }
                    Text { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: "余"; color: Theme.ink3; font.family: Theme.fCjk; font.pixelSize: Theme.px(15) }
                }
                Item {
                    id: search
                    x: Theme.px(24); anchors.top: top.bottom; anchors.topMargin: Theme.px(18)
                    width: parent.width - Theme.px(48); height: Theme.px(30)
                    HoverHandler { id: searchHover; cursorShape: Qt.IBeamCursor }
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 15; color: query.activeFocus || searchHover.hovered ? Theme.ink : Theme.ink3
                        Behavior on color { ColorAnimation { duration: Theme.mFast } } }
                    TextInput {
                        id: query
                        anchors { left: parent.left; leftMargin: Theme.px(27); right: tail.left; rightMargin: Theme.px(8); verticalCenter: parent.verticalCenter }
                        color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.tBody
                        selectionColor: Theme.ink3; selectedTextColor: Theme.bg; clip: true; selectByMouse: true
                        onTextChanged: flick.contentY = 0
                        Component.onCompleted: { text = Ui.settingsQuery; Ui.settingsQuery = ""; }
                        Connections { target: Ui; function onSettingsSearch(q) { query.text = q; Ui.settingsQuery = ""; } }
                        Keys.onEscapePressed: { text = ""; body.forceActiveFocus(); }
                        Keys.onDownPressed: body.forceActiveFocus()
                        Keys.onReturnPressed: { const r = results.list[0]; if (r) win.go(r.page.id, r.row.key || r.row.title); body.forceActiveFocus(); }
                        Text { anchors.fill: parent; visible: !query.text; text: "Search settings"; color: Theme.ink3; font: query.font }
                    }
                    Item {
                        id: tail
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        width: query.text ? Theme.px(16) : slash.width; height: Theme.px(16)
                        Key { id: slash; anchors.centerIn: parent; text: "/"; visible: !query.text && !query.activeFocus }
                        IconButton { anchors.centerIn: parent; visible: !!query.text; name: "x"; size: 14; color: Theme.ink3
                            onClicked: { query.text = ""; query.forceActiveFocus(); } }
                    }
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1
                        color: query.activeFocus ? Theme.ink3 : searchHover.hovered ? Theme.ink3 : Theme.ink4
                        Behavior on color { ColorAnimation { duration: Theme.mFast } } }
                    MouseArea { anchors.fill: parent; z: -1; onClicked: query.forceActiveFocus() }
                }

                Flickable {
                    id: navFlick
                    anchors { top: search.bottom; topMargin: Theme.px(20); bottom: ver.top; bottomMargin: Theme.px(12) }
                    width: parent.width
                    contentHeight: nav.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: nav
                        width: parent.width
                        Repeater {
                            model: P.GROUPS
                            Column {
                                id: grp
                                required property string modelData
                                required property int index
                                width: nav.width
                                // groups part with a hairline, as in the mockup
                                Rectangle { visible: grp.index > 0; width: parent.width - 1; height: 1; color: Theme.ink4 }
                                Item { width: 1; height: Theme.px(grp.index > 0 ? 14 : 0) }
                                Label { x: Theme.px(24); topPadding: Theme.px(4); bottomPadding: Theme.px(10); text: grp.modelData }
                                Repeater {
                                    model: P.PAGES.filter(p => p.group === grp.modelData && (!p.when || p.when(Prefs, Probe)))
                                    Item {
                                        id: item
                                        required property var modelData
                                        readonly property bool on: !query.text && win.page.id === modelData.id
                                        width: nav.width - 1; height: Theme.px(36)
                                        Rectangle {
                                            anchors.fill: parent
                                            color: item.on || hit.pressed ? Theme.press : hit.containsMouse ? Theme.hover : "transparent"
                                            Behavior on color { ColorAnimation { duration: Theme.mFast } }
                                        }
                                        Rectangle {
                                            width: 2; height: parent.height; color: Theme.ink
                                            opacity: item.on ? 1 : 0
                                            Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
                                        }
                                        Icon {
                                            x: Theme.px(24); anchors.verticalCenter: parent.verticalCenter; name: item.modelData.icon; size: 16
                                            color: item.on ? Theme.ink : hit.containsMouse ? Theme.ink2 : Theme.ink3
                                            Behavior on color { ColorAnimation { duration: Theme.mFast } }
                                        }
                                        Text {
                                            x: Theme.px(24 + 16 + 14); anchors.verticalCenter: parent.verticalCenter
                                            text: item.modelData.title
                                            color: item.on || hit.containsMouse ? Theme.ink : Theme.ink2
                                            font.family: Theme.fUi; font.pixelSize: Theme.tBody
                                            Behavior on color { ColorAnimation { duration: Theme.mFast } }
                                        }
                                        MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { win.go(item.modelData.id); body.forceActiveFocus(); } }
                                    }
                                }
                                Item { width: 1; height: Theme.px(14) }
                            }
                        }
                    }
                }
                // bottom: the last change and how to take it back, or the versions
                Text {
                    id: ver
                    x: Theme.px(24); anchors.bottom: parent.bottom; anchors.bottomMargin: Theme.px(22)
                    width: parent.width - Theme.px(48); elide: Text.ElideRight
                    text: Edits.count ? "Ctrl Z  undo " + Edits.last.toLowerCase() : "yohaku 0.1" + (win.niriV ? "  ·  niri " + win.niriV : "")
                    color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11)
                    MouseArea { anchors.fill: parent; enabled: Edits.count > 0; cursorShape: Qt.PointingHandCursor; onClicked: win.undo() }
                }
            }

            // ── the page, or what search found ─────────────────────────────
            Flickable {
                id: flick
                anchors { left: side.right; right: parent.right; top: parent.top; bottom: parent.bottom }
                contentHeight: content.implicitHeight + Theme.px(44) + Theme.px(60)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickDeceleration: 4000; maximumFlickVelocity: 5000
                function scrollBy(d) { anim.to = Math.max(0, Math.min(contentHeight - height, contentY + d)); anim.restart(); }
                NumberAnimation { id: anim; target: flick; property: "contentY"; duration: Theme.mBase; easing.type: Easing.OutCubic }
                Item {
                    id: content
                    x: Theme.px(64); y: Theme.px(44)
                    width: flick.width - Theme.px(128)
                    implicitHeight: query.text ? results.implicitHeight : view.implicitHeight
                    // a new page arrives: rises a little and fades in
                    property real lift: 0
                    opacity: 1
                    transform: Translate { y: content.lift }
                    ParallelAnimation {
                        id: enter
                        NumberAnimation { target: content; property: "opacity"; from: 0; to: 1; duration: Theme.mBase; easing.type: Easing.OutCubic }
                        NumberAnimation { target: content; property: "lift"; from: Theme.px(10); to: 0; duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph }
                    }
                    PageView {
                        id: view
                        visible: !query.text
                        width: parent.width
                        page: win.page
                        flashKey: win.flashKey
                        onOpen: p => win.go(p)
                    }
                    Results { id: results; visible: !!query.text; width: parent.width; query: query.text; onOpen: (p, k) => win.go(p, k) }
                }
            }
            // a hairline that shows how far down the page is; it widens under the pointer and can be dragged
            Item {
                id: bar
                visible: flick.contentHeight > flick.height
                x: parent.width - Theme.px(12); width: Theme.px(12); height: parent.height
                HoverHandler { id: barHover }
                Rectangle {
                    x: parent.width - Theme.px(6) - width / 2
                    width: barHover.hovered || barDrag.pressed ? 3 : 1
                    y: flick.visibleArea.yPosition * flick.height; height: Math.max(Theme.px(24), flick.visibleArea.heightRatio * flick.height)
                    color: barHover.hovered || barDrag.pressed ? Theme.ink2 : Theme.ink3
                    Behavior on width { NumberAnimation { duration: Theme.mFast } }
                }
                MouseArea {
                    id: barDrag; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    property real grab: 0
                    onPressed: ev => grab = ev.y - flick.visibleArea.yPosition * flick.height
                    onPositionChanged: ev => { if (pressed) flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, (ev.y - grab) / flick.height * flick.contentHeight)); }
                }
            }
            Rectangle {     // the page fades out at the bottom
                anchors { left: side.right; right: parent.right; rightMargin: Theme.px(12); bottom: parent.bottom }
                height: Theme.px(80)
                gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: Theme.base } }
            }
            Ticks {}
        }
    }
}
