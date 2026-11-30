import QtQuick
import qs
import qs.components

// A square button of the screenshot's bars: a line icon, a faint fill under the pointer, filled when on.
// `tip` is what the bar's hint line says while the pointer is over it.
Item {
    id: root
    property string icon
    property string tip: ""
    property bool on: false
    property bool danger: false              // on in the signal colour (start recording)
    property bool enabled: true
    property real size: Theme.px(34)
    readonly property bool hovered: hit.containsMouse
    signal clicked()

    implicitWidth: size; implicitHeight: size
    opacity: enabled ? 1 : 0.35
    Rectangle {
        anchors.fill: parent
        color: root.on ? (root.danger ? Theme.signal : Theme.ink) : hit.pressed ? Theme.press : hit.containsMouse ? Theme.hover : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.mFast } }
    }
    Icon {
        anchors.centerIn: parent
        name: root.icon; size: Theme.px(16)
        color: root.on ? (root.danger ? Theme.ink : Theme.base) : hit.containsMouse ? Theme.ink : Theme.ink2
        scale: hit.pressed ? 0.9 : 1
        Behavior on scale { NumberAnimation { duration: Theme.mFast } }
    }
    MouseArea {
        id: hit
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
