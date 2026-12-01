import QtQuick
import qs
import qs.components

// A line of the start panel's index: a chapter ("IV.  Listening") or an entry under it, its name, a dotted
// leader and on the right when or where (the time a file was used, the workspace a window is on). In the margin,
// where a chapter has its numeral, an entry has its icon: a window's app's in bone, a file's or folder's from
// Lucide; quiet until chosen.
Item {
    id: root
    required property var row                // {kind: "chapter", n, title} · {kind: "window"|"file"|"place", name, hint, side, icon|glyph}
    property bool current: false
    signal activated()
    signal alt()
    signal hovered()
    readonly property bool chapter: row.kind === "chapter"
    readonly property real indent: Theme.px(64)

    Rectangle { anchors.fill: parent; visible: !root.chapter; color: hit.pressed ? Theme.press : Theme.hover; opacity: root.current || hit.pressed ? 1 : 0 }
    Rectangle { visible: !root.chapter && root.current; x: root.indent - Theme.px(14); width: 1; height: parent.height; color: Theme.ink }

    // chapter: the numeral in the margin, the title in the text column
    Text {
        visible: root.chapter
        anchors { right: parent.left; rightMargin: -root.indent + Theme.px(14); baseline: parent.bottom; baselineOffset: -Theme.px(9) }
        text: root.chapter ? root.row.n + "." : ""
        color: Theme.ink3
        font.family: Theme.fDisplay; font.pixelSize: Theme.px(15); font.italic: true
    }
    Text {
        visible: root.chapter
        x: root.indent; anchors { baseline: parent.bottom; baselineOffset: -Theme.px(9) }
        text: root.chapter ? root.row.title : ""
        color: Theme.ink2
        font.family: Theme.fDisplay; font.pixelSize: Theme.px(17); font.italic: true; font.weight: Font.Light
    }

    // entry: the icon in the margin, then name hint · · · · side
    AppIcon {
        visible: !root.chapter && !!root.row.icon
        x: root.indent - Theme.px(40); anchors.verticalCenter: parent.verticalCenter
        width: Theme.px(18); height: width
        icon: root.chapter ? "" : root.row.icon || ""
        opacity: root.current ? 1 : 0.5
        Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
    }
    Icon {
        visible: !root.chapter && !!root.row.glyph
        x: root.indent - Theme.px(39); anchors.verticalCenter: parent.verticalCenter
        name: root.chapter ? "" : root.row.glyph || ""
        size: 16; color: root.current ? Theme.ink : Theme.ink3
    }
    Text {
        id: nm
        visible: !root.chapter
        x: root.indent; anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, parent.width - x - sideText.width - Theme.px(64))
        text: root.chapter ? "" : root.row.name
        elide: Text.ElideMiddle
        color: root.current ? Theme.ink : Theme.ink2
        font.family: Theme.fUi; font.pixelSize: Theme.tBody
    }
    Text {
        id: hintText
        visible: !root.chapter && !!text && nm.width + implicitWidth < root.width - root.indent - sideText.width - Theme.px(90)
        anchors { left: nm.right; leftMargin: Theme.px(8); baseline: nm.baseline }
        text: root.chapter ? "" : root.row.hint || ""
        color: Theme.ink3
        font.family: Theme.fUi; font.pixelSize: Theme.tSmall
    }
    Text {
        visible: !root.chapter
        anchors { left: hintText.visible ? hintText.right : nm.right; leftMargin: Theme.px(10); right: sideText.left; rightMargin: Theme.px(10); baseline: nm.baseline }
        text: "·  ".repeat(60)
        clip: true
        color: Theme.ink3; opacity: root.current ? 0.7 : 0.35
        font.family: Theme.fUi; font.pixelSize: Theme.tSmall
    }
    Text {
        id: sideText
        visible: !root.chapter
        anchors { right: parent.right; rightMargin: Theme.px(28); baseline: nm.baseline }
        text: root.chapter ? "" : root.row.side || ""
        color: root.current ? Theme.ink2 : Theme.ink3
        font.family: Theme.fMono; font.pixelSize: Theme.tLabel
        renderType: Text.NativeRendering
    }

    MouseArea {
        id: hit
        anchors.fill: parent
        enabled: !root.chapter
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onPositionChanged: root.hovered()
        onClicked: m => { if (m.button === Qt.RightButton) root.alt(); else root.activated(); }
    }
}
