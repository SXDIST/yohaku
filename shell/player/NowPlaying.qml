import QtQuick
import Quickshell.Services.Mpris
import qs
import qs.components
import qs.services

// Left column of the player. Lyrics mode: a 336 px cover in dots over the track. Equalizer mode
// (`mix` = 1): the cover steps back to 120 px with the title beside it, and the controls move up.
Item {
    id: root
    // 0 = the lyrics layout … 1 = the equalizer layout. The player runs this one number and everything here
    // follows it, so nothing is laid out twice: each layout keeps its own text, and the two cross over.
    property real mix: 0
    readonly property var p: Media.active
    readonly property int pad: Theme.px(32)
    readonly property int big: Theme.px(336)
    readonly property int small: Theme.px(120)
    function lerp(a, b) { return a + (b - a) * mix; }
    function clamp(v) { return Math.max(0, Math.min(1, v)); }

    component Ease: NumberAnimation { duration: Theme.mSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph }

    Cover {
        id: cover
        x: root.pad; y: Theme.px(28)
        width: root.lerp(root.big, root.small); height: width
        source: Media.artUrl
        texels: Math.floor((root.big + gap) / (dotSize + gap))   // one texel per dot at full size
        Text {
            anchors.centerIn: parent
            visible: !Media.has
            text: "余白"; color: Theme.ink4; font.family: Theme.fCjk; font.pixelSize: parent.width * 0.2
        }
    }

    // the track types itself as the OSD's words do: the title, then the artist, then the album; the next
    // track backspaces each to what the two share and types the rest
    Typer { id: titleTyper; target: Media.has ? Media.title : "Nothing playing"; step: 40 }
    Typer { id: artistTyper; target: Media.artist; step: 26; on: titleTyper.typed === titleTyper.target }
    Typer { id: albumTyper; target: Media.album; step: 22; on: artistTyper.typed === artistTyper.target }

    // the track in one layout. A title that fits on its line types in Typed (each character fades in, a caret
    // after it); a longer one, or the compact one (two lines), types into a Text that can elide.
    component Meta: Column {
        id: m
        property bool compact: false
        property string full: ""          // the whole title, to know whether it fits
        property string title: ""
        property string artist: ""
        property string album: ""
        property bool typing: false
        transformOrigin: Item.TopLeft
        // never `visible: false`: a hidden Column lays its (then hidden) lines out to 0, and the controls under
        // the wide layout are placed from its height. At opacity 0 it costs nothing to draw anyway.
        TextMetrics { id: all; font: tt.font; text: m.full }
        Typed {
            visible: !tt.visible
            text: m.title
            color: tt.color
            font: tt.font
            Rectangle {
                x: parent.advance + Theme.px(5); anchors.verticalCenter: parent.verticalCenter
                width: 1; height: Math.round(tt.font.pixelSize * 0.8); color: parent.color
                opacity: m.typing ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } }
            }
        }
        Text {
            id: tt
            visible: m.compact || all.advanceWidth > m.width
            width: parent.width
            text: m.title
            elide: Text.ElideRight; maximumLineCount: m.compact ? 2 : 1; wrapMode: m.compact ? Text.Wrap : Text.NoWrap
            color: Media.has ? Theme.ink : Theme.ink3
            font.family: Theme.fDisplay; font.weight: Font.Light; font.italic: !Media.has
            font.pixelSize: m.compact ? Theme.px(26) : Theme.px(34)
            lineHeight: 1.05
        }
        Text { topPadding: Theme.px(6); width: parent.width; elide: Text.ElideRight; visible: Media.artist !== ""; text: m.artist; color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(15) }
        Text { topPadding: Theme.px(3); width: parent.width; elide: Text.ElideRight; visible: Media.album !== ""; text: m.album; color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5) }
    }
    // both ride the same path and the same apparent size (the title's 34 → 26 px), one fading out, one in
    readonly property real metaX: lerp(pad, pad + small + Theme.px(20))
    readonly property real metaY: lerp(Theme.px(28) + big + Theme.px(24), Theme.px(28))
    readonly property real metaScale: lerp(1, 26 / 34)
    Meta {
        id: wide
        x: root.metaX; y: root.metaY; width: root.width - root.pad * 2
        scale: root.metaScale
        opacity: root.clamp(1 - root.mix / 0.55)
        full: titleTyper.target; title: titleTyper.typed; artist: artistTyper.typed; album: albumTyper.typed; typing: titleTyper.running
    }
    Meta {
        compact: true
        x: root.metaX; y: root.metaY; width: root.width - root.pad * 2 - root.small - Theme.px(20)
        scale: root.metaScale * 34 / 26
        opacity: root.clamp((root.mix - 0.45) / 0.55)
        full: titleTyper.target; title: titleTyper.typed; artist: artistTyper.typed; album: albumTyper.typed; typing: titleTyper.running
    }

    // where the controls sit in the lyrics layout: under the track (eased when a track brings more or fewer
    // lines), and what that layout needs in all; the player sizes its body from fullHeight
    property real controlsY: Theme.px(28) + big + Theme.px(24) + wide.height + Theme.px(22)
    Behavior on controlsY { Ease {} }
    readonly property real fullHeight: controlsY + controls.height + Theme.px(26)

    // progress and controls: under the track in the lyrics layout, under the cover in the equalizer one
    Column {
        id: controls
        x: root.pad; width: root.width - root.pad * 2
        y: root.lerp(root.controlsY, Theme.px(28) + root.small + Theme.px(22))
        spacing: Theme.px(20)
        Row {
            width: parent.width; spacing: Theme.px(12)
            Text { anchors.verticalCenter: bar.verticalCenter; text: Media.fmt(Media.position); color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11.5) }
            Slider {
                id: bar
                width: parent.width - Theme.px(12) * 2 - Theme.px(36) * 2
                value: Media.length > 0 ? Media.position / Media.length : 0
                enabled: Media.has
                onReleased: v => Media.seek(v * Media.length)
            }
            Text { anchors.verticalCenter: bar.verticalCenter; text: Media.fmt(Media.length); color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11.5) }
        }
        Item {
            width: parent.width; height: Theme.px(40)
            opacity: Media.has ? 1 : 0.4
            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                name: "shuffle"; size: 18
                visible: !!root.p && root.p.shuffleSupported
                color: root.p && root.p.shuffle ? Theme.ink : Theme.ink3
                onClicked: root.p.shuffle = !root.p.shuffle
            }
            IconButton { x: parent.width * 0.25 - width / 2; anchors.verticalCenter: parent.verticalCenter; name: "skip-back"; size: 18; onClicked: Media.previous() }
            Rectangle {
                anchors.centerIn: parent
                width: Theme.px(48); height: Theme.px(40)
                color: ppHit.containsMouse ? Theme.ink : "transparent"
                border.width: 1; border.color: ppHit.containsMouse ? Theme.ink : Theme.ink3
                Behavior on color { ColorAnimation { duration: Theme.mFast } }
                Icon { anchors.centerIn: parent; name: Media.playing ? "pause" : "play"; size: 18; color: ppHit.containsMouse ? Theme.base : Theme.ink }
                MouseArea { id: ppHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Media.toggle() }
            }
            IconButton { x: parent.width * 0.75 - width / 2; anchors.verticalCenter: parent.verticalCenter; name: "skip-forward"; size: 18; onClicked: Media.next() }
            IconButton {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                name: "repeat"; size: 18
                visible: !!root.p && root.p.loopSupported
                color: root.p && root.p.loopState !== MprisLoopState.None ? Theme.ink : Theme.ink3
                onClicked: root.p.loopState = root.p.loopState === MprisLoopState.None ? MprisLoopState.Playlist
                                          : root.p.loopState === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
                Text { visible: root.p && root.p.loopState === MprisLoopState.Track; anchors { left: parent.right; top: parent.top; leftMargin: 1 } text: "1"; color: Theme.ink; font.family: Theme.fMono; font.pixelSize: Theme.px(9) }
            }
        }
    }
}
