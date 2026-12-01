import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// The scrim under the wallpaper chooser and Settings: one for both, so going from one to the other never
// blinks (two scrims in two windows never change on the same frame). A sheet says it wants it (Ui.dim);
// it stays while any does, and waits a moment before it goes, so a hand-over in between keeps it on. On the
// Top layer: under the sheets (Overlay) whatever opens first, over the windows and the bar. Click-through:
// the sheets' own windows take the click beside them. Exists only while on.
Lazy {
    id: lazy
    exitMs: Theme.mBase
    property bool on: false
    want: on
    readonly property bool wanted: Ui.dimmed && !Ui.picking
    onWantedChanged: { if (wanted) { off.stop(); on = true; } else off.restart(); }
    property Timer off: Timer { interval: 120; onTriggered: lazy.on = false }

    PanelWindow {
        screen: Ui.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "yohaku-dim"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}
        Rectangle {
            anchors.fill: parent
            color: Theme.scrim
            opacity: lazy.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
        }
    }
}
