import QtQuick
import qs

// A tracked uppercase word in a hairline box: the one kind of button Settings uses.
Item {
    id: root
    property string text
    property bool quiet: false
    property bool enabled: true
    signal clicked()
    implicitWidth: t.implicitWidth + Theme.px(24); implicitHeight: Theme.px(26)
    opacity: enabled ? 1 : 0.4
    scale: hit.pressed ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: Theme.mFast } }
    Rectangle {
        anchors.fill: parent
        color: hit.pressed ? Theme.press : hit.containsMouse ? Theme.hover : "transparent"
        border.width: 1; border.color: hit.containsMouse ? Theme.ink2 : root.quiet ? Theme.ink4 : Theme.ink3
        Behavior on color { ColorAnimation { duration: Theme.mFast } }
        Behavior on border.color { ColorAnimation { duration: Theme.mFast } }
    }
    Text {
        id: t
        anchors.centerIn: parent
        text: root.text
        color: hit.containsMouse ? Theme.ink : Theme.ink2
        Behavior on color { ColorAnimation { duration: Theme.mFast } }
        font.family: Theme.fUi; font.pixelSize: Theme.tLabel; font.weight: Font.Medium
        font.capitalization: Font.AllUppercase; font.letterSpacing: Theme.tLabel * 0.12
    }
    MouseArea { id: hit; anchors.fill: parent; enabled: root.enabled; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
