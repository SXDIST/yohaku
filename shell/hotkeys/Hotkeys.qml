pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services
import "../services/binds.js" as B

// Every shortcut on one sheet (Mod+/, or Mod+?): niri's binds as Settings → Shortcuts has them,
// changed keys included, and the keys inside the shell's own panels. Typing filters; Esc, a click outside or
// the same keys again close it. Exists only while open.
Lazy {
    id: lazy
    exitMs: Math.round(700 * Theme._m) + Theme.mSlow     // the close plays the open backwards (components/Reverse)
    want: Ui.open === "keys"

    PanelWindow {
        id: win
        screen: Ui.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "yohaku-keys"
        // closing takes about as long as opening: the keyboard and the pointer go back at once
        WlrLayershell.keyboardFocus: panel.leaving ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
        // niri's shortcuts come here while it is open (NiriConf.held): Super+Q closes this, not the window under
        // it; its own keys (Mod+/ and the rest) still toggle it, through niri
        ShortcutInhibitor { window: win; enabled: !panel.leaving }
        mask: panel.leaving ? passThrough : null
        property Region passThrough: Region {}
        Component.onDestruction: if (typeof Ui !== "undefined") Ui.dim("keys", false)

        // ── what is shown ───────────────────────────────────────────────
        // keys inside the shell's panels: not niri binds, so not changeable
        readonly property var inside: [
            { group: "Launcher", items: [
                ["Open", "Return"], ["Actions of the row", "Tab"], ["Apps / windows", "Ctrl+Tab"],
                ["Run in a terminal", "Shift+Return"], ["Move", "Up Down"], ["Close", "Escape"]] },
            { group: "Clipboard", items: [
                ["Paste / copy only", "Return Shift+Return"], ["Pin, so it stays", "Tab"], ["Remove / clear history", "Delete Shift+Delete"],
                ["The first nine", "Ctrl+1…9"], ["Open / draw on it", "Ctrl+O Ctrl+E"], ["All / pinned / text / pictures", "Ctrl+Tab"], ["Move", "Up Down"]] },
            { group: "Wallpaper", items: [
                ["Set", "Return"], ["Dots / letters / photo", "Tab"], ["Move", "Left Right"], ["Close", "Escape"]] },
            { group: "Player", items: [
                ["Play / pause", "Space"], ["Seek", "Left Right"], ["Lyrics / equalizer", "Tab"]] },
            { group: "Settings window", items: [
                ["Search", "Slash"], ["Undo", "Ctrl+Z"], ["Pages", "Ctrl+Page_Up Ctrl+Page_Down"]] },
            // niri binds of the wheel (niri/config.kdl): Settings cannot record a wheel, so they are listed here
            { group: "Mouse", items: [
                ["Workspaces", "Mod+Wheel"], ["Windows", "Mod+Shift+Wheel"]] },
            { group: "Screenshot", items: [
                ["Area / text / video", "A T V"], ["Whole screen", "Space"], ["Keep (copy and save)", "Return"], ["Copy only / save only", "Ctrl+C Ctrl+S"],
                ["Edit", "E"], ["Copy the text in it", "Ctrl+Shift+C"], ["Pointer in the shot", "P"], ["Record what you hear", "S"], ["Record the microphone", "M"], ["Nudge / resize", "Left Shift+Left"], ["Step back", "Escape"]] },
            { group: "Screenshot editor", items: [
                ["Select / pen / marker", "V P M"], ["Line / arrow", "L A"], ["Box / oval", "B O"], ["Number / text / hide", "N T H"],
                ["Crop / turn", "C R"], ["Size", "1 2 3"], ["Undo / redo", "Ctrl+Z Ctrl+Shift+Z"], ["Copy / save", "Ctrl+C Ctrl+S"]] },
        ]
        // [{group, rows: [{title, keys: [[cap, cap…], …]}]}]; a key "A B" is two alternatives
        readonly property var groups: {
            const binds = Prefs.binds || {}, out = [];
            const caps = k => k.split(" ").map(one => B.pretty(one, Ui.modKey));
            for (const g of B.ALL) {
                const rows = [];
                let ws = null;
                for (const it of g.items) {
                    const k = B.keyOf(it.id, binds);
                    if (!k) continue;
                    // workspaces 1…5 on their default keys read as one row each
                    const m = /^(ws|to)(\d)$/.exec(it.id);
                    if (m && k === it.def) {
                        const title = m[1] === "ws" ? "Workspace 1…5" : "Move to workspace 1…5";
                        if (!rows.some(r => r.title === title))
                            rows.push({ title: title, keys: [B.pretty(it.def.replace(/\d$/, "1…5"), Ui.modKey)] });
                        continue;
                    }
                    // a second key for the same action (Terminal: T and Return) joins the first one's row
                    const same = rows.find(r => r.title === it.title);
                    if (same) same.keys.push(B.pretty(k, Ui.modKey));
                    else rows.push({ title: it.title, keys: [B.pretty(k, Ui.modKey)] });
                }
                // Super alone (services/SuperTap): not a niri bind, but a key all the same
                if (g.group === "Shell" && Prefs.data.superTap) {
                    const r = rows.find(r => r.title === "Start panel");
                    if (r) r.keys.unshift(["Super"]); else rows.unshift({ title: "Start panel", keys: [["Super"]] });
                }
                if (rows.length) out.push({ group: g.group, rows: rows });
            }
            for (const g of inside) out.push({ group: g.group, rows: g.items.map(([t, k]) => ({ title: t, keys: caps(k) })), inside: true });
            return out;
        }
        readonly property string query: input.text.trim().toLowerCase()
        readonly property var shown: {
            if (!query) return groups;
            const words = query.split(/\s+/);
            const out = [];
            for (const g of groups) {
                const hit = r => { const s = (g.group + " " + r.title + " " + r.keys.map(k => k.join(" ")).join(" ")).toLowerCase();
                                   return words.every(w => s.indexOf(w) >= 0); };
                const rows = g.rows.filter(hit);
                if (rows.length) out.push({ group: g.group, rows: rows, inside: g.inside });
            }
            return out;
        }
        // three columns, groups kept whole, each to the shortest column so far
        readonly property int columns: 3
        readonly property var cols: {
            const c = [], h = [];
            for (let i = 0; i < columns; i++) { c.push([]); h.push(0); }
            for (const g of shown) {
                let k = 0;
                for (let i = 1; i < columns; i++) if (h[i] < h[k]) k = i;
                c[k].push(g); h[k] += g.rows.length + 2.5;
            }
            return c;
        }

        // ── look ────────────────────────────────────────────────────────
        // opened as Settings and the wallpaper chooser are, and one of them: from either (or to Settings, by
        // "Change them in Settings"), the sheets hand over: the scrim stays, the frame turns into the other's
        readonly property real restW: Math.min(Theme.px(1240), width - Theme.px(80))
        // never past the screen: the screen's height, not the window's, which is 0 for its first moment. Then the
        // sheet sits centred on the top edge and glides from there into the middle, as the chooser's does
        readonly property real fullH: screen ? screen.height : height
        readonly property real restH: Math.min(col.implicitHeight, fullH - Theme.px(120))
        // centred on the whole sheet; while filtering the top stays put and the sheet shrinks upward
        property real top0: 0
        function keepTop() { if (!query) top0 = Math.round((height - restH) / 2); }
        onRestHChanged: keepTop()
        onHeightChanged: keepTop()
        SheetSwap {
            id: swap
            name: "keys"
            open: lazy.shown
            rest: Qt.rect(Math.round((win.width - win.restW) / 2), win.query ? win.top0 : Math.round((win.height - win.restH) / 2), win.restW, win.restH)
        }
        // the scrim is walls/Dim, one for all the sheets: this one asks for it while it shows (and while the
        // other takes its place); a click beside the sheet closes it
        readonly property bool dimOn: !panel.gone || swap.handing || swap.held
        onDimOnChanged: Ui.dim("keys", dimOn)
        MouseArea { anchors.fill: parent; onClicked: Ui.close() }

        Panel {
            id: panel
            leaving: !lazy.shown
            color: swap.handing ? "transparent" : Theme.base
            border.color: Qt.rgba(Theme.ink4.r, Theme.ink4.g, Theme.ink4.b, Theme.ink4.a * swap.edge)
            ticks: swap.edge
            grain: 0.06 * swap.content          // its grain comes with its content, as in Settings
            width: swap.at.width
            height: swap.at.height
            x: swap.at.x
            // the entry and the close are Settings' and the chooser's: it comes down into place fading in, and
            // goes dropping a little as it fades; the words type themselves meanwhile as the OSD's do: the title,
            // the filter's hint, each group's name in reading order with its rows coming in line by line under it
            y: swap.at.y + (panel.gone && !swap.held && !swap.handing ? Theme.px(10) : 0)
            opacity: swap.handing ? 1 : swap.covered ? 0 : swap.held || !panel.gone ? 1 : 0
            clip: true
            Behavior on y { enabled: !swap.handing; NumberAnimation { duration: Theme.mSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: panel.out ? Theme.easeOut : Theme.easeEmph } }
            // covered by the other sheet's whole ground: gone at once, unseen
            Behavior on opacity { enabled: !swap.covered; NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
            // the sheet lays itself out after the window is made: animating that grew the panel from the head
            // down and moved it up while it opened. Height animates only once the entry is over (filtering).
            property bool settled: false
            Timer { running: lazy.shown && !swap.handing; interval: Theme.mSlow; onTriggered: panel.settled = true }
            Behavior on height { enabled: panel.settled && !swap.handing; NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeOut } }
            SheetDots { swap: swap }
            MouseArea { anchors.fill: parent }   // clicks on the panel don't reach the scrim

            Column {
                id: col
                // its own width while the frame grows or shrinks around it (SheetSwap), centred in it
                width: win.restW
                x: Math.round((parent.width - width) / 2)
                y: swap.handing ? Math.round((parent.height - win.restH) / 2) : 0
                opacity: swap.content
                // head: the title, and a filter line that takes whatever is typed
                Item {
                    width: parent.width; height: Theme.px(92)
                    Typed {
                        id: title
                        x: Theme.px(36); anchors.verticalCenter: parent.verticalCenter
                        text: titleTyper.typed
                        font: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(34), weight: Font.Light })
                        Typer { id: titleTyper; target: "Shortcuts"; on: lazy.shown; step: 46 }
                        // a hairline caret while it types, fading once the word is whole (the OSD's)
                        Rectangle {
                            x: parent.advance + Theme.px(5); anchors.verticalCenter: parent.verticalCenter
                            width: 1; height: Theme.px(28); color: Theme.ink
                            opacity: titleTyper.running ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } }
                        }
                    }
                    Icon {
                        id: glass
                        x: filter.x - Theme.px(26); anchors.verticalCenter: parent.verticalCenter
                        name: "search"; size: Theme.px(15); color: input.text ? Theme.ink2 : Theme.ink3
                    }
                    Item {
                        id: filter
                        anchors { right: parent.right; rightMargin: Theme.px(36); verticalCenter: parent.verticalCenter }
                        width: Theme.px(260); height: Theme.px(30)
                        TextInput {
                            id: input
                            anchors.fill: parent
                            verticalAlignment: TextInput.AlignVCenter
                            focus: true
                            color: Theme.ink; selectionColor: Theme.ink4; selectedTextColor: Theme.ink
                            font.family: Theme.fUi; font.pixelSize: Theme.px(14)
                            clip: true
                            // the hint types once the title is whole
                            Typed {
                                visible: !input.text
                                anchors.verticalCenter: parent.verticalCenter
                                text: hintTyper.typed
                                font: Qt.font({ family: Theme.fUi, pixelSize: Theme.px(14), italic: true })
                                color: Theme.ink3
                                Typer { id: hintTyper; target: "Type to filter"; on: titleTyper.typed === titleTyper.target; step: 30 }
                            }
                            Keys.onPressed: ev => {
                                if (NiriConf.held(ev, () => Ui.close())) { ev.accepted = true; return; }   // Super+letter is niri's, not a letter
                                if (ev.key === Qt.Key_Escape) { if (input.text) input.text = ""; else Ui.close(); }
                                else if (ev.key === Qt.Key_Down || ev.key === Qt.Key_PageDown) body.flick(0, -1600);
                                else if (ev.key === Qt.Key_Up || ev.key === Qt.Key_PageUp) body.flick(0, 1600);
                                else return;
                                ev.accepted = true;
                            }
                        }
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: input.text ? Theme.ink3 : Theme.ink5 }
                    }
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink4 }
                }
                // the sheet
                Scroll {
                    id: body
                    width: parent.width
                    height: Math.min(contentHeight, win.fullH - Theme.px(120) - Theme.px(92) - foot.height)
                    contentHeight: sheet.implicitHeight
                    clip: true
                    interactive: contentHeight > height
                    Item {
                        id: sheet
                        // closing, the groups and their rows go with the sheet as a whole, as Settings' page does:
                        // a Reverse of their own that never leaves (components/Typer and Arrive take the nearest)
                        readonly property Reverse reverse: Reverse {}
                        width: body.width
                        implicitHeight: Math.max(Theme.px(80), cols.implicitHeight + Theme.px(56))
                        // typed too: a changed filter backspaces to what the two share and types the rest
                        Typed {
                            visible: !win.shown.length
                            x: Theme.px(36); y: Theme.px(28)
                            text: emptyTyper.typed
                            font: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(18), italic: true })
                            color: Theme.ink2
                            Typer { id: emptyTyper; target: win.shown.length ? "" : "No shortcut for “" + input.text.trim() + "”."; step: 24 }
                        }
                        Row {
                            id: cols
                            x: Theme.px(36); y: Theme.px(28)
                            spacing: Theme.px(48)
                            readonly property real colW: (sheet.width - Theme.px(72) - spacing * (win.columns - 1)) / win.columns
                            Repeater {
                                model: win.cols
                                Column {
                                    id: column
                                    required property var modelData
                                    required property int index
                                    width: cols.colW
                                    spacing: Theme.px(26)
                                    Repeater {
                                        model: column.modelData
                                        Column {
                                            id: group
                                            required property var modelData
                                            required property int index
                                            width: column.width
                                            // on open the groups start one after another in reading order (across, then
                                            // down): the name types, the rows come in under it. A filtered sheet is at once
                                            property bool started: false
                                            Component.onCompleted: { if (panel.settled) { started = true; nameTyper.finish(); } else arrive.start(); }
                                            SequentialAnimation {
                                                id: arrive
                                                PauseAnimation { duration: Math.round((140 + (group.index * win.columns + column.index) * 36) * Theme._m) }
                                                ScriptAction { script: group.started = true }
                                            }
                                            Item {
                                                width: parent.width; height: Theme.px(26)
                                                Typed {
                                                    id: groupName
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: nameTyper.typed
                                                    // Label's face
                                                    font: Qt.font({ family: Theme.fUi, pixelSize: Theme.tLabel, weight: Font.Medium,
                                                                    capitalization: Font.AllUppercase, letterSpacing: Theme.tLabel * Theme.trackLabel })
                                                    color: Theme.ink3
                                                    renderType: Text.NativeRendering
                                                    Typer { id: nameTyper; target: group.started ? group.modelData.group : ""; step: 26 }
                                                    TextMetrics { id: nameWhole; font: groupName.font; text: group.modelData.group }
                                                }
                                                // the rule waits where the whole name ends
                                                Rectangle { x: nameWhole.advanceWidth + Theme.px(12); anchors.verticalCenter: parent.verticalCenter
                                                            width: parent.width - x; height: 1; color: Theme.ink5
                                                            opacity: group.started ? 1 : 0
                                                            Behavior on opacity { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } } }
                                            }
                                            Repeater {
                                                model: group.modelData.rows
                                                Item {
                                                    id: line
                                                    required property var modelData
                                                    required property int index
                                                    width: group.width; height: Theme.px(32)
                                                    // line by line once the group starts (and back the same way on close)
                                                    Arrive { id: arrive; on: !panel.settled; auto: false; delay: 90 + line.index * 34 }
                                                    Connections { target: group; function onStartedChanged() { if (group.started) arrive.go(); } }
                                                    Text {
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        width: parent.width - keys.width - Theme.px(12)
                                                        elide: Text.ElideRight
                                                        text: line.modelData.title
                                                        color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(13.5)
                                                    }
                                                    Row {
                                                        id: keys
                                                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                                        spacing: Theme.px(6)
                                                        Repeater {
                                                            model: line.modelData.keys       // alternatives, "or"
                                                            Row {
                                                                id: combo
                                                                required property var modelData
                                                                required property int index
                                                                spacing: Theme.px(4)
                                                                Text {      // between alternatives
                                                                    visible: combo.index > 0
                                                                    anchors.verticalCenter: parent.verticalCenter
                                                                    rightPadding: Theme.px(6)
                                                                    text: "/"; color: Theme.ink4
                                                                    font.family: Theme.fUi; font.pixelSize: Theme.px(13)
                                                                }
                                                                Repeater {
                                                                    model: combo.modelData
                                                                    Key { required property string modelData; text: modelData }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                // foot: the rule that makes the rest guessable, and where they are changed
                Item {
                    id: foot
                    width: parent.width; height: Theme.px(52)
                    Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
                    Text {
                        x: Theme.px(36); anchors.verticalCenter: parent.verticalCenter
                        text: "A letter opens what starts with it · with Shift, the window goes where the focus would"
                              + (Ui.modKey === "Alt" ? " · Mod is Alt while niri runs in a window" : "")
                        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
                    }
                    Text {
                        id: change
                        anchors { right: parent.right; rightMargin: Theme.px(36); verticalCenter: parent.verticalCenter }
                        text: "Change them in Settings  →"
                        color: changeHit.containsMouse ? Theme.ink : Theme.ink2
                        Behavior on color { ColorAnimation { duration: Theme.mFast } }
                        font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
                        MouseArea { id: changeHit; anchors.fill: parent; anchors.margins: -Theme.px(8); hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor; onClicked: Ui.showSettings("shortcuts") }
                    }
                }
            }
        }
    }
}
