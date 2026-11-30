pragma ComponentBehavior: Bound
import QtQuick
import qs

// Text that types softly: each character has its own slot, which fades and lifts a new character in and
// lets the old one sink out, so a typer (the OSD) changing `text` one character at a time never pops.
// Slots sit where the whole prefix ends, so kerning stays as in one Text.
Item {
    id: root
    property string text: ""
    property font font
    property color color: Theme.ink
    property int renderType: Text.QtRendering     // NativeRendering for small labels, as Label draws them
    readonly property real advance: whole.advanceWidth

    // never 0 wide, even backspaced to nothing: a Column or Row leaves out an item of width 0, and everything
    // under a title that was typed away jumped up for a frame or two before the next one typed on
    implicitWidth: Math.max(1, whole.advanceWidth)
    implicitHeight: lines.height
    baselineOffset: lines.ascent      // so it lines up on a baseline as a Text does

    TextMetrics { id: whole; text: root.text; font: root.font }
    FontMetrics { id: lines; font: root.font }

    // slots only grow: they are reused, so a slot already on screen is never recreated
    ListModel { id: slots }
    onTextChanged: { while (slots.count < text.length) slots.append({}); }

    Repeater {
        model: slots
        Item {
            id: slot
            required property int index
            readonly property string ch: root.text.charAt(index)
            TextMetrics { id: prefix; font: root.font; text: root.text.slice(0, slot.index) }
            property Text live: null        // the layer showing the character, null while the slot is empty
            property Text last: b           // the layer that showed the previous one (maybe still sinking)

            function put() {
                if (live) { live.on = false; last = live; live = null; }
                if (ch === "") return;
                live = last === a ? b : a;  // the other layer, so the old character sinks while the new rises
                live.text = ch; live.x = prefix.advanceWidth; live.on = true;
            }
            onChChanged: put()
            Component.onCompleted: put()
            Connections { target: prefix; function onAdvanceWidthChanged() { if (slot.live) slot.live.x = prefix.advanceWidth; } }

            component Glyph: Text {
                property bool on: false
                font: root.font
                color: root.color
                renderType: root.renderType
                opacity: on ? 1 : 0
                y: on ? 0 : Theme.px(3)
                Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
            }
            Glyph { id: a }
            Glyph { id: b }
        }
    }
}
