import QtQuick
import qs

// One sign of the bar's right cluster (layout, volume, microphone, bell, the control centre's dots): its own
// click and middle click, brighter under the pointer, an underline while what it opens is open. The hit area
// reaches halfway to its neighbours, so the cluster has no dead gaps.
Item {
    id: root
    property bool open: false
    property bool active: true                  // false in Settings' preview of the bar
    property real reach: Theme.px(9)            // half the cluster's spacing
    readonly property bool hot: hit.containsMouse
    readonly property color ink: open || hot ? Theme.ink : Theme.ink2
    default property alias content: box.data
    signal clicked()
    signal middle()

    width: box.childrenRect.width; height: Theme.barH
    Item { id: box; width: childrenRect.width; height: parent.height }
    Rectangle {
        y: Theme.barBottom ? 0 : parent.height - 1; x: -Theme.s1
        width: parent.width + Theme.s1 * 2; height: 1; color: Theme.ink
        opacity: root.open ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.mBase } }
    }
    MouseArea {
        id: hit
        anchors.fill: parent; anchors.leftMargin: -root.reach; anchors.rightMargin: -root.reach
        enabled: root.active
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: m => { if (m.button === Qt.MiddleButton) root.middle(); else root.clicked(); }
    }
}
