import QtQuick
import qs

// Text that types itself the way the OSD's words do (a Typer into Typed): when it first shows, after `delay`
// ms, and on every change of `to`, where it backspaces to what the old and the new share and types the rest.
// `label`: Label's face (small, uppercase, tracked). `caret`: a hairline after it while it types.
// It keeps the room of the whole text, so what sits beside it does not move while it types.
Typed {
    id: root
    property string to: ""
    property int delay: 0
    property int step: 40
    property bool caret: false
    property bool label: false
    readonly property bool typing: typer.running

    implicitWidth: Math.max(advance, all.advanceWidth)
    text: typer.typed
    font: label ? Qt.font({ family: Theme.fUi, pixelSize: Theme.tLabel, weight: Font.Medium,
                            capitalization: Font.AllUppercase, letterSpacing: Theme.tLabel * Theme.trackLabel })
                : Qt.font({ family: Theme.fUi, pixelSize: Theme.tBody })
    color: label ? Theme.ink3 : Theme.ink
    renderType: label ? Text.NativeRendering : Text.QtRendering

    TextMetrics { id: all; font: root.font; text: root.to }
    Typer { id: typer; target: start.done ? root.to : ""; step: root.step }
    Timer { id: start; property bool done: false; interval: Math.max(1, Math.round(root.delay * Theme._m)); running: true; onTriggered: done = true }
    Rectangle {
        visible: root.caret
        x: root.advance + Math.max(2, Math.round(root.font.pixelSize * 0.13)); anchors.verticalCenter: parent.verticalCenter
        width: 1; height: Math.round(root.font.pixelSize * 0.8); color: root.color
        opacity: typer.running ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } }
    }
}
