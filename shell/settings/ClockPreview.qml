import QtQuick
import qs
import qs.components
import qs.services

// Settings → Appearance → Clock: the bar's clock as the bar draws it, in a strip of bar.
Rectangle {
    width: parent ? parent.width : 0
    implicitHeight: Theme.barH + Theme.px(14)
    color: "transparent"
    Rectangle {
        y: Theme.px(2); width: parent.width; height: Theme.barH
        color: "transparent"; border.width: 1; border.color: Theme.ink4
        Row {
            anchors.centerIn: parent
            spacing: Theme.px(10)
            Text { anchors.baseline: day.baseline; text: Time.bar; color: Theme.ink; font.family: Theme.fMono; font.pixelSize: Theme.px(13)
                font.weight: Font.Medium; font.letterSpacing: Theme.px(13) * 0.04; renderType: Text.NativeRendering }
            Label { id: day; anchors.verticalCenter: parent.verticalCenter; text: Time.day; visible: !!text }
        }
    }
}
