import QtQuick
import qs
import "storage.js" as S

// Settings → Storage: what is marked in a list, and what to do with it: to the Trash (it can come back, but
// keeps its space until the Trash is emptied) or deleted for good (asks for a second click).
Item {
    id: root
    property var marks: ({})                // path → bytes
    signal trash()
    signal del()
    signal clear()
    readonly property var paths: Object.keys(marks)
    readonly property real total: paths.reduce((a, p) => a + Math.max(0, marks[p]), 0)
    property bool armed: false
    onMarksChanged: armed = false
    Timer { id: disarm; interval: 3500; onTriggered: root.armed = false }

    width: parent ? parent.width : 0
    visible: paths.length > 0
    implicitHeight: visible ? Theme.px(64) : 0

    Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: (root.paths.length === 1 ? "One marked" : root.paths.length + " marked") + " · " + S.size(root.total)
        color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.px(13.5)
    }
    Row {
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        spacing: Theme.px(10)
        TextButton { quiet: true; text: "Unmark"; onClicked: root.clear() }
        TextButton { text: "Move to Trash"; onClicked: root.trash() }
        TextButton {
            text: root.armed ? "Sure? Delete " + S.size(root.total) : "Delete"
            onClicked: {
                if (!root.armed) { root.armed = true; disarm.restart(); return; }
                root.armed = false;
                root.del();
            }
        }
    }
}
