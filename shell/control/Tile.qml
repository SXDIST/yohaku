import QtQuick
import qs
import qs.components

// Toggle tile: the body toggles, the chevron (when there is a page) drills in. On = filled with ink.
Item {
    id: root
    property string icon
    property string name
    property string detail: ""
    property bool on: false
    property bool hasPage: false
    signal toggled()
    signal openPage()

    implicitHeight: Theme.px(64)
    readonly property color fg: on ? Theme.base : Theme.ink
    readonly property color fg3: on ? Qt.rgba(0, 0, 0, 0.55) : Theme.ink3

    Rectangle {
        anchors.fill: parent
        color: root.on ? Theme.ink : body.containsMouse ? Theme.hover : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.mBase } }
    }
    MouseArea { id: body; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.toggled() }

    Icon { x: Theme.px(22); anchors.verticalCenter: parent.verticalCenter; name: root.icon; size: 18; color: root.fg
        Behavior on color { ColorAnimation { duration: Theme.mBase } } }
    Column {
        x: Theme.px(22 + 18 + 12); anchors.verticalCenter: parent.verticalCenter
        width: parent.width - x - Theme.px(36)
        spacing: Theme.px(2)
        Text { text: root.name; color: root.fg; font.family: Theme.fUi; font.pixelSize: Theme.tBody; font.weight: Font.Medium
            Behavior on color { ColorAnimation { duration: Theme.mBase } } }
        Text { width: parent.width; text: root.detail; elide: Text.ElideRight; color: root.fg3; font.family: Theme.fUi; font.pixelSize: Theme.tSmall
            Behavior on color { ColorAnimation { duration: Theme.mBase } } }
    }
    Item {
        visible: root.hasPage
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
        width: Theme.px(36)
        Rectangle { anchors.fill: parent; color: root.on ? Qt.rgba(0, 0, 0, 0.08) : Theme.ink5; opacity: chev.containsMouse ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.mFast } } }
        Icon { anchors.centerIn: parent; name: "chevron-right"; size: 14; color: chev.containsMouse ? root.fg : root.fg3 }
        MouseArea { id: chev; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.openPage() }
    }
}
