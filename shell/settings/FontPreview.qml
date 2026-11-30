import QtQuick
import qs
import qs.services

// Settings → Fonts: the chosen faces, set as the shell sets them (a title, a line, numbers), and the apps'
// font at its size.
Item {
    width: parent ? parent.width : 0
    implicitHeight: col.implicitHeight + Theme.px(34)
    Rectangle { anchors.fill: parent; anchors.bottomMargin: Theme.px(14); color: "transparent"; border.width: 1; border.color: Theme.ink5 }
    Column {
        id: col
        x: Theme.px(20); y: Theme.px(16)
        width: parent.width - Theme.px(40)
        spacing: Theme.px(8)
        Text { text: "The space left on a page"; color: Theme.ink; font.family: Theme.fDisplay; font.weight: Font.Light; font.pixelSize: Theme.px(30) }
        Text { width: parent.width; elide: Text.ElideRight; text: "Bars, panels and this window read like this. Съешь же ещё этих мягких булок."
               color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(14) }
        Text { text: "21:47  ·  64%  ·  2560 × 1440  ·  0123456789"; color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(12.5) }
        Text { width: parent.width; elide: Text.ElideRight
               text: "Apps: " + (Prefs.data.appFont || "Geologica") + " " + Prefs.data.appFontSize + " — the quick brown fox"
               color: Theme.ink2; font.family: Prefs.data.appFont || Theme.fUi; font.pointSize: Prefs.data.appFontSize * Prefs.data.appTextScale }
    }
}
