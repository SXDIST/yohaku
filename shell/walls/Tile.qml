import QtQuick
import qs
import qs.components

// One picture in the chooser's grid: its thumbnail as the covers' dot matrix (shaders/picture.frag), or as it is
// when the style is Photo. Unchosen tiles step back; the chosen one gets the panel's corner ticks; the
// wallpaper on the desktop now says so in a corner.
Item {
    id: root
    property var pic: null              // {path, name, thumb…} (path "" = the bundled one)
    property bool chosen: false
    property bool now: false            // the wallpaper on the desktop
    property bool photo: false          // the style: as it is, not dots
    signal picked()
    signal activated()

    readonly property string thumb: !pic ? "" : pic.thumb ? "file://" + pic.thumb : pic.path === "" ? Qt.resolvedUrl("../assets/wall.png") : ""

    Rectangle { anchors.fill: parent; color: Theme.bg }
    Cover {
        id: dots
        anchors.fill: parent
        source: root.thumb
        texels: 160
        duration: 420
        opacity: root.photo ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
    }
    Image {
        anchors.fill: parent
        // decoded only while the style is Photo
        source: root.photo ? root.thumb : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true; smooth: true
        sourceSize: Qt.size(Theme.px(200), Theme.px(200))
        opacity: root.photo && status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
    }
    // a tile without a thumbnail (a picture Pillow cannot read): its name, quietly
    Text {
        visible: !root.thumb
        anchors.centerIn: parent; width: parent.width - Theme.px(16)
        horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle
        text: root.pic ? root.pic.name : ""
        color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(10.5)
        renderType: Text.NativeRendering
    }
    // the others step back; the pointer brings one half way
    Rectangle {
        anchors.fill: parent; color: Theme.bg
        opacity: root.chosen ? 0 : hit.containsMouse ? 0.08 : 0.26
        Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
    }
    Rectangle {
        anchors.fill: parent; color: "transparent"; border.width: 1
        border.color: root.chosen ? Theme.ink2 : hit.containsMouse ? Theme.ink3 : Theme.ink4
        Behavior on border.color { ColorAnimation { duration: Theme.mFast } }
    }
    Item {
        anchors.fill: parent; anchors.margins: -Theme.px(5)
        opacity: root.chosen ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
        Ticks { color: Theme.ink }
    }
    // on the desktop now: a bone square in the corner and the word
    Rectangle {
        visible: root.now
        anchors { left: parent.left; bottom: parent.bottom; margins: 1 }
        width: nowRow.implicitWidth + Theme.px(12); height: Theme.px(18)
        color: Qt.rgba(0, 0, 0, 0.72)
        Row {
            id: nowRow
            anchors.centerIn: parent; spacing: Theme.px(6)
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Theme.px(4); height: width; color: Theme.ink }
            Label { anchors.verticalCenter: parent.verticalCenter; text: "Now"; color: Theme.ink2; font.pixelSize: Theme.px(9.5) }
        }
    }
    MouseArea {
        id: hit
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.picked()
        onDoubleClicked: root.activated()
    }
}
