pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.components
import qs.services
import "pages.js" as P

// Settings: everything in one sheet over the dimmed screen, opened as the wallpaper chooser is: the scrim
// darkens, the sheet rises a little and fades in, its words type and its lines come in. It exists only while
// open. Closed (its key again, Esc, a click beside it), the opening plays backwards before it goes: the words
// backspace, the pages leave line by line, the page fades, the sheet drops (components/Reverse). While a file
// dialog of a page or a polkit password prompt is open (Ui.aside) the sheet steps aside, so it is not under it.
// Left: search and the pages; right: the page. Changes apply at once; Ctrl Z takes them back. One thing of a
// page (a game) may open in a panel beside the sheet (Aside, Ui.settingsAside): the sheet steps left for it.
//
//   / or Ctrl F search · Esc leaves the search · ↑↓ or Ctrl PgUp/PgDn previous / next page ·
//   PgUp/PgDn Home/End scroll · Ctrl Z undo · Esc leaves the search, then the panel beside, then closes
Lazy {
    id: lazy
    want: Ui.settings
    exitMs: Math.round(700 * Theme._m) + Theme.mSlow     // the close plays the open backwards (components/Reverse)

    PanelWindow {
        id: win
        readonly property var page: P.BY_ID[Ui.settingsPage] || P.PAGES[0]
        screen: Ui.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        visible: !Ui.aside
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "yohaku-settings"
        WlrLayershell.keyboardFocus: body.reverse.leaving || Ui.auth ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
        mask: body.reverse.leaving ? passThrough : null
        property Region passThrough: Region {}
        // niri's shortcuts come here while it is open (NiriConf.held): Super+Q closes this, not the window under
        // it. One for the whole window, the Shortcuts page's key recorder included (a surface may have only one)
        ShortcutInhibitor { window: win; enabled: !body.reverse.leaving }
        Component.onDestruction: { Edits.forget(); if (typeof Ui !== "undefined") Ui.dim("settings", false); }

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
        Component.onCompleted: { Probe.need("dev"); Probe.need("has"); enter.start(); }
        // the opening is over: lines added to the side later (a tablet plugged in) are there at once
        property bool settled: false
        Timer { running: true; interval: 1400; onTriggered: win.settled = true }

        // the sheet's own size: at most 1360 × 900, never past the screen
        readonly property real restW: Math.min(Theme.px(1360), width - Theme.px(64))
        readonly property real restH: Math.min(Theme.px(900), height - Theme.px(64))
        // the scrim is walls/Dim, one for all the sheets: this one asks for it while it shows, so going from one
        // sheet to another keeps the screen dimmed (each plays its own close and open meanwhile); a click
        // beside the sheet closes it
        readonly property bool dimOn: !body.reverse.gone
        // another sheet took its place: the words go at once and the sheet fades under the new one
        readonly property bool replaced: !lazy.shown && Ui.sheet !== "" && Ui.sheet !== "settings"
        onDimOnChanged: Ui.dim("settings", dimOn)
        MouseArea { anchors.fill: parent; z: -2; onClicked: Ui.settings = false }

        // the panel beside the sheet (one game of Settings → Games: settings/Aside): the sheet steps left by
        // half of it and the panel comes out from under its right edge; where the screen has no room for both,
        // it comes over the sheet's right part instead
        readonly property bool asideOn: !!Ui.settingsAside && !!Ui.settingsAside.aside && !body.reverse.leaving
        readonly property real asideW: Theme.px(540)
        readonly property real asideGap: Theme.px(14)
        readonly property bool asideFits: restW + asideGap + asideW <= width - Theme.px(64)
        property real asideOut: asideOn ? 1 : 0          // 0 → 1 as it comes out
        Behavior on asideOut { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: win.asideOn ? Theme.easeEmph : Theme.easeOut } }
        Loader {
            id: asideLoader
            active: win.asideOut > 0
            z: win.asideFits ? -1 : 1
            x: win.asideFits ? sheet.x + sheet.width + win.asideGap - (1 - win.asideOut) * Theme.px(60)
                             : sheet.x + sheet.width - win.asideW + (1 - win.asideOut) * Theme.px(40)
            y: sheet.y
            width: win.asideW; height: sheet.height
            opacity: win.asideOut * sheet.opacity
            sourceComponent: Aside { home: body }
        }

        // the sheet: the Panel's look (hairline, grain, ticks)
        Rectangle {
            id: sheet
            width: win.restW
            height: win.restH
            x: Math.round((win.width - width) / 2 - (win.asideFits ? win.asideOut * (win.asideW + win.asideGap) / 2 : 0))
            y: Math.round((win.height - height) / 2) + (body.reverse.gone && !win.replaced ? Theme.px(10) : 0)
            color: Theme.base
            border.width: Theme.hair; border.color: Theme.ink4
            opacity: body.reverse.gone || win.replaced ? 0 : 1
            Behavior on y { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: body.reverse.out ? Theme.easeOut : Theme.easeEmph } }
            Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
            MouseArea { anchors.fill: parent }   // clicks on the sheet don't reach the scrim
            Ticks {}

            Item {
                id: body
                anchors.fill: parent; anchors.margins: Theme.hair
                opacity: win.replaced ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: Theme.mFast; easing.type: Easing.OutCubic } }
                focus: true
                // what the typed words and arriving lines play backwards with (components/Typer, Arrive)
                readonly property Reverse reverse: Reverse { leaving: !lazy.shown }
                Keys.onPressed: ev => {
                    if (NiriConf.held(ev, () => Ui.settings = false)) { ev.accepted = true; return; }
                    const ctrl = ev.modifiers & Qt.ControlModifier;
                    if (ctrl && ev.key === Qt.Key_Z) win.undo();
                    else if ((ctrl && ev.key === Qt.Key_F) || ev.key === Qt.Key_Slash || ev.nativeScanCode === 61 && !ctrl) query.forceActiveFocus();      // 61: the "/" key in any layout
                    else if (ctrl && ev.key === Qt.Key_PageDown || !ctrl && ev.key === Qt.Key_Down && !query.text) win.step(1);
                    else if (ctrl && ev.key === Qt.Key_PageUp || !ctrl && ev.key === Qt.Key_Up && !query.text) win.step(-1);
                    else if (ev.key === Qt.Key_PageDown) flick.scrollBy(flick.height * 0.85);
                    else if (ev.key === Qt.Key_PageUp) flick.scrollBy(-flick.height * 0.85);
                    else if (ev.key === Qt.Key_Home) flick.scrollBy(-flick.contentHeight);
                    else if (ev.key === Qt.Key_End) flick.scrollBy(flick.contentHeight);
                    else if (ev.key === Qt.Key_Escape && query.text) query.text = "";
                    else if (ev.key === Qt.Key_Escape && Ui.settingsAside) Ui.settingsAside = null;
                    else if (ev.key === Qt.Key_Escape) Ui.settings = false;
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
                        // types itself as the window opens (the OSD's way), then the search hint, then the pages come in
                        Typed {
                            anchors.verticalCenter: parent.verticalCenter
                            text: sideTyper.typed
                            font: Qt.font({ family: Theme.fUi, pixelSize: Theme.tLabel, weight: Font.Medium,
                                            capitalization: Font.AllUppercase, letterSpacing: Theme.tLabel * Theme.trackLabel })
                            color: Theme.ink3
                            renderType: Text.NativeRendering
                            Typer { id: sideTyper; target: "Settings"; step: 34 }
                        }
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
                            onTextChanged: { flick.contentY = 0; if (text) Ui.settingsAside = null; }
                            Component.onCompleted: { text = Ui.settingsQuery; Ui.settingsQuery = ""; }
                            Connections { target: Ui; function onSettingsSearch(q) { query.text = q; Ui.settingsQuery = ""; } }
                            Keys.onPressed: ev => ev.accepted = NiriConf.held(ev, () => Ui.settings = false)   // Super+letter is niri's, not a letter
                            Keys.onEscapePressed: { text = ""; body.forceActiveFocus(); }
                            Keys.onDownPressed: body.forceActiveFocus()
                            Keys.onReturnPressed: { const r = results.list[0]; if (r) win.go(r.page.id, r.row.key || r.row.title); body.forceActiveFocus(); }
                            Typed {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !query.text
                                text: hintTyper.typed; color: Theme.ink3; font: query.font
                                Typer { id: hintTyper; target: "Search settings"; on: sideTyper.typed === sideTyper.target; step: 26 }
                            }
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

                    Scroll {
                        id: navFlick
                        anchors { top: search.bottom; topMargin: Theme.px(20); bottom: ver.top; bottomMargin: Theme.px(12) }
                        width: parent.width
                        contentHeight: nav.implicitHeight
                        clip: true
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
                                    // the group's name types just before its pages come in
                                    Item {
                                        width: parent.width; height: grpName.implicitHeight + Theme.px(14)
                                        Typed {
                                            id: grpName
                                            x: Theme.px(24); y: Theme.px(4)
                                            text: grpTyper.typed
                                            font: Qt.font({ family: Theme.fUi, pixelSize: Theme.tLabel, weight: Font.Medium,
                                                            capitalization: Font.AllUppercase, letterSpacing: Theme.tLabel * Theme.trackLabel })
                                            color: Theme.ink3
                                            renderType: Text.NativeRendering
                                            Typer { id: grpTyper; target: grpStart.done ? grp.modelData : ""; step: 30 }
                                            Timer {
                                                id: grpStart
                                                property bool done: false
                                                running: !done
                                                interval: win.settled ? 0 : Math.round((80 + grp.index * 5 * 26) * Theme._m)
                                                onTriggered: { done = true; if (win.settled) grpTyper.finish(); }
                                            }
                                        }
                                    }
                                    Repeater {
                                        model: P.PAGES.filter(p => p.group === grp.modelData && (!p.when || p.when(Prefs, Probe)))
                                        Item {
                                            id: item
                                            required property var modelData
                                            required property int index
                                            readonly property bool on: !query.text && win.page.id === modelData.id
                                            width: nav.width - 1; height: Theme.px(36)
                                            // as the window opens the pages come in line by line under the typed title
                                            Arrive { on: !win.settled; delay: 120 + (grp.index * 5 + item.index) * 26 }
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
                Scroll {
                    id: flick
                    anchors { left: side.right; right: parent.right; top: parent.top; bottom: parent.bottom }
                    // the page came in first, so it goes last
                    opacity: body.reverse.out ? 0 : 1
                    Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.InCubic } }
                    contentHeight: content.implicitHeight + Theme.px(44) + Theme.px(60)
                    clip: true
                    flickDeceleration: 4000; maximumFlickVelocity: 5000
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
            }
        }
    }
}
