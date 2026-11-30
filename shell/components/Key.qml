import QtQuick
import qs

// Keycap hint: mono glyph in a hairline box.
Rectangle {
    property alias text: t.text
    implicitWidth: Math.max(Theme.px(20), t.implicitWidth + Theme.px(12))
    implicitHeight: t.implicitHeight + Theme.px(6)
    color: "transparent"
    border.width: 1
    border.color: Theme.ink4
    Text {
        id: t
        anchors.centerIn: parent
        color: Theme.ink2
        font.family: Theme.fMono
        font.pixelSize: Theme.px(10.5)
        renderType: Text.NativeRendering
    }
}
