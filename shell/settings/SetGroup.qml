pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import qs.services

// A group of rows under "01  LAYOUT ———" (no heading when the group has no title).
Column {
    id: root
    required property var group
    property int number: 1
    property string flashKey: ""
    property bool inSearch: false
    property string pageId: ""
    property string query: ""
    signal open(string page)
    bottomPadding: shown ? Theme.px(30) : 0
    // a group for hardware this computer may not have (Touchpad): group.when(Prefs, Probe)
    readonly property bool shown: !group.when || !!group.when(Prefs, Probe)
    visible: shown
    height: shown ? implicitHeight : 0

    Item {
        visible: !!root.group.title
        width: parent.width; height: Theme.px(30)
        Row {
            id: head
            spacing: Theme.px(10)
            Text { text: String(root.number).padStart(2, "0"); color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tLabel }
            Label { text: root.group.title }
        }
        Rectangle { anchors { left: head.right; leftMargin: Theme.px(14); right: parent.right } y: Theme.px(6); height: 1; color: Theme.ink4 }
    }
    Repeater {
        model: root.group.rows
        SetRow {
            required property var modelData
            required property int index
            row: modelData
            first: index === 0
            inSearch: root.inSearch
            query: root.query
            pageId: root.pageId
            flash: root.flashKey !== "" && (modelData.key || modelData.title) === root.flashKey
            onOpen: p => root.open(p)
        }
    }
}
