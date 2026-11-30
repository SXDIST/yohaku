import QtQuick
import qs

// Corner brackets, the panel's signature: four 1 px L-shapes drawn over the border.
Item {
    id: root
    property color color: Theme.ink2
    readonly property int t: Theme.tick
    anchors.fill: parent
    anchors.margins: -1
    z: 2

    Repeater {
        model: 4
        Item {
            required property int index
            readonly property bool atRight: index % 2 === 1
            readonly property bool atBottom: index > 1
            x: atRight ? root.width - root.t : 0
            y: atBottom ? root.height - root.t : 0
            width: root.t
            height: root.t
            Rectangle { y: parent.atBottom ? root.t - 1 : 0; width: root.t; height: 1; color: root.color }
            Rectangle { x: parent.atRight ? root.t - 1 : 0; width: 1; height: root.t; color: root.color }
        }
    }
}
