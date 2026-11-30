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
    // the name types itself when the group arrives (a page opens), a group further down a little later;
    // search results show theirs at once
    property bool typeIn: !inSearch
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
            Label { visible: !root.typeIn; text: root.group.title }
            Typed {
                id: nameText
                visible: root.typeIn
                text: root.typeIn ? nameTyper.typed : ""
                // Label's face; as wide as the whole name, so the rule after it stays put while it types
                font: Qt.font({ family: Theme.fUi, pixelSize: Theme.tLabel, weight: Font.Medium,
                                capitalization: Font.AllUppercase, letterSpacing: Theme.tLabel * Theme.trackLabel })
                color: Theme.ink3
                renderType: Text.NativeRendering
                width: nameWhole.advanceWidth
                TextMetrics { id: nameWhole; font: nameText.font; text: root.group.title || "" }
                Typer { id: nameTyper; on: root.typeIn; target: nameStart.done ? root.group.title || "" : ""; step: 26 }
                Timer {
                    id: nameStart
                    property bool done: false
                    running: root.typeIn && !done
                    interval: Math.round((160 + root.number * 70) * Theme._m)
                    onTriggered: done = true
                }
            }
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
