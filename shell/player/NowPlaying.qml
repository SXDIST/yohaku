import QtQuick
import Quickshell.Services.Mpris
import qs
import qs.components
import qs.services

// Left column of the player. Lyrics mode: a 336 px cover in dots over the track. Equalizer mode
// (`compact`): the cover steps back to 120 px with the title beside it, and the controls move up.
Item {
    id: root
    property bool compact: false
    readonly property var p: Media.active
    readonly property int pad: Theme.px(32)
    readonly property int coverSize: compact ? Theme.px(120) : Theme.px(336)

    component Ease: NumberAnimation { duration: Theme.mSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph }

    Cover {
        id: cover
        x: root.pad; y: Theme.px(28)
        width: root.coverSize; height: width
        Behavior on width { Ease {} }
        source: Media.artUrl
        texels: Math.floor((Theme.px(336) + gap) / (dotSize + gap))   // one texel per dot at full size
        Text {
            anchors.centerIn: parent
            visible: !Media.has
            text: "余白"; color: Theme.ink4; font.family: Theme.fCjk; font.pixelSize: parent.width * 0.2
        }
    }

    Column {
        id: meta
        x: root.compact ? cover.x + Theme.px(120 + 20) : root.pad
        y: root.compact ? Theme.px(28) : cover.y + Theme.px(336 + 24)
        width: root.width - x - root.pad
        Behavior on x { Ease {} }
        Behavior on y { Ease {} }
        // the track types itself as the OSD's words do: the title, then the artist, then the album; the next
        // track backspaces each to what the two share and types the rest. A title that fits on its line types
        // in Typed (each character fades in, a caret after it); a longer one types into a Text that can elide.
        Typer { id: titleTyper; target: Media.has ? Media.title : "Nothing playing"; step: 40 }
        Typer { id: artistTyper; target: Media.artist; step: 26; on: titleTyper.typed === titleTyper.target }
        Typer { id: albumTyper; target: Media.album; step: 22; on: artistTyper.typed === artistTyper.target }
        TextMetrics { id: titleAll; font: title.font; text: titleTyper.target }
        Typed {
            id: titleTyped
            visible: !title.visible
            text: titleTyper.typed
            color: title.color
            font: title.font
            Rectangle {
                x: parent.advance + Theme.px(5); anchors.verticalCenter: parent.verticalCenter
                width: 1; height: Math.round(title.font.pixelSize * 0.8); color: parent.color
                opacity: titleTyper.running ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } }
            }
        }
        Text {
            id: title
            visible: root.compact || titleAll.advanceWidth > meta.width
            width: parent.width
            text: titleTyper.typed
            elide: Text.ElideRight; maximumLineCount: root.compact ? 2 : 1; wrapMode: root.compact ? Text.Wrap : Text.NoWrap
            color: Media.has ? Theme.ink : Theme.ink3
            font.family: Theme.fDisplay; font.weight: Font.Light; font.italic: !Media.has
            font.pixelSize: root.compact ? Theme.px(26) : Theme.px(34)
            Behavior on font.pixelSize { Ease {} }
            lineHeight: 1.05
        }
        Text { topPadding: Theme.px(6); width: parent.width; elide: Text.ElideRight; visible: Media.artist !== ""; text: artistTyper.typed; color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(15) }
        Text { topPadding: Theme.px(3); width: parent.width; elide: Text.ElideRight; visible: Media.album !== ""; text: albumTyper.typed; color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5) }
    }

    // what the column needs: the player sizes its body from this
    implicitHeight: controls.y + controls.height + Theme.px(26)

    // progress and controls: under the cover in compact mode, under the track otherwise
    Column {
        id: controls
        x: root.pad; width: root.width - root.pad * 2
        y: root.compact ? cover.y + Theme.px(120 + 22) : meta.y + meta.height + Theme.px(22)
        Behavior on y { Ease {} }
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
