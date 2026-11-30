import QtQuick
import qs
import qs.components

// Drill-in page header: back, title, an optional switch on the right.
Item {
    id: root
    property string title
    property bool hasSwitch: false
    property bool checked: false
    property bool noBack: false         // inside Settings: no way back, the title starts at the left
    signal back()
    signal toggled(bool on)
    width: parent ? parent.width : 0
    implicitHeight: Theme.px(48)

    Item {
        visible: !root.noBack
        x: Theme.px(14); width: Theme.px(28); height: parent.height
        Icon { anchors.centerIn: parent; name: "chevron-left"; color: hit.containsMouse ? Theme.ink : Theme.ink3 }
        MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.back() }
    }
    // the title types itself as the page slides in (components/TypeOn, the OSD's way)
    TypeOn {
        x: Theme.px(root.noBack ? 22 : 22 + 16 + 12); anchors.verticalCenter: parent.verticalCenter
        to: root.title; font: Qt.font({ family: Theme.fUi, pixelSize: Theme.px(14), weight: Font.Medium })
        caret: true; delay: 40; step: 36
    }
    Switch {
        visible: root.hasSwitch
        anchors { right: parent.right; rightMargin: Theme.px(22); verticalCenter: parent.verticalCenter }
        checked: root.checked
        onToggled: on => root.toggled(on)
    }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink4 }
}
