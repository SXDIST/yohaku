pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.services

// Settings → Notifications: the screen in small, at its real proportions. Cards stack in the chosen corner
// (a click on another corner moves them there),
// as many as "At once" lets, each with the hairline that runs out in "Stay on screen" (none when they stay
// until closed); the rest wait, counted at the bell. Do not disturb leaves only the dot on the bell (and an
// urgent card, if those come through). The on-screen display blinks at the bottom for "For".
Item {
    id: root
    width: parent ? parent.width : 0
    implicitHeight: frame.height + Theme.px(34)

    readonly property real aspect: Screen.width > 0 && Screen.height > 0 ? Screen.width / Screen.height : 16 / 9
    readonly property real k: (frame.width - 2) / (Screen.width > 0 ? Screen.width : 2560)
    readonly property int arrived: 5                       // the sample: five notifications came in
    readonly property int shown: Prefs.dnd ? (Prefs.notifCritical ? 1 : 0) : Math.min(arrived, Prefs.notifMax)
    readonly property int waiting: arrived - shown
    function s(v) { return Math.max(1, Math.round(v * k)); }

    Rectangle {
        id: frame
        y: Theme.px(4)
        width: parent.width; height: Math.round(width / root.aspect)
        color: "transparent"; border.width: 1; border.color: Theme.ink4
        clip: true

        // the bar, with the bell at its right end (a dot while something waits)
        Rectangle {
            id: bar
            x: 1; y: Theme.barBottom ? parent.height - 1 - height : 1; width: parent.width - 2
            height: Math.max(Theme.px(5), root.s(Theme.barH))
            color: Theme.ink5
            Rectangle {
                anchors { right: parent.right; rightMargin: Theme.px(6); verticalCenter: parent.verticalCenter }
                width: Theme.px(3); height: width; radius: width / 2
                color: Theme.ink; visible: root.waiting > 0 && Prefs.dnd
            }
        }
        // the corners answer the pointer: a click puts the cards there
        Repeater {
            model: [["top-left", 0, 0], ["top-right", 1, 0], ["bottom-left", 0, 1], ["bottom-right", 1, 1]]
            Rectangle {
                id: quad
                required property var modelData
                x: 1 + modelData[1] * (frame.width - 2) / 2; y: 1 + modelData[2] * (frame.height - 2) / 2
                width: (frame.width - 2) / 2; height: (frame.height - 2) / 2
                color: qHit.containsMouse && Prefs.notifPos !== modelData[0] ? Theme.hover : "transparent"
                Behavior on color { ColorAnimation { duration: Theme.mFast } }
                MouseArea {
                    id: qHit
                    anchors.fill: parent; hoverEnabled: true
                    cursorShape: Prefs.notifPos === quad.modelData[0] ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onClicked: Edits.set("notifPos", quad.modelData[0], "Corner")
                }
            }
        }
        // cards
        Column {
            id: stack
            readonly property bool atLeft: Prefs.notifPos.indexOf("left") >= 0
            readonly property bool atBottom: Prefs.notifPos.indexOf("bottom") >= 0
            readonly property real yTop: (Theme.barBottom ? 1 : bar.height + 1) + root.s(Theme.s4)
            readonly property real yBottom: parent.height - 1 - (Theme.barBottom ? bar.height : 0) - root.s(Theme.s4)
            x: atLeft ? 1 + root.s(Theme.s4) : parent.width - 1 - width - root.s(Theme.s4)
            y: atBottom ? yBottom - height : yTop
            Behavior on x { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
            width: root.s(400)
            spacing: Math.max(2, root.s(Theme.s2))
            Repeater {
                model: root.shown
                Rectangle {
                    id: card
                    required property int index
                    readonly property bool urgent: Prefs.dnd
                    width: parent.width; height: Math.max(Theme.px(14), root.s(84))
                    color: Theme.base; border.width: 1; border.color: urgent ? Theme.signal : Theme.ink4
                    opacity: 0
                    Component.onCompleted: opacity = 1
                    Behavior on opacity { NumberAnimation { duration: Theme.mBase } }
                    Column {
                        x: Theme.px(4); y: Theme.px(4); spacing: Theme.px(3)
                        Rectangle { width: card.width * 0.4; height: 1; color: Theme.ink3 }
                        Rectangle { width: card.width * 0.7; height: 1; color: Theme.ink4 }
                    }
                    // the timer runs out along the bottom edge; urgent ones and "until closed" have none
                    Rectangle {
                        id: timer
                        visible: !card.urgent && Prefs.notifTimeout > 0
                        anchors.bottom: parent.bottom; x: 1; height: 1; color: Theme.ink
                        property real f: 1
                        width: (card.width - 2) * f
                        NumberAnimation on f {
                            running: timer.visible; loops: Animation.Infinite
                            from: 1; to: 0; duration: Math.max(1, Prefs.notifTimeout) * 1000
                        }
                    }
                }
            }
        }
        // the on-screen display, now and then
        Rectangle {
            id: osd
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - 1 - height - root.s(Theme.s8) - (Theme.barBottom ? bar.height : 0)
            width: root.s(380); height: Math.max(Theme.px(8), root.s(54))
            color: Theme.base; border.width: 1; border.color: Theme.ink4
            visible: Prefs.osd
            opacity: 0
            Rectangle { x: Theme.px(4); anchors.verticalCenter: parent.verticalCenter; width: (parent.width - Theme.px(8)) * 0.64; height: 1; color: Theme.ink }
            SequentialAnimation on opacity {
                running: Prefs.osd; loops: Animation.Infinite
                PauseAnimation { duration: 1200 }
                NumberAnimation { to: 1; duration: Theme.mFast }
                PauseAnimation { duration: Prefs.osdMs }
                NumberAnimation { to: 0; duration: Theme.mBase }
            }
        }
    }
    Text {
        anchors { top: frame.bottom; topMargin: Theme.px(8) }
        text: Prefs.dnd ? (Prefs.notifCritical ? "Do not disturb: only urgent ones" : "Do not disturb: all wait in the list")
                        : root.shown + " on screen · " + root.waiting + " waiting"
        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(11.5)
    }
    Text {
        anchors { top: frame.bottom; topMargin: Theme.px(8); right: parent.right }
        text: Prefs.notifTimeout > 0 ? Prefs.notifTimeout + " s each" : "until closed"
        color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11)
    }
}
