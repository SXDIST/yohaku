import QtQuick
import qs
import qs.components

// A row of a drill-in page: leading icon or radio, name over a detail line, a value or an action on the
// right. The action (CONNECT, …) shows on hover; the row itself may be clickable too.
Item {
    id: root
    property string icon: ""
    property bool radio: false
    property bool checked: false
    property string name
    property string sub: ""
    property string value: ""
    property string action: ""          // label of the hover button
    property bool busy: false
    property bool clickable: action === ""
    signal clicked()
    signal acted()

    width: parent ? parent.width : 0
    implicitHeight: Theme.px(sub ? 56 : 42)
    readonly property bool hovered: hit.containsMouse || btnHit.containsMouse

    Rectangle { anchors.fill: parent; color: Theme.hover; opacity: root.hovered ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.mFast } } }
    MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: if (root.clickable) root.clicked() }

    Icon { visible: !root.radio && root.icon !== ""; x: Theme.px(22); anchors.verticalCenter: parent.verticalCenter; name: root.icon; size: 18; color: Theme.ink2 }
    Radio { visible: root.radio; x: Theme.px(22 + 3); anchors.verticalCenter: parent.verticalCenter; checked: root.checked }
    Column {
        x: Theme.px(22 + 18 + 14); anchors.verticalCenter: parent.verticalCenter
        width: parent.width - x - right.width - Theme.px(22 + 12)
        spacing: Theme.px(3)
        Text { width: parent.width; elide: Text.ElideRight; text: root.name; color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.tBody }
        Text { visible: text !== ""; width: parent.width; elide: Text.ElideRight; text: root.sub; color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.tSmall }
    }
    Item {
        id: right
        anchors { right: parent.right; rightMargin: Theme.px(22); verticalCenter: parent.verticalCenter }
        width: Math.max(val.implicitWidth, btn.visible ? btn.width : 0); height: btn.height
        Text {
            id: val
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            visible: !btn.visible
            text: root.busy ? "···" : root.value
            color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11.5)
        }
        Rectangle {
            id: btn
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            visible: root.action !== "" && root.hovered && !root.busy
            width: lab.implicitWidth + Theme.px(20); height: Theme.px(26)
            color: btnHit.containsMouse ? Theme.ink : "transparent"
            border.width: 1; border.color: Theme.ink3
            Label { id: lab; anchors.centerIn: parent; text: root.action; color: btnHit.containsMouse ? Theme.base : Theme.ink }
            MouseArea { id: btnHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.acted() }
        }
    }
}
