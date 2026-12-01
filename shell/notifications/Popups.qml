pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// Notification cards in a corner of the screen (Settings → Notifications: top right by default), newest
// nearest the edge. The window exists only while a card is
// shown; its input region is the cards themselves, so the empty area below never blocks a click.
Lazy {
    id: lazy
    // the column lists them itself; the control centre sits where they would
    want: Notifs.cards.count > 0 && !Ui.locked && Ui.open !== "notifs" && Ui.open !== "control"
    exitMs: Theme.mBase

    PanelWindow {
        id: win
        readonly property bool atLeft: Prefs.notifPos.indexOf("left") >= 0
        readonly property bool atBottom: Prefs.notifPos.indexOf("bottom") >= 0
        readonly property real slide: atLeft ? -1 : 1          // cards come in from the screen's edge
        // Settings → Notifications → Screen: the focused one, or a named output while it is connected
        screen: {
            const name = Prefs.data.notifScreen, all = Quickshell.screens;
            for (let i = 0; name && i < all.length; i++) if (all[i].name === name) return all[i];
            return Ui.screen;
        }
        anchors { top: !atBottom; bottom: atBottom; right: !atLeft; left: atLeft }
        margins { top: Theme.s4; bottom: Theme.s4; right: Theme.s4; left: Theme.s4 }
        exclusionMode: ExclusionMode.Normal
        implicitWidth: Theme.px(400) + Theme.px(32)     // room for the entry slide
        implicitHeight: Math.round(screen ? screen.height * 0.6 : 800)
        color: "transparent"
        mask: Region { item: list }
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "yohaku-notifications"

        ListView {   // wheel: none — a stack of cards, it never scrolls
            id: list
            x: win.atLeft ? 0 : Theme.px(32)
            y: win.atBottom ? parent.height - height : 0
            width: Theme.px(400)
            height: Math.min(contentHeight, parent.height)
            verticalLayoutDirection: win.atBottom ? ListView.BottomToTop : ListView.TopToBottom
            interactive: false
            spacing: Theme.s2
            model: Notifs.cards
            delegate: Card {}

            // in from the edge with emphasis, out quicker; the rest close the gap
            add: Transition {
                ParallelAnimation {
                    NumberAnimation { property: "x"; from: Theme.px(28) * win.slide; to: 0; duration: Theme.mSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph }
                    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.mBase; easing.type: Easing.OutCubic }
                }
            }
            remove: Transition {
                ParallelAnimation {
                    NumberAnimation { property: "x"; to: Theme.px(12) * win.slide; duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeOut }
                    NumberAnimation { property: "opacity"; to: 0; duration: Theme.mFast; easing.type: Easing.OutCubic }
                }
            }
            displaced: Transition {
                NumberAnimation { property: "y"; duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeOut }
            }
        }
    }
}
