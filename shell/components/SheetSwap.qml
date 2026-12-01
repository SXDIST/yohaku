import QtQuick
import QtQuick.Window
import qs
import qs.services

// The sheets (Settings, the wallpaper chooser, the shortcuts) hand over to each other, one step at a time. Opened while another is
// open (or was closed just now for it), a sheet starts exactly in the other's frame, its own content hidden:
//   1. its ground comes in over the other in Bayer dots (components/SheetDots): the other's content breaks
//      into the panel's colour; the two frames (hairline, ticks) lie on one line and cross-fade there;
//   2. the ground is whole: the other one, now hidden under it, goes (`covered`);
//   3. the frame glides evenly into its own place, and only as it gets there does its content come in.
// The scrim (walls/Dim) stays throughout. One of these sits in each sheet's window; the sheet takes its
// place from `at`, its ground from `ground`, its content's opacity from `content`, its hairline's and ticks'
// from `edge`.
Item {
    id: root
    required property string name
    required property rect rest             // the sheet's own place in its window
    property bool open: false               // its Lazy's `shown`
    visible: false

    // the frame it takes over from: read once (Ui keeps a plain store), none with motion off
    readonly property var from: Theme._m > 0 ? Ui.sheetFrom(name) : null
    property bool handing: !!from           // taking over: steps 1–3
    property real ground: from ? 0 : 1      // step 1
    property real morph: from ? 0 : 1       // step 3
    function lerp(a, b) { return a + (b - a) * morph; }
    readonly property rect at: !handing ? rest
        : Qt.rect(Math.round(lerp(from.x, rest.x)), Math.round(lerp(from.y, rest.y)), Math.round(lerp(from.w, rest.width)), Math.round(lerp(from.h, rest.height)))
    // the content comes in over the last part of the glide, when the frame has nearly found its size. Never
    // quite 0 meanwhile: Qt leaves a wholly clear subtree unprepared (glyphs, icons, pictures) and then does
    // it all on the frame it shows, which held the window still for a third of a second mid-glide
    readonly property real content: !handing ? 1 : Math.max(0.002, smooth(Math.max(0, Math.min(1, (morph - 0.45) / 0.55))))
    function smooth(t) { return t * t * (3 - 2 * t); }

    property int id_: 0
    // the other one is taking this one's place: its frame stays as it is until it is covered, then it goes
    readonly property bool held: Ui.sheetsRev >= 0 && id_ > 0 && Ui.sheetHeld(id_)
    readonly property bool covered: id_ > 0 && Ui.sheetCovered === id_
    // its frame: coming in with its ground; held, going as the other's ground comes (two half-clear hairlines
    // on one line, so the sum stays the same)
    property real _let: 0
    readonly property real edge: handing ? ground : 1 - _let
    onHeldChanged: {
        letGo.stop();
        if (!held) _let = 0;
        else if (Theme._m === 0) _let = 1;
        else letGo.start();
    }
    NumberAnimation { id: letGo; target: root; property: "_let"; from: 0; to: 1; duration: Theme.mBase + 40; easing.type: Easing.InOutSine }

    Component.onCompleted: id_ = Ui.sheetPut(name, rest, from ? from.id : 0)
    Component.onDestruction: if (typeof Ui !== "undefined") Ui.sheetDrop(id_)   // a reload takes Ui first
    onRestChanged: Ui.sheetSet(id_, "r", rest)
    onOpenChanged: {
        Ui.sheetSet(id_, "open", open);
        if (open && handing) { if (drawn) steps.start(); else late.start(); }
    }
    // the steps start once the window has put its first frame up: that frame prepares the whole content, and
    // an animation started before it would leap over the time it took
    property bool drawn: false
    Connections {
        target: root.handing && !root.drawn ? root.Window.window : null
        function onFrameSwapped() {
            root.drawn = true;
            if (late.running) { late.stop(); steps.start(); }
        }
    }
    Timer { id: late; interval: 600; onTriggered: { root.drawn = true; steps.start(); } }   // no frame came
    SequentialAnimation {
        id: steps
        NumberAnimation { target: root; property: "ground"; from: 0; to: 1; duration: Theme.mBase + 40; easing.type: Easing.InOutSine }
        ScriptAction { script: Ui.sheetCovered = root.from.id }
        // even, not the open's quick start: a frame that leaps reads as a jump, not a turn
        NumberAnimation { target: root; property: "morph"; from: 0; to: 1; duration: Math.round(Theme.mSlow * 1.3); easing.type: Easing.InOutCubic }
        ScriptAction { script: root.handing = false }
    }
}
