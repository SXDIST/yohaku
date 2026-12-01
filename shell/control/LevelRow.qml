import QtQuick
import Quickshell
import qs
import qs.components

// A level line (control centre, mixer): icon (click mutes), rail, value, and under the rail what it is (a device:
// click opens or unfolds it; an app: its name). An app's row shows the app's own icon when the theme has one.
Item {
    id: root
    property string icon
    property string appIcon: ""                 // an app's icon name (icon theme); else `icon`, a line icon
    property real value
    property bool dim
    property bool enabled: true
    property string device
    property string chevron: "chevron-right"     // "" = the line under the rail is a name, not a button
    signal iconClicked()
    signal moved(real v)
    signal deviceClicked()

    width: parent ? parent.width : 0
    height: Theme.px(18 + 6 + 16)
    opacity: enabled ? 1 : 0.5

    readonly property bool hasApp: appIcon !== "" && Quickshell.iconPath(appIcon, true) !== ""
    IconButton { visible: !root.hasApp; x: Theme.px(22); y: 0; name: root.icon; size: 18; color: root.dim ? Theme.ink3 : Theme.ink2; onClicked: root.iconClicked() }
    AppIcon {
        visible: root.hasApp
        x: Theme.px(22); y: 0; width: Theme.px(18); height: width
        icon: root.hasApp ? root.appIcon : ""
        color: appHit.containsMouse ? Theme.ink : Theme.ink2
        opacity: root.dim ? 0.4 : 1
        Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
        MouseArea { id: appHit; anchors.fill: parent; anchors.margins: -Theme.px(6); hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.iconClicked() }
    }
    Slider {
        x: Theme.px(22 + 18 + 16); y: Theme.px(9) - height / 2
        width: parent.width - x - Theme.px(22 + 26 + 16)
        value: root.value; dim: root.dim
        onMoved: v => root.moved(v)
    }
    Text {
        anchors { right: parent.right; rightMargin: Theme.px(22) } y: Theme.px(3)
        text: root.dim && root.hasApp ? "off" : Math.round(root.value * 100)
        color: root.dim ? Theme.ink3 : Theme.ink; font.family: Theme.fMono; font.pixelSize: Theme.px(12.5)
    }
    MouseArea { id: devHit; enabled: root.chevron !== ""; x: dev.x; y: dev.y; width: dev.width; height: dev.height; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.deviceClicked() }
    Row {
        id: dev
        x: Theme.px(22 + 18 + 16); y: Theme.px(24)
        spacing: Theme.px(6)
        Text {
            width: Math.min(implicitWidth, root.width - dev.x - Theme.px(22 + 18))
            elide: Text.ElideRight
            text: root.device; color: devHit.containsMouse ? Theme.ink2 : Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.tSmall
        }
        Icon { visible: root.chevron !== ""; anchors.verticalCenter: parent.verticalCenter; name: root.chevron || "chevron-right"; size: 12; color: Theme.ink3
            transform: Translate { x: devHit.containsMouse ? 2 : 0 } }
    }
}
