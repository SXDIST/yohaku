import QtQuick
import qs

// Square radio mark: hairline box, filled square inside when on.
Rectangle {
    property bool checked: false
    implicitWidth: Theme.px(12); implicitHeight: Theme.px(12)
    color: "transparent"
    border.width: 1; border.color: checked ? Theme.ink : Theme.ink3
    Rectangle {
        anchors.fill: parent; anchors.margins: 3
        color: Theme.ink
        scale: parent.checked ? 1 : 0
        Behavior on scale { NumberAnimation { duration: Theme.mFast; easing.type: Easing.OutCubic } }
    }
}
