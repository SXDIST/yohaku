import QtQuick
import qs

// On/off: a hairline box with a square knob that slides. On fills with ink. Brighter under the pointer
// (its own or its row's: `hot`), a slight press.
Item {
    id: root
    property bool checked: false
    property bool enabled: true
    property bool hot: false                    // the row it sits in is hovered
    readonly property bool lit: enabled && (hot || hit.containsMouse)
    signal toggled(bool on)
    implicitWidth: Theme.px(30); implicitHeight: Theme.px(16)
    opacity: enabled ? 1 : 0.4

    Rectangle {
        anchors.fill: parent
        color: root.checked ? (root.lit ? Theme.ink : Qt.darker(Theme.ink, 1.06)) : root.lit ? Theme.ink5 : "transparent"
        border.width: 1; border.color: root.checked ? Theme.ink : root.lit ? Theme.ink2 : Theme.ink3
        Behavior on color { ColorAnimation { duration: Theme.mFast } }
        Behavior on border.color { ColorAnimation { duration: Theme.mFast } }
    }
    Rectangle {
        y: 3; width: parent.height - 6; height: width
        x: root.checked ? parent.width - width - 3 : 3
        color: root.checked ? Theme.base : root.lit ? Theme.ink : Theme.ink3
        scale: hit.pressed ? 0.8 : 1
        Behavior on x { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
        Behavior on color { ColorAnimation { duration: Theme.mFast } }
        Behavior on scale { NumberAnimation { duration: Theme.mFast } }
    }
    MouseArea {
        id: hit
        anchors.fill: parent; anchors.margins: -6
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled(!root.checked)
    }
}
