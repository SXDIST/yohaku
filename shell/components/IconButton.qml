import QtQuick
import qs

// An icon you click: brighter on hover, a slight press.
Item {
    id: root
    property string name
    property color color: Theme.ink2
    property real size: 16
    signal clicked()
    implicitWidth: size; implicitHeight: size
    Icon {
        anchors.centerIn: parent
        name: root.name; size: root.size
        color: hit.containsMouse ? Theme.ink : root.color
        scale: hit.pressed ? 0.88 : 1
        Behavior on scale { NumberAnimation { duration: Theme.mFast } }
    }
    MouseArea { id: hit; anchors.fill: parent; anchors.margins: -8; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
