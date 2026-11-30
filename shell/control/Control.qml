pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// Control centre: drops from the bar's right cluster. One column (Overview); Network, Bluetooth and
// Sound drill in from the right. Lives only while open.
//
// A full-screen transparent layer under the bar, not an xdg popup: a popup grab needs a fresh click, so
// a key could not open one, and with focus-follows-mouse an on-demand surface loses focus as soon as the
// pointer rests on a window. So: exclusive keyboard while open, and a click anywhere off the panel
// closes it (the bar stays clickable above). The surface exists only while open.
//
//   Esc back / close · Mod+C toggles
Lazy {
    id: lazy
    exitMs: Math.round(1100 * Theme._m) + Theme.mSlow     // the close plays the open backwards (components/Reverse)
    required property var bar          // the PanelWindow of this output's bar
    want: Ui.open === "control" && Ui.screen === bar.screen

    PanelWindow {
        id: win
        screen: lazy.bar.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Normal
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "yohaku-control"
        // closing takes about as long as opening: the keyboard and the pointer go back at once
        WlrLayershell.keyboardFocus: panel.leaving ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
        mask: panel.leaving ? passThrough : null
        property Region passThrough: Region {}

        MouseArea { anchors.fill: parent; onClicked: Ui.close() }

        readonly property string page: Ui.page
        function back() { Ui.page = ""; }

        Panel {
            id: panel
            leaving: !lazy.shown
            anchors { right: parent.right; rightMargin: Theme.s4 } y: Theme.barBottom ? parent.height - height - Theme.s2 : Theme.s2
            width: Theme.px(440)
            height: (win.page === "" ? overview.implicitHeight : (pageLoader.item ? pageLoader.item.implicitHeight : 0))
            Behavior on height { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
            clip: true
            focus: true
            Component.onCompleted: {
                forceActiveFocus();
                Notifs.cards.clear();       // they are all in the list below; nothing waits unseen now
                Notifs.held = 0;
            }
            MouseArea { anchors.fill: parent }       // clicks on the panel stay on the panel

            // arrive: a short drop with a fade; leave: fade
            opacity: panel.gone ? 0 : 1
            transform: Translate { y: panel.gone ? (Theme.barBottom ? Theme.s2 : -Theme.s2) : 0; Behavior on y { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } } }
            Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }

            Keys.onEscapePressed: { if (win.page !== "") win.back(); else Ui.close(); }

            Overview {
                id: overview
                width: parent.width
                x: win.page === "" ? 0 : -Theme.s6
                opacity: win.page === "" ? 1 : 0
                visible: opacity > 0
                Behavior on x { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
                Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
                onOpenPage: name => Ui.page = name
            }

            Loader {
                id: pageLoader
                width: parent.width
                active: win.page !== ""
                x: win.page !== "" ? 0 : Theme.s6
                opacity: win.page !== "" ? 1 : 0
                Behavior on x { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
                Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
                source: win.page === "sound" ? "SoundPage.qml" : win.page === "bluetooth" ? "BluetoothPage.qml" : win.page === "network" ? "NetworkPage.qml" : ""
                Connections {
                    target: pageLoader.item
                    ignoreUnknownSignals: true
                    function onBack() { win.back(); }
                }
            }
        }
    }
}
