pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.services

// 01 02 03 … (or dots: Settings → Bar) with one indicator that slides to the active workspace.
Item {
    id: root
    property string output
    readonly property var list: {
        const mine = Niri.workspacesOn(output);
        return mine.length ? mine : Niri.workspaces;     // nested / unknown output name: show all
    }
    readonly property bool dots: Prefs.barWorkspaces === "dots"
    readonly property int cell: Theme.px(dots ? 18 : 30)
    readonly property int activeIndex: list.findIndex(w => w.active)

    implicitWidth: row.implicitWidth
    implicitHeight: parent ? parent.height : Theme.barH

    Row {
        id: row
        height: parent.height
        spacing: Theme.px(2)
        Repeater {
            model: root.list
            delegate: Item {
                required property var modelData
                width: root.cell
                height: row.height
                // a dot: filled when it has windows, a ring when empty
                Rectangle {
                    visible: root.dots
                    anchors.centerIn: parent
                    width: Theme.px(parent.modelData.active ? 7 : 5); height: width; radius: width / 2
                    color: parent.modelData.urgent ? Theme.signal : parent.modelData.active ? Theme.ink
                         : parent.modelData.occupied ? Theme.ink2 : "transparent"
                    border.width: parent.modelData.occupied || parent.modelData.active || parent.modelData.urgent ? 0 : 1
                    border.color: Theme.ink3
                    Behavior on width { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
                }
                Text {
                    visible: !root.dots
                    anchors.centerIn: parent
                    text: String(parent.modelData.idx).padStart(2, "0")
                    font.family: Theme.fMono
                    font.pixelSize: Theme.px(11)
                    renderType: Text.NativeRendering
                    color: parent.modelData.urgent ? Theme.signal
                         : parent.modelData.active ? Theme.ink
                         : parent.modelData.occupied ? Theme.ink2 : Theme.ink3
                    Behavior on color { ColorAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Niri.focusWorkspace(parent.modelData.id)
                }
            }
        }
    }

    Rectangle {
        visible: root.activeIndex >= 0 && !root.dots
        width: Theme.px(16)
        height: 1
        color: Theme.ink
        y: Theme.barBottom ? 0 : root.height - 1
        x: root.activeIndex * (root.cell + row.spacing) + (root.cell - width) / 2
        Behavior on x { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
    }
}
