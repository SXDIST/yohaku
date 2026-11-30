import QtQuick
import qs

// A Settings row whose right side is buttons instead of a value ("Send a test", "Clear"): the same name and
// line as SetRow, the same lift under the pointer. Put the buttons inside.
Item {
    id: root
    property string title
    property string sub: ""
    default property alias buttons: btns.data
    width: parent ? parent.width : 0
    implicitHeight: Math.max(Theme.px(52), names.implicitHeight + Theme.px(30))

    HoverHandler { id: hov }
    Rectangle {
        anchors.fill: parent; anchors.leftMargin: -Theme.px(14); anchors.rightMargin: -Theme.px(14)
        color: Theme.hover; opacity: hov.hovered ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.mFast; easing.type: Easing.OutCubic } }
    }
    Rectangle { width: parent.width; height: 1; color: Theme.ink5 }
    Column {
        id: names
        y: Theme.px(15); width: parent.width - btns.width - Theme.px(24)
        spacing: Theme.px(4)
        Text { width: parent.width; text: root.title; color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.px(14); elide: Text.ElideRight }
        Text { visible: !!root.sub; width: parent.width; text: root.sub; color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5); wrapMode: Text.WordWrap }
    }
    Row {
        id: btns
        anchors.right: parent.right
        y: Theme.px(12)
        spacing: Theme.px(8)
    }
}
