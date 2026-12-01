import QtQuick
import qs
import qs.services

// Settings → Keyboard → Keys: a line to hold a key down in, to feel "Repeat after" and "Repeat speed"
// (niri applies them at once, so this window already repeats at the new pace). Nothing typed is kept.
Item {
    id: root
    width: parent ? parent.width : 0
    implicitHeight: Theme.px(58)

    HoverHandler { id: hov; cursorShape: Qt.IBeamCursor }
    Rectangle {
        x: -Theme.px(14); width: parent.width + Theme.px(28); height: parent.height
        color: Theme.hover; opacity: hov.hovered && !field.activeFocus ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
    }
    Rectangle { width: parent.width; height: 1; color: Theme.ink5 }
    TextInput {
        id: field
        y: Theme.px(18); width: parent.width - count.width - Theme.px(16)
        color: Theme.ink; selectionColor: Theme.ink3; selectedTextColor: Theme.bg
        font.family: Theme.fMono; font.pixelSize: Theme.px(13.5)
        clip: true; maximumLength: 400
        Keys.onPressed: ev => ev.accepted = NiriConf.held(ev, () => Ui.settings = false)   // Super+letter is niri's (Settings)
        Keys.onEscapePressed: { text = ""; focus = false; }
        Keys.onUpPressed: ev => ev.accepted = true      // held arrows repeat too; they must not turn the page
        Keys.onDownPressed: ev => ev.accepted = true
        Text {
            visible: !field.text
            text: field.activeFocus ? "Hold a key down…" : "Try it: click and hold a key"
            color: Theme.ink3; font.family: Theme.fUi; font.italic: true; font.pixelSize: Theme.px(13.5)
        }
    }
    MouseArea { anchors.fill: parent; onClicked: field.forceActiveFocus(); visible: !field.activeFocus }
    Rectangle { anchors { left: field.left; right: field.right; top: field.bottom; topMargin: Theme.px(4) } height: 1
        color: field.activeFocus ? Theme.ink3 : Theme.ink4 }
    Text {
        id: count
        anchors { right: parent.right; verticalCenter: field.verticalCenter }
        visible: field.text.length > 0
        text: field.text.length
        color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11)
    }
}
