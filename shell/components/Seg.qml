import QtQuick
import qs

// Segmented choice: tracked labels in hairline cells; the chosen one is filled, the fill slides. A cell
// under the pointer lifts (a faint fill, brighter text); pressing dips it.
Item {
    id: root
    property var options: []            // [{value, text}]
    property string value: ""
    property bool enabled: true
    signal picked(string value)
    readonly property int index: { for (let i = 0; i < options.length; i++) if (options[i].value === value) return i; return -1; }

    implicitWidth: row.implicitWidth; implicitHeight: Theme.px(24)
    opacity: enabled ? 1 : 0.4
    Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: Theme.ink4 }
    // the chosen cell, looked up through the repeater (row.children also holds the repeater itself, and
    // does not say when a cell arrives); count makes it look again once the cells exist
    readonly property Item cur: { rep.count; return index >= 0 && index < rep.count ? rep.itemAt(index) : null; }
    Rectangle {
        visible: !!root.cur
        x: root.cur ? root.cur.x : 0
        width: root.cur ? root.cur.width : 0
        height: parent.height; color: Theme.ink
        Behavior on x { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
        Behavior on width { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
    }
    Row {
        id: row
        height: parent.height
        Repeater {
            id: rep
            model: root.options
            Item {
                id: cell
                required property var modelData
                required property int index
                readonly property bool on: root.index === index
                width: t.implicitWidth + Theme.px(22); height: row.height
                Rectangle {     // hover lift, under the text, never over the chosen fill
                    anchors.fill: parent; anchors.margins: 1
                    color: Theme.ink; opacity: !cell.on && hit.containsMouse ? (hit.pressed ? 0.14 : 0.08) : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
                }
                Rectangle { visible: cell.index > 0; width: 1; height: cell.height; color: Theme.ink4 }
                Text {
                    id: t
                    anchors.centerIn: parent
                    text: cell.modelData.text
                    color: cell.on ? Theme.base : hit.containsMouse ? Theme.ink : Theme.ink2
                    Behavior on color { ColorAnimation { duration: Theme.mFast } }
                    font.family: Theme.fUi; font.pixelSize: Theme.tLabel; font.weight: cell.on ? Font.DemiBold : Font.Medium
                    font.capitalization: Font.AllUppercase; font.letterSpacing: Theme.tLabel * 0.14
                    renderType: Text.NativeRendering
                }
                MouseArea {
                    id: hit; anchors.fill: parent; hoverEnabled: true; enabled: root.enabled
                    cursorShape: cell.on ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onClicked: if (!cell.on) root.picked(cell.modelData.value)
                }
            }
        }
    }
}
