import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// The scrim under the sheets (the wallpaper chooser, Settings, the shortcuts): one for all, so going from one to another never
// blinks (two scrims in two windows never change on the same frame). A sheet says it wants it (Ui.dim);
// it stays while any does, and waits a moment before it goes, so a hand-over in between keeps it on. On the
// Top layer: under the sheets (Overlay) whatever opens first, over the windows and the bar. Click-through:
// the sheets' own windows take the click beside them.
// Always there, as a 1 × 1 clear dot in the corner between uses, and spread over the screen while on: a window
// made on each open (or mapped again) held the sheet's first frame back by ~70 ms on the stand (150 against
// 80), as its own render context and buffers came up on the same path.
Scope {
    id: dim
    property bool on: false
    readonly property bool wanted: Ui.dimmed && !Ui.picking
    onWantedChanged: { if (wanted) { off.stop(); on = true; } else off.restart(); }
    property Timer off: Timer { interval: 120; onTriggered: dim.on = false }
    // the fade: in once niri has spread it (a fade begun at 1 × 1 ran unseen and the scrim came at once), out
    // before it shrinks back
    property bool shown: false
    onOnChanged: { if (!on) { shown = false; fading.restart(); } else if (win.height > 1) shown = true; }
    property Timer fading: Timer { interval: Theme.mBase + 40 }

    PanelWindow {
        id: win
        screen: Ui.screen
        onHeightChanged: if (height > 1 && dim.on) dim.shown = true
        readonly property bool spread: dim.on || fading.running
        anchors { top: true; left: true; bottom: spread; right: spread }
        implicitWidth: 1; implicitHeight: 1
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "yohaku-dim"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}
        Rectangle {
            anchors.fill: parent
            color: Theme.scrim
            opacity: dim.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
        }
    }
}
