import QtQuick
import qs
import qs.components

// A titled group of rows on a drill-in page, a hairline above every group but the first.
Column {
    id: root
    property string title
    property string note: ""            // small mono text on the right of the title ("searching ···")
    property bool first: false
    default property alias rows: body.data
    width: parent ? parent.width : 0
    bottomPadding: Theme.px(6)

    Rectangle { visible: !root.first; width: parent.width; height: 1; color: Theme.ink4 }
    Item {
        width: parent.width; height: Theme.px(40)
        TypeOn { label: true; x: Theme.px(22); y: Theme.px(18); to: root.title; delay: root.first ? 160 : 300; step: 26 }
        Text { anchors { right: parent.right; rightMargin: Theme.px(22) } y: Theme.px(16); text: root.note; color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11.5) }
    }
    Column { id: body; width: parent.width }
}
