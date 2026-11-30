pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// Calendar and weather: drops from the bar's clock, centred under the bar like the player. The month on
// the left; on the right the weather now, the next 24 hours as dots (the spectrum's look) and the week.
// Lives only while open.
//
//   Esc close · ←→ or the wheel: months · Home: this month · R: fetch the weather again
Lazy {
    id: lazy
    exitMs: Math.round(1800 * Theme._m) + Theme.mSlow     // the close plays the open backwards (components/Reverse)
    required property var bar
    want: Ui.open === "calendar" && Ui.screen === bar.screen

    PanelWindow {
        id: win
        screen: lazy.bar.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Normal
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "yohaku-calendar"
        // closing takes about as long as opening: the keyboard and the pointer go back at once
        WlrLayershell.keyboardFocus: panel.leaving ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
        mask: panel.leaving ? passThrough : null
        property Region passThrough: Region {}

        // off the panel = outside: close (see control/Control.qml for why this is a full-screen layer)
        MouseArea { anchors.fill: parent; onClicked: Ui.close() }

        Component.onCompleted: Weather.watch()
        Component.onDestruction: Weather.unwatch()

        // the month shown: 0 = this one
        property int shift: 0
        readonly property date month: { const d = new Date(Time.now.getFullYear(), Time.now.getMonth() + shift, 1); return d; }
        readonly property var loc: Qt.locale("en_GB")

        Panel {
            id: panel
            leaving: !lazy.shown
            anchors.horizontalCenter: parent.horizontalCenter; y: Theme.barBottom ? parent.height - height - Theme.s2 : Theme.s2
            width: Theme.px(900)
            height: head.height + body.height
            clip: true
            focus: true
            Component.onCompleted: forceActiveFocus()
            MouseArea { anchors.fill: parent }       // clicks on the panel stay on the panel

            opacity: panel.gone ? 0 : 1
            transform: Translate { y: panel.gone ? (Theme.barBottom ? Theme.s2 : -Theme.s2) : 0; Behavior on y { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } } }
            Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }

            Keys.onPressed: ev => {
                if (ev.key === Qt.Key_Escape) Ui.close();
                else if (ev.key === Qt.Key_Left || ev.key === Qt.Key_PageUp) win.shift--;
                else if (ev.key === Qt.Key_Right || ev.key === Qt.Key_PageDown) win.shift++;
                else if (ev.key === Qt.Key_Home) win.shift = 0;
                else if (ev.key === Qt.Key_R) Weather.refresh();
                else return;
                ev.accepted = true;
            }

            // ── header: today · the place and when the weather was fetched
            Item {
                id: head
                width: parent.width; height: Theme.px(52)
                Row {
                    x: Theme.px(24); anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.px(10)
                    // the words type themselves as the panel drops (components/TypeOn, the OSD's way)
                    TypeOn { label: true; to: win.loc.toString(Time.now, "dddd"); delay: 60; step: 34 }
                    TypeOn { label: true; to: win.loc.toString(Time.now, "d MMMM yyyy"); color: Theme.ink2; delay: 240; step: 28 }
                }
                Row {
                    anchors { right: parent.right; rightMargin: Theme.px(24); verticalCenter: parent.verticalCenter }
                    spacing: Theme.px(10)
                    visible: !!Weather.place || Weather.status === "error"
                    // a failed update over an older answer: what happened, and a click to the city
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Weather.status === "error" && Weather.has
                        text: Weather.error + " ·"
                        color: errHit.containsMouse ? Theme.ink : Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.tSmall
                        MouseArea { id: errHit; anchors.fill: parent; anchors.margins: -Theme.s1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Ui.showSettings("/city") }
                    }
                    Icon { anchors.verticalCenter: parent.verticalCenter; visible: !!Weather.place; name: "map-pin"; size: 12; color: Theme.ink3 }
                    TypeOn {
                        anchors.verticalCenter: parent.verticalCenter
                        to: Weather.place ? Weather.place.name : ""; delay: 200; step: 30
                        color: placeHit.containsMouse ? Theme.ink : Theme.ink2; font: Qt.font({ family: Theme.fUi, pixelSize: Theme.tSmall })
                        MouseArea { id: placeHit; anchors.fill: parent; anchors.margins: -Theme.s1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Ui.showSettings("/city") }
                    }
                    TypeOn {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Weather.at > 0
                        to: "· " + (Weather.status === "loading" ? "updating" : Qt.formatTime(new Date(Weather.at), Prefs.clock24 ? "HH:mm" : "h:mm AP"))
                        delay: 380; step: 30
                        color: Theme.ink3; font: Qt.font({ family: Theme.fUi, pixelSize: Theme.tSmall })
                    }
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink4 }
            }

            // ── body: the month · the weather
            Item {
                id: body
                y: head.height
                width: parent.width
                height: Math.max(cal.implicitHeight, wx.implicitHeight)
                Month { id: cal; host: win; width: Theme.px(340); height: parent.height }
                Rectangle { x: cal.width; width: 1; height: parent.height; color: Theme.ink4 }
                WeatherView { id: wx; host: win; x: cal.width + 1; width: parent.width - x; height: parent.height }
            }
        }
    }
}
