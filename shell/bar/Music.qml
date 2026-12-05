pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import qs.services

// Now playing in the bar, left of the clock, only while there is a track: a small or wide visualizer,
// then the title and artist or the current lyric line. Click opens the player; right-click chooses what
// the bar shows (MusicMenu). Text and visualizer follow Prefs.
Item {
    id: root
    property bool open: false
    property real squeeze: 1                // Settings' preview: narrower text, the bar's look in less room
    property real room: Infinity            // the widest it may be (BarBody: what the clock and the right leave)
    property bool hidden: false             // a fullscreen window covers the bar: the lyric line waits
    signal clicked()
    signal menu()

    readonly property bool showViz: Prefs.barViz !== "off"
    // short of room the wide visualizer turns narrow, then the artist goes, then the title is cut shorter
    readonly property bool wide: Prefs.barViz === "wide" && room >= Theme.px(300)
    readonly property bool lyrics: Prefs.barText === "lyrics" && Lyrics.synced
    readonly property bool showText: Prefs.barText !== "none" && textRoom >= Theme.px(64)
    readonly property real textRoom: room - (showViz ? viz.implicitWidth + row.spacing : 0)

    implicitWidth: row.implicitWidth
    implicitHeight: Theme.barH

    // lyrics need the position; ask for it only while they are shown
    readonly property bool needsPos: lyrics && Media.playing && !hidden
    onNeedsPosChanged: needsPos ? Media.watch() : Media.unwatch()
    Component.onDestruction: if (needsPos) Media.unwatch()
    onHiddenChanged: { if (hidden) beat.stop(); else { pos = Media.now(); schedule(); } }
    // the bar wakes only when something changes: at each poll, and at the moment the next word is due
    property real pos: Media.position
    readonly property int cur: lyrics ? Lyrics.indexAt(pos + 0.1) : -1
    readonly property var line: cur >= 0 ? Lyrics.lines[cur] : null
    readonly property var words: line && line.words.length ? line.words : [{ t: line ? line.t : 0, text: "♪" }]
    readonly property int shown: {               // words sung so far, at least the first
        let n = 0;
        while (n < words.length && words[n].t <= pos + 0.05) n++;
        return Math.max(1, n);
    }
    Connections {
        target: Media
        enabled: root.lyrics
        function onPositionChanged() { root.pos = Media.now(); root.schedule(); }
        function onPlayingChanged() { root.pos = Media.now(); root.schedule(); }
    }
    function schedule() {
        beat.stop();
        if (!lyrics || !Media.playing || hidden) return;
        let next = Infinity;
        for (const w of words) if (w.t > pos + 0.05) { next = w.t; break; }
        if (cur + 1 < Lyrics.lines.length) next = Math.min(next, Lyrics.lines[cur + 1].t);
        if (next === Infinity) return;
        beat.interval = Math.max(16, (next - pos) * 1000 + 10);
        beat.start();
    }
    Timer { id: beat; onTriggered: { root.pos = Media.now(); root.schedule(); } }

    MouseArea {
        anchors.fill: parent; anchors.margins: -Theme.s2
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: ev => ev.button === Qt.RightButton ? root.menu() : root.clicked()
    }
    Rectangle {
        anchors.bottom: parent.bottom; x: -Theme.s2
        width: parent.width + Theme.s2 * 2; height: 1; color: Theme.ink
        opacity: root.open ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.mBase } }
    }

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.px(10)
        Spectrum {
            id: viz
            visible: root.showViz
            anchors.verticalCenter: parent.verticalCenter
            cols: root.wide ? 40 : 5; rows: root.wide ? 6 : 4
            dotSize: 2; gap: 1
            off: root.wide ? 0.08 : 0.055
            values: Media.playing ? Cava.values.map(v => Math.min(1, v * (root.wide ? 1.4 : 1.2))) : []
        }
        // title · artist, in the lyric line's face: display italic marks the song, whichever is shown
        Row {
            visible: root.showText && !root.lyrics
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.px(8)
            Text {
                width: Math.min(implicitWidth, Theme.px(280) * root.squeeze, root.textRoom - (artist.visible ? artist.width + parent.spacing : 0))
                elide: Text.ElideRight
                text: Media.title; color: root.open ? Theme.ink : Theme.ink2
                font: lineA.font
            }
            Text {
                id: artist
                visible: Media.artist !== "" && root.textRoom >= Theme.px(320)
                width: Math.min(implicitWidth, Theme.px(160) * root.squeeze, root.textRoom * 0.4); elide: Text.ElideRight
                text: Media.artist; color: Theme.ink3
                font: lineA.font
            }
        }
        // the lyric line: words appear as they are sung (rising into place); the box is as wide as the whole
        // line (up to a cap, then the end fades and the line slides along with the singing); lines cross-fade
        Item {
            id: lyric
            visible: root.showText && root.lyrics
            anchors.verticalCenter: parent.verticalCenter
            readonly property real cap: Math.min(Theme.px(360) * root.squeeze, root.textRoom)
            width: Math.min(cap, Math.ceil(full.implicitWidth)); height: Theme.barH
            Behavior on width { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } }
            clip: true
            // a long line's end fades out (a shader on this item's layer, so the bar's grain shows through)
            layer.enabled: full.implicitWidth > cap
            layer.effect: ShaderEffect {
                property real from: 0.88
                fragmentShader: Qt.resolvedUrl("../shaders/fade.frag.qsb")
            }
            Text { id: full; visible: false; text: root.words.map(w => w.text).join(" "); font: lineA.font }
            Text {   // the face of the line (and the source of its font)
                id: lineA
                visible: false
                font.family: Theme.fDisplay; font.italic: true; font.weight: Font.Light; font.pixelSize: Theme.px(15)
            }
            TextMetrics { id: space; font: lineA.font; text: " " }
            Row {
                id: sung
                anchors.verticalCenter: parent.verticalCenter
                spacing: space.advanceWidth
                // past the cap: slide along to keep the newest word in view (a new line starts at 0, no slide)
                property bool jump: false
                function follow() {
                    const last = rep.count >= root.shown ? rep.itemAt(root.shown - 1) : null;
                    const to = last ? Math.min(0, lyric.cap * 0.86 - (last.x + last.width)) : 0;
                    if (jump) { slide.stop(); x = to; jump = false; }
                    else if (to !== x) { slide.to = to; slide.restart(); }
                }
                NumberAnimation { id: slide; target: sung; property: "x"; duration: Theme.mSlow; easing.type: Easing.OutCubic }
                Repeater {
                    id: rep
                    model: root.words
                    Text {
                        id: w
                        required property var modelData
                        required property int index
                        readonly property bool on: index === 0 || modelData.t <= root.pos + 0.05   // its own time: no flash on a new line
                        text: modelData.text
                        color: Theme.ink
                        font: lineA.font
                        opacity: on ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                        transform: Translate {
                            y: w.on ? 0 : Theme.px(5)
                            Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }
            Text {   // the line before, fading out where it was
                id: lineB
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.ink
                font: lineA.font
                opacity: 0
                transform: Translate { id: liftB }
            }
            // a new line: the old one moves to B and fades, the new one starts empty and fills as it is sung
            Connections {
                target: root
                property string was: ""
                function onLineChanged() {
                    lineB.text = was;
                    was = root.words.map(w => w.text).join(" ");
                    lineB.x = sung.x;
                    lineB.opacity = 1;
                    fade.restart();
                    sung.jump = true;
                    Qt.callLater(sung.follow);
                }
                function onShownChanged() { Qt.callLater(sung.follow); }
            }
            // the old line fades out rising a little, out of the new one's way
            ParallelAnimation {
                id: fade
                NumberAnimation { target: lineB; property: "opacity"; to: 0; duration: Theme.mBase; easing.type: Easing.OutCubic }
                NumberAnimation { target: liftB; property: "y"; from: 0; to: -Theme.px(6); duration: Theme.mBase; easing.type: Easing.OutCubic }
            }
        }
    }
}
