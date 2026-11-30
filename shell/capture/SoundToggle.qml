import QtQuick
import qs
import qs.components

// One sound of the recording, on or off: its icon (crossed when off) and its live level beside it. The level
// moves either way, so it shows there is sound before it is taken; off it is faint, on it is bright.
Item {
    id: root
    property string icon
    property string iconOff
    property real level: 0
    property bool on: false
    property string tip: ""
    readonly property bool hovered: hit.containsMouse
    signal clicked()

    implicitWidth: Theme.s2 + Theme.px(16) + Theme.px(6) + meter.implicitWidth + Theme.s2
    implicitHeight: Theme.px(34)
    Rectangle {
        anchors.fill: parent
        color: hit.pressed ? Theme.press : (hit.containsMouse || root.on) ? Theme.hover : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.mFast } }
    }
    // a hairline under it while it is on
    Rectangle {
        anchors.bottom: parent.bottom; width: parent.width; height: 1
        color: Theme.ink; opacity: root.on ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
    }
    Icon {
        id: ic
        x: Theme.s2; anchors.verticalCenter: parent.verticalCenter
        name: root.on ? root.icon : root.iconOff; size: Theme.px(16)
        color: root.on || hit.containsMouse ? Theme.ink : Theme.ink3
        scale: hit.pressed ? 0.9 : 1
        Behavior on scale { NumberAnimation { duration: Theme.mFast } }
    }
    Level {
        id: meter
        anchors.left: ic.right; anchors.leftMargin: Theme.px(6); anchors.verticalCenter: parent.verticalCenter
        level: root.level; lit: root.on
    }
    MouseArea {
        id: hit
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
