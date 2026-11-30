pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// The shot (or recording) just taken, a few seconds in the bottom corner (Settings → Screenshots → Thumbnail): a click opens
// the editor, dragging it drops the file into an app, the buttons copy it again, show the folder or throw it
// away. The pointer over it holds it. Exists only while shown; its input region is the card alone.
Lazy {
    id: lazy
    want: Shot.card && !Ui.locked && !Shot.open && !Shot.recording
    exitMs: Theme.mBase

    PanelWindow {
        id: win
        screen: Shot.screen || Ui.screen
        anchors { bottom: !Theme.barBottom; top: Theme.barBottom; right: true }
        margins { bottom: Theme.s5; top: Theme.s5; right: Theme.s5 }
        exclusionMode: ExclusionMode.Normal
        implicitWidth: Theme.px(300) + Theme.px(40)
        implicitHeight: card.height
        color: "transparent"
        mask: Region { item: card }
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "yohaku-shot-card"

        readonly property string url: Shot.last ? "file://" + Shot.last : ""
        // a recording shows its poster; a click plays it in the default player
        readonly property string picUrl: Shot.lastVideo ? (Shot.lastPoster ? "file://" + Shot.lastPoster : "") : url
        function openIt() { if (Shot.lastVideo) { Shot.openFile(Shot.last); Shot.card = false; } else Shot.edit(Shot.last); }
        Timer {
            id: life
            interval: 6000
            running: lazy.shown && !hit.containsMouse && !hit.drag.active
            onTriggered: Shot.card = false
        }
        Connections { target: Shot; function onLastStampChanged() { life.restart(); } }

        Panel {
            id: card
            x: lazy.shown ? Theme.px(40) : Theme.px(40) + Theme.px(28)
            opacity: lazy.shown ? 1 : 0
            Behavior on x { NumberAnimation { duration: lazy.shown ? Theme.mSlow : Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: lazy.shown ? Theme.easeEmph : Theme.easeOut } }
            Behavior on opacity { NumberAnimation { duration: lazy.shown ? Theme.mBase : Theme.mFast; easing.type: Easing.OutCubic } }
            width: Theme.px(300)
            height: pic.height + foot.height + Theme.s2 * 2

            Image {
                id: pic
                x: Theme.s2; y: Theme.s2
                width: parent.width - Theme.s2 * 2
                height: Math.min(Theme.px(200), implicitWidth > 0 ? width * implicitHeight / implicitWidth : Theme.px(160))
                fillMode: Image.PreserveAspectFit
                source: win.picUrl
                sourceSize.width: Theme.px(600)
                asynchronous: true
                cache: false
                Drag.active: hit.drag.active
                Drag.dragType: Drag.Automatic
                Drag.supportedActions: Qt.CopyAction
                Drag.mimeData: ({ "text/uri-list": win.url + "\r\n" })
                Drag.imageSource: win.picUrl
                MouseArea {
                    id: hit
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                    drag.target: dragProxy
                    onPressed: pic.grabToImage(r => pic.Drag.imageSource = r.url, Qt.size(Theme.px(160), Theme.px(160) * pic.height / pic.width))
                    onClicked: win.openIt()
                }
                Item { id: dragProxy }
                // a recording: a play mark in the middle
                Rectangle {
                    visible: Shot.lastVideo
                    anchors.centerIn: parent
                    width: Theme.px(40); height: width; radius: width / 2
                    color: Qt.rgba(0, 0, 0, 0.55); border.width: 1; border.color: Theme.ink3
                    Icon { anchors.centerIn: parent; anchors.horizontalCenterOffset: 1; name: "play"; size: Theme.px(16); color: Theme.ink }
                }
                // the hairline round the picture itself (a tall shot is narrower than the card)
                Rectangle {
                    anchors.centerIn: parent; width: pic.paintedWidth + 2; height: pic.paintedHeight + 2
                    color: "transparent"; border.width: 1; border.color: Theme.ink4
                }
            }
            Item {
                id: foot
                x: Theme.s2; y: pic.y + pic.height + Theme.s1
                width: parent.width - Theme.s2 * 2; height: Theme.px(34)
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - buttons.width - Theme.s2
                    elide: Text.ElideMiddle
                    text: Shot.lastKept ? Shot.last.slice(Shot.last.lastIndexOf("/") + 1) : "Copied · not saved"
                    color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tLabel
                }
                Row {
                    id: buttons
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    ToolButton { icon: Shot.lastVideo ? "play" : "pencil"; size: Theme.px(30); onClicked: win.openIt() }
                    ToolButton { icon: "copy"; size: Theme.px(30); onClicked: { if (Shot.lastVideo) Shot.copyFile(Shot.last); else Shot.keep(Shot.last, "copy"); } }
                    ToolButton { icon: Shot.lastKept ? "folder" : "save"; size: Theme.px(30); onClicked: Shot.lastKept ? Shot.folderOpen() : Shot.keep(Shot.last, "save") }
                    ToolButton { icon: "trash-2"; size: Theme.px(30); visible: Shot.lastKept; onClicked: Shot.remove(Shot.last) }
                    ToolButton { icon: "x"; size: Theme.px(30); onClicked: Shot.card = false }
                }
            }
        }
    }
}
