import QtQuick
import qs
import qs.components

// Volume line of the control centre: icon (click mutes), rail, value, and the device under it (click
// opens Sound).
Item {
    id: root
    property string icon
    property real value
    property bool dim
    property bool enabled: true
    property string device
    signal iconClicked()
    signal moved(real v)
    signal deviceClicked()

    width: parent ? parent.width : 0
    height: Theme.px(18 + 6 + 16)
    opacity: enabled ? 1 : 0.5

    IconButton { x: Theme.px(22); y: 0; name: root.icon; size: 18; color: root.dim ? Theme.ink3 : Theme.ink2; onClicked: root.iconClicked() }
    Slider {
        x: Theme.px(22 + 18 + 16); y: Theme.px(9) - height / 2
        width: parent.width - x - Theme.px(22 + 26 + 16)
        value: root.value; dim: root.dim
        onMoved: v => root.moved(v)
    }
    Text {
        anchors { right: parent.right; rightMargin: Theme.px(22) } y: Theme.px(3)
        text: Math.round(root.value * 100)
        color: root.dim ? Theme.ink3 : Theme.ink; font.family: Theme.fMono; font.pixelSize: Theme.px(12.5)
    }
    MouseArea { id: devHit; x: dev.x; y: dev.y; width: dev.width; height: dev.height; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.deviceClicked() }
    Row {
        id: dev
        x: Theme.px(22 + 18 + 16); y: Theme.px(24)
        spacing: Theme.px(6)
        Text { text: root.device; color: devHit.containsMouse ? Theme.ink2 : Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.tSmall }
        Icon { anchors.verticalCenter: parent.verticalCenter; name: "chevron-right"; size: 12; color: Theme.ink3
            x: devHit.containsMouse ? 2 : 0 }
    }
}
