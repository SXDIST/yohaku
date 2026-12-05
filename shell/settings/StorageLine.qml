import QtQuick
import qs
import qs.components

// Settings → Storage: one line of a list of folders or files. A square to mark it in the margin, its icon and
// name (a line under it when there is one), a bar of its size against the largest beside it, and the size.
// Under the pointer it lifts and shows what can be done with it alone: open it, move it to the Trash.
Item {
    id: root
    property string name
    property string sub: ""
    property string tag: ""                 // "cache", "node_modules": a word after the name
    property string icon: "file"
    property string sizeText: ""
    property real frac: -1                  // 0…1 of the bar; -1: no bar
    property bool dim: false                // not counted, another disk
    property bool marked: false
    property bool markable: true
    property bool clickable: false          // a folder: a click goes into it
    property bool canOpen: true
    property bool canTrash: true
    signal clicked()
    signal mark()
    signal openIt()
    signal trashIt()

    width: parent ? parent.width : 0
    implicitHeight: sub ? Theme.px(52) : Theme.px(38)

    HoverHandler { id: hov }
    Rectangle {
        anchors.fill: parent; anchors.leftMargin: -Theme.px(14); anchors.rightMargin: -Theme.px(14)
        color: root.marked ? Theme.press : Theme.hover
        opacity: root.marked || hov.hovered ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.mFast; easing.type: Easing.OutCubic } }
    }
    Rectangle { width: parent.width; height: 1; color: Theme.ink5 }
    MouseArea {
        anchors.fill: parent
        cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: e => { if (e.button === Qt.MiddleButton) { if (root.canOpen) root.openIt(); } else if (root.clickable) root.clicked(); else if (root.markable) root.mark(); }
    }

    // the mark: a hairline square, filled when marked
    Item {
        id: box
        visible: root.markable
        width: Theme.px(22); height: parent.height
        Rectangle {
            anchors.centerIn: parent
            width: Theme.px(12); height: width
            color: root.marked ? Theme.ink : "transparent"
            border.width: 1; border.color: root.marked ? Theme.ink : boxHit.containsMouse ? Theme.ink2 : hov.hovered ? Theme.ink3 : Theme.ink4
            Behavior on color { ColorAnimation { duration: Theme.mFast } }
            Icon { anchors.centerIn: parent; visible: root.marked; name: "check"; size: Theme.px(10); stroke: 2.5; color: Theme.bg }
        }
        MouseArea { id: boxHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.mark() }
    }
    Icon {
        id: ic
        x: root.markable ? box.width + Theme.px(4) : 0
        anchors.verticalCenter: parent.verticalCenter
        name: root.icon; size: Theme.px(15); color: root.dim ? Theme.ink4 : Theme.ink3
    }
    Column {
        x: ic.x + ic.width + Theme.px(12)
        anchors.verticalCenter: parent.verticalCenter
        width: acts.x - x - Theme.px(12)
        spacing: Theme.px(3)
        Row {
            width: parent.width
            spacing: Theme.px(8)
            Text {
                width: Math.min(implicitWidth, parent.width - (tagText.visible ? tagText.width + Theme.px(8) : 0))
                elide: Text.ElideMiddle
                text: root.name
                color: root.dim ? Theme.ink3 : root.clickable ? Theme.ink : Theme.ink2
                font.family: Theme.fUi; font.pixelSize: Theme.px(13.5)
            }
            Label {
                id: tagText
                visible: !!root.tag
                anchors.verticalCenter: parent.verticalCenter
                text: root.tag
            }
        }
        Text {
            visible: !!root.sub
            width: parent.width; elide: Text.ElideMiddle
            text: root.sub
            color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12)
        }
    }
    // what can be done with this one, under the pointer
    Row {
        id: acts
        anchors { verticalCenter: parent.verticalCenter }
        x: bar.x - width - Theme.px(18)
        opacity: hov.hovered ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
        spacing: Theme.px(14)
        IconButton { visible: root.canOpen; name: "external-link"; size: Theme.px(14); color: Theme.ink3; onClicked: root.openIt() }
        IconButton { visible: root.canTrash; name: "trash-2"; size: Theme.px(14); color: Theme.ink3; onClicked: root.trashIt() }
    }
    Item {
        id: bar
        visible: root.frac >= 0
        x: sz.x - width - Theme.px(16)
        anchors.verticalCenter: parent.verticalCenter
        width: root.frac >= 0 ? Theme.px(120) : 0; height: Theme.px(4)
        Rectangle { anchors.fill: parent; color: Theme.ink5 }
        Rectangle {
            width: Math.max(root.frac > 0 ? 1 : 0, parent.width * Math.min(1, root.frac)); height: parent.height
            color: root.dim ? Theme.ink4 : Theme.ink3
            Behavior on width { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
        }
    }
    Text {
        id: sz
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: Theme.px(78); horizontalAlignment: Text.AlignRight
        text: root.sizeText
        color: root.dim ? Theme.ink3 : Theme.ink2; font.family: Theme.fMono; font.pixelSize: Theme.px(12.5)
    }
}
