pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.components
import qs.services
import qs.settings

// The wallpaper chooser (Super+W): the pictures of a folder as dot thumbnails on the left, the chosen one on the
// right as it will be on the desktop. The tabs are the style (dots, letters, the photo as it is); placement, ink
// and negative are under the preview. Nothing changes until Enter: then the picture and its style are one step
// of Settings' undo, the chooser closes and the new wallpaper is made (services/Wall) and fades in.
// The preview first shows the thumbnail in dots at once, then what scripts/yohaku-wall really makes of it,
// small (kept in ~/.cache/yohaku/walls, so going back to a picture is instant). Exists only while open.
//
//   ↵ set · ←→↑↓ move · ⇥ / ⇧⇥ style · Home End · Esc close
Lazy {
    id: lazy
    exitMs: Math.round(700 * Theme._m) + Theme.mSlow     // the close plays the open backwards (components/Reverse)
    want: Ui.open === "walls"

    PanelWindow {
        id: win
        screen: Ui.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        visible: !Ui.picking                // the folder dialog is not under it
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "yohaku-walls"
        WlrLayershell.keyboardFocus: panel.leaving ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
        // niri's shortcuts come here while it is open (NiriConf.held): Super+Q closes this, not the window under it
        ShortcutInhibitor { window: win; enabled: !panel.leaving }
        mask: panel.leaving ? passThrough : null
        property Region passThrough: Region {}

        // ── the draft: what Enter sets ──────────────────────────────────
        readonly property var styles: [["dots", "Dots"], ["ascii", "Letters"], ["photo", "Photo"]]
        property string mode: Prefs.wallMode
        property string place: Prefs.wallPlace
        property real ink: Prefs.wallInk
        property string invert: Prefs.wallInvert
        readonly property int tab: Math.max(0, styles.findIndex(s => s[0] === mode))
        readonly property bool photo: mode === "photo"

        // the bundled one first, then the folder's, newest first
        readonly property var bundled: ({ path: "", name: "Yohaku", thumb: "", w: 1280, h: 720, bytes: 0, mtime: 0 })
        readonly property var pics: [bundled].concat(Wall.scanned === Wall.folder ? Wall.pictures : [])
        property int sel: -1
        readonly property var pic: sel >= 0 && sel < pics.length ? pics[sel] : null
        // where the selection starts: on the wallpaper of the desktop, once the list has it
        property bool placed: false
        onPicsChanged: Qt.callLater(placeSel)
        function placeSel() {
            if (!placed) {
                const i = pics.findIndex(p => p.path === Prefs.wallSource);
                if (i >= 0 && (i > 0 || !Prefs.wallSource)) { sel = i; placed = true; Qt.callLater(() => grid.reveal(true)); return; }
                if (!Wall.scanning && Wall.scanned === Wall.folder) placed = true;
            }
            if (sel < 0 || sel >= pics.length) sel = 0;
        }
        Component.onCompleted: { Wall.scan(); placeSel(); }

        property bool settled: false                // tiles made after the opening animation do not arrive
        Timer { interval: 500; running: true; onTriggered: win.settled = true }

        function move(d) {
            const n = pics.length;
            if (!n) return;
            sel = Math.max(0, Math.min(n - 1, sel + d));
            grid.reveal(false);
        }
        function cycle(d) { mode = styles[(tab + d + styles.length) % styles.length][0]; }
        function apply() {
            const p = pic;
            if (!p) return;
            Edits.setMany({ wallSource: p.path, wallMode: mode, wallPlace: place, wallInk: ink, wallInvert: invert }, "Wallpaper");
            if (!p.path) Prefs.wallFile = "";       // the bundled one: nothing to make
            Ui.close();
        }
        readonly property bool isNow: !!pic && pic.path === Prefs.wallSource
            && (!pic.path || (mode === Prefs.wallMode && (photo || (place === Prefs.wallPlace && ink === Prefs.wallInk && invert === Prefs.wallInvert))))

        // ── the preview: what yohaku-wall makes of it, at half the screen ─
        property string wantFile: ""
        property string shownFile: ""
        Timer {
            id: ask
            interval: 160
            onTriggered: {
                const p = win.pic;
                if (!p || !p.path || win.photo) { win.wantFile = ""; return; }
                const w = Math.round(Wall.target.width / 2), h = Math.round(Wall.target.height / 2);
                win.wantFile = Wall.preview(p.path, win.mode, win.place, win.ink, win.invert, w, h);
            }
        }
        function want() { shownFile = ""; wantFile = ""; ask.restart(); }
        onPicChanged: want()
        onModeChanged: want()
        onPlaceChanged: want()
        onInvertChanged: want()
        onInkChanged: { wantFile = ""; ask.restart(); }     // dragging: the last preview stays until the new one is made
        Connections {
            target: Wall
            function onPreviewed(file, ok) { if (ok && file === win.wantFile) win.shownFile = file; }
        }

        // ── look ────────────────────────────────────────────────────────
        // from Settings or the shortcuts, or to them, the sheets hand over: the scrim stays, the frame turns into the other's
        SheetSwap {
            id: swap
            name: "walls"
            open: lazy.shown
            rest: Qt.rect(Math.round((win.width - Theme.px(1280)) / 2), Math.round((win.height - col.implicitHeight) / 2), Theme.px(1280), col.implicitHeight)
        }
        // the scrim is walls/Dim, one for both sheets: this one asks for it while it shows (and while the other
        // takes its place); a click beside the sheet closes it
        readonly property bool dimOn: !panel.gone || swap.handing || swap.held
        onDimOnChanged: Ui.dim("walls", dimOn)
        Component.onDestruction: if (typeof Ui !== "undefined") Ui.dim("walls", false)
        MouseArea { anchors.fill: parent; onClicked: Ui.close() }

        Panel {
            id: panel
            leaving: !lazy.shown
            color: swap.handing ? "transparent" : Theme.base
            clip: swap.handing
            border.color: Qt.rgba(Theme.ink4.r, Theme.ink4.g, Theme.ink4.b, Theme.ink4.a * swap.edge)
            ticks: swap.edge
            grain: 0.06 * swap.content          // its grain comes with its content, as in Settings
            width: swap.at.width
            height: swap.at.height
            x: swap.at.x
            y: swap.at.y + (panel.gone && !swap.held && !swap.handing ? Theme.px(10) : 0)
            opacity: swap.handing ? 1 : swap.covered ? 0 : swap.held || !panel.gone ? 1 : 0
            Behavior on y { enabled: !swap.handing; NumberAnimation { duration: Theme.mSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: panel.out ? Theme.easeOut : Theme.easeEmph } }
            // covered by the other sheet's whole ground: gone at once, unseen
            Behavior on opacity { enabled: !swap.covered; NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
            SheetDots { swap: swap }
            MouseArea { anchors.fill: parent }   // clicks on the panel don't reach the scrim

            focus: true
            Keys.onPressed: ev => {
                if (NiriConf.held(ev, () => Ui.close())) { ev.accepted = true; return; }
                const k = ev.key;
                if (k === Qt.Key_Escape) Ui.close();
                else if (k === Qt.Key_Return || k === Qt.Key_Enter) win.apply();
                else if (k === Qt.Key_Backtab || (k === Qt.Key_Tab && ev.modifiers & Qt.ShiftModifier)) win.cycle(-1);
                else if (k === Qt.Key_Tab) win.cycle(1);
                else if (k === Qt.Key_Right || k === Qt.Key_L) win.move(1);
                else if (k === Qt.Key_Left || k === Qt.Key_H) win.move(-1);
                else if (k === Qt.Key_Down || k === Qt.Key_J) win.move(grid.cols);
                else if (k === Qt.Key_Up || k === Qt.Key_K) win.move(-grid.cols);
                else if (k === Qt.Key_PageDown) win.move(grid.cols * grid.rowsShown);
                else if (k === Qt.Key_PageUp) win.move(-grid.cols * grid.rowsShown);
                else if (k === Qt.Key_Home) win.move(-win.pics.length);
                else if (k === Qt.Key_End) win.move(win.pics.length);
                else return;
                ev.accepted = true;
            }

            Column {
                id: col
                // its own width while the frame grows or shrinks around it (SheetSwap), centred in it
                width: Theme.px(1280)
                x: Math.round((parent.width - width) / 2)
                opacity: swap.content
                y: Math.round((parent.height - implicitHeight) / 2)

                // ── tabs: the style ─────────────────────────────────────
                Item {
                    width: parent.width; height: Theme.px(48)
                    Row {
                        id: tabs
                        x: Theme.px(28); height: parent.height
                        spacing: Theme.px(26)
                        Repeater {
                            model: win.styles
                            TypeOn {
                                required property var modelData
                                required property int index
                                anchors.verticalCenter: parent.verticalCenter
                                label: true; to: modelData[1]; delay: 40 + index * 110; step: 30
                                color: index === win.tab ? Theme.ink : tabHit.containsMouse ? Theme.ink2 : Theme.ink3
                                Behavior on color { ColorAnimation { duration: Theme.mBase } }
                                MouseArea { id: tabHit; anchors.fill: parent; anchors.margins: -10; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor; onClicked: win.mode = parent.modelData[0] }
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
                    // the folder: a click chooses another
                    Row {
                        id: where
                        anchors { right: kanji.left; rightMargin: Theme.px(22); verticalCenter: parent.verticalCenter }
                        spacing: Theme.px(8)
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: "folder"; size: Theme.px(13); color: whereHit.containsMouse ? Theme.ink2 : Theme.ink3 }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Wall.folder.replace(Quickshell.env("HOME"), "~")
                            color: whereHit.containsMouse ? Theme.ink : Theme.ink3
                            Behavior on color { ColorAnimation { duration: Theme.mFast } }
                            font.family: Theme.fMono; font.pixelSize: Theme.tLabel
                            renderType: Text.NativeRendering
                        }
                    }
                    MouseArea { id: whereHit; anchors.fill: where; anchors.margins: -Theme.px(6); hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor; enabled: !folderChooser.running; onClicked: folderChooser.running = true }
                    Text {
                        id: kanji
                        anchors { right: parent.right; rightMargin: Theme.px(28); verticalCenter: parent.verticalCenter }
                        text: "壁"; color: Theme.ink3
                        font.family: Theme.fCjk; font.pixelSize: Theme.px(15)
                    }
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink4 }
                    Process {
                        id: folderChooser
        onRunningChanged: Ui.picking = running
                        command: ["zenity", "--file-selection", "--directory", "--title=The folder of wallpapers", "--filename=" + Wall.folder + "/"]
                        stdout: StdioCollector { onStreamFinished: { const p = text.trim(); if (p) { Edits.set("wallDir", p, "Folder"); win.placed = false; win.sel = 0; Wall.scan(); } } }
                    }
                }

                // ── body: the pictures, and the chosen one ──────────────
                Item {
                    width: parent.width
                    height: Math.max(grid.height, side.implicitHeight)

                    ScrollList {
                        id: grid
                        width: Theme.px(760)
                        readonly property int cols: 4
                        readonly property int rowsShown: 5
                        readonly property int pad: Theme.px(28)
                        readonly property int gap: Theme.px(14)
                        readonly property int cellW: Math.floor((width - 2 * pad - (cols - 1) * gap) / cols)
                        readonly property int cellH: Math.round(cellW * Wall.target.height / Wall.target.width)
                        readonly property int rowH: cellH + gap
                        height: rowsShown * rowH - gap + 2 * Theme.px(24)
                        topMargin: Theme.px(24); bottomMargin: Theme.px(24)
                        clip: true
                        notch: rowH
                        cacheBuffer: rowH * 2
                        model: Math.ceil(win.pics.length / cols)
                        // the chosen row into view, whole rows only: gliding for a step, at once for the first placement
                        function reveal(now) {
                            const r = Math.floor(win.sel / cols), top = r * rowH, bottom = top + cellH;
                            let to = NaN;
                            if (top - topMargin < contentY) to = top - topMargin;
                            else if (bottom + bottomMargin > contentY + height) to = (r - rowsShown + 1) * rowH - topMargin;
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
                                    model: Math.max(0, Math.min(grid.cols, win.pics.length - line.index * grid.cols))
                                    Tile {
                                        required property int index
                                        readonly property int at: line.index * grid.cols + index
                                        width: grid.cellW; height: grid.cellH
                                        pic: win.pics[at] || null
                                        chosen: at === win.sel
                                        now: !!pic && pic.path === Prefs.wallSource
                                        photo: win.photo
                                        onPicked: win.sel = at
                                        onActivated: { win.sel = at; win.apply(); }
                                    }
                                }
                            }
                        }
                    }
                    // rows going out of view fade into the panel at both edges
                    Repeater {
                        model: 2
                        Rectangle {
                            required property int index
                            width: grid.width; height: grid.topMargin
                            y: index === 0 ? 0 : grid.height - height
                            gradient: Gradient {
                                GradientStop { position: 0; color: index === 0 ? Theme.base : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0) }
                                GradientStop { position: 1; color: index === 0 ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0) : Theme.base }
                            }
                        }
                    }
                    // the folder is empty, or it is not there: say so, and what to do
                    Column {
                        visible: win.pics.length <= 1 && !Wall.scanning && Wall.scanned !== ""
                        x: grid.pad; y: grid.topMargin + grid.rowH + Theme.px(8)
                        width: grid.width - 2 * grid.pad
                        spacing: Theme.px(14)
                        Text {
                            width: parent.width; wrapMode: Text.WordWrap
                            text: Wall.scanError ? Wall.scanError + "." : "No pictures in " + Wall.folder.replace(Quickshell.env("HOME"), "~") + "."
                            color: Theme.ink2; font.family: Theme.fDisplay; font.pixelSize: Theme.px(18); font.italic: true
                        }
                        TextButton { text: "Choose a folder"; onClicked: folderChooser.running = true }
                    }
                    Rectangle { x: grid.width; width: 1; height: parent.height; color: Theme.ink4 }

                    // ── the chosen one ──────────────────────────────────
                    Column {
                        id: side
                        x: grid.width + 1 + Theme.px(32)
                        width: parent.width - x - Theme.px(32)
                        topPadding: Theme.px(24); bottomPadding: Theme.px(24)

                        Item {
                            id: frame
                            width: parent.width; height: Math.round(width * Wall.target.height / Wall.target.width)
                            Rectangle { anchors.fill: parent; color: Theme.bg }
                            // at once: the thumbnail in dots (Bayer dissolve from the one before)
                            Cover {
                                anchors.fill: parent
                                source: !win.pic ? "" : win.pic.thumb ? "file://" + win.pic.thumb : win.pic.path === "" ? Qt.resolvedUrl("../assets/wall.png") : ""
                                texels: 320
                                duration: 420
                                opacity: win.photo || exact.on ? 0 : 1
                                Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
                            }
                            // then what it will really be: yohaku-wall's own, small; the bundled one as it is
                            Image {
                                id: exact
                                readonly property bool on: status === Image.Ready && source != ""
                                anchors.fill: parent
                                source: win.photo ? "" : win.pic && !win.pic.path ? Qt.resolvedUrl("../assets/wall.png")
                                      : win.shownFile ? "file://" + win.shownFile : ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true; cache: false
                                // shrunk ~2.8x: mipmaps average the dots as the eye does (Settings → Wallpaper's preview)
                                smooth: true; mipmap: true
                                opacity: on ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
                            }
                            // Photo: the picture itself
                            Image {
                                anchors.fill: parent
                                source: win.photo && win.pic ? (win.pic.path ? "file://" + win.pic.path : Qt.resolvedUrl("../assets/wall.png")) : ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true; cache: false; smooth: true
                                sourceSize: Qt.size(frame.width * 2, frame.height * 2)
                                opacity: status === Image.Ready ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
                            }
                            Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: Theme.ink4 }
                            Ticks { color: Theme.ink3 }
                            // being made: a running hairline along the bottom, after 300 ms (no spinners)
                            Item {
                                id: busy
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
                                height: 1; clip: true
                                readonly property bool want: !win.photo && !!win.pic && !!win.pic.path && win.shownFile === ""
                                property bool on: false
                                onWantChanged: { if (want) late.restart(); else { late.stop(); on = false; } }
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
                        // the name types itself behind a caret: from one picture to the next it backspaces to what
                        // the two share and types the rest (room for the caret past the last letter)
                        TypeOn {
                            width: Math.min(implicitWidth + Theme.px(10), parent.width); clip: true
                            to: win.pic ? (win.pic.path ? win.pic.name.replace(/\.[^.]+$/, "") : "Yohaku") : ""
                            step: 30; delay: 120; caret: true
                            color: Theme.ink
                            font: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(26), weight: Font.Light })
                        }
                        Item { width: 1; height: Theme.px(8) }
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            text: {
                                const p = win.pic;
                                if (!p) return "";
                                if (!p.path) return "the bundled one · drawn already";
                                const kb = p.bytes / 1024, ext = (p.name.split(".").pop() || "").toUpperCase();
                                return (p.w && p.h ? p.w + " × " + p.h + " · " : "") + ext + " · "
                                    + (kb >= 1024 ? (kb / 1024).toFixed(1) + " MB" : Math.round(kb) + " KB");
                            }
                            color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11.5)
                            renderType: Text.NativeRendering
                        }
                        Item { width: 1; height: Theme.px(10) }
                        Row {
                            spacing: Theme.px(8); height: Theme.px(16)
                            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Theme.px(5); height: width
                                color: win.isNow ? Theme.ink : "transparent"; border.width: 1; border.color: win.isNow ? Theme.ink : Theme.ink3 }
                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                text: win.isNow ? "On the desktop now" : "Enter sets it"
                                color: win.isNow ? Theme.ink2 : Theme.ink3
                            }
                        }

                        Item { width: 1; height: Theme.px(26) }
                        Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
                        Item { width: 1; height: Theme.px(18) }

                        // how it is drawn (Settings → Wallpaper → Style, as a draft)
                        Column {
                            width: parent.width
                            spacing: Theme.px(16)
                            opacity: win.photo || (win.pic && !win.pic.path) ? 0.35 : 1
                            enabled: opacity === 1
                            Behavior on opacity { NumberAnimation { duration: Theme.mBase } }
                            Item {
                                width: parent.width; height: Theme.px(24)
                                Label { anchors.verticalCenter: parent.verticalCenter; text: "Placement" }
                                Seg {
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                    options: [{ value: "right", text: "Right" }, { value: "left", text: "Left" }, { value: "fill", text: "Fill" }, { value: "fit", text: "Fit" }]
                                    value: win.place
                                    onPicked: v => win.place = v
                                }
                            }
                            Item {
                                width: parent.width; height: Theme.px(24)
                                Label { anchors.verticalCenter: parent.verticalCenter; text: "Negative" }
                                Seg {
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                    options: [{ value: "auto", text: "Auto" }, { value: "on", text: "On" }, { value: "off", text: "Off" }]
                                    value: win.invert
                                    onPicked: v => win.invert = v
                                }
                            }
                            Item {
                                width: parent.width; height: Theme.px(24)
                                Label { id: inkLabel; anchors.verticalCenter: parent.verticalCenter; text: "Ink" }
                                Slider {
                                    id: inkSlider
                                    anchors { right: inkValue.left; rightMargin: Theme.px(14); verticalCenter: parent.verticalCenter }
                                    width: Theme.px(180)
                                    step: 0.02 / 0.8
                                    value: (win.ink - 0.2) / 0.8
                                    function to(v) { return Math.round((0.2 + v * 0.8) * 50) / 50; }
                                    onMoved: v => win.ink = to(v)
                                    onReleased: v => win.ink = to(v)
                                }
                                Text {
                                    id: inkValue
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                    width: Theme.px(34); horizontalAlignment: Text.AlignRight
                                    text: Math.round(win.ink * 100) + "%"
                                    color: Theme.ink2; font.family: Theme.fMono; font.pixelSize: Theme.px(11.5)
                                    renderType: Text.NativeRendering
                                }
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
                            model: [["↵", "Set"], ["⇥", "Style"], ["←→↑↓", "Move"]]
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
                        text: Wall.scanning && win.pics.length > 1 ? "thumbnails…" : String(win.sel + 1).padStart(2, "0") + " / " + String(win.pics.length).padStart(2, "0")
                        color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tLabel
                        renderType: Text.NativeRendering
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
