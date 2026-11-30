import QtQuick
import qs

// Value rail: a hairline track, a 3 px fill and a 1 px knob. `value` is 0..1; the fill follows quickly.
Item {
    id: root
    property real value: 0
    property bool dim: false            // muted: the fill steps back to label strength
    property bool hot: false            // under the pointer or dragged: the knob thickens
    property real shown: Math.max(0, Math.min(1, value))
    Behavior on shown { NumberAnimation { duration: Theme.mFast; easing.type: Easing.OutCubic } }
    implicitHeight: Theme.px(13)

    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 1; color: root.hot ? Theme.ink3 : Theme.ink4
        Behavior on color { ColorAnimation { duration: Theme.mFast } } }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: Math.round(root.width * root.shown); height: 3
        color: root.dim ? Theme.ink3 : Theme.ink
        Behavior on color { ColorAnimation { duration: Theme.mBase } }
    }
    Rectangle {
        x: Math.round(root.width * root.shown) - (width - 1) / 2; width: root.hot ? 3 : 1; height: parent.height
        color: root.dim ? Theme.ink3 : Theme.ink
        Behavior on width { NumberAnimation { duration: Theme.mFast } }
    }
}
