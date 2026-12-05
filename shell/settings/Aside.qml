pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import qs.services

// Settings: the panel beside the sheet for one thing of a page (a game of Settings → Games). Settings.qml
// places it and moves the sheet aside; this draws what Ui.settingsAside gives: its `aside` (title, a line,
// an icon, how many settings are its own and a way back, buttons) and `asideGroups` (rows, as a page's).
// It keeps the last thing while it slides away; another thing fades in over the same panel.
Rectangle {
    id: root
    property Item home                       // where the keyboard goes back to (the sheet's body)
    readonly property QtObject src: Ui.settingsAside
    // the last shown, kept while the panel leaves
    property var head: null
    property var groups: []
    property bool armed: false
    Timer { id: disarm; interval: 3500; onTriggered: root.armed = false }
    // the head follows every change; the rows only when they themselves change (a new array would build every
    // row again and close a list open in one of them)
    function take() {
        if (!src || !src.aside) return;
        const k = src.aside.key, again = head && head.key === k;
        head = src.aside;
        if (!again) { groups = src.asideGroups; flick.contentY = 0; armed = false; enter.restart(); }
    }
    Connections { target: root.src; ignoreUnknownSignals: true
        function onAsideChanged() { root.take(); }
        function onAsideGroupsChanged() { if (root.src.aside) root.groups = root.src.asideGroups; } }
    onSrcChanged: take()
    Component.onCompleted: take()

    color: Theme.base
    border.width: Theme.hair; border.color: Theme.ink4
    // clicks stay here (not the scrim's, which closes Settings); a click on empty space takes the keyboard back
    MouseArea { anchors.fill: parent; onPressed: if (root.home) root.home.forceActiveFocus() }
    Ticks {}
    Grain { opacity: 0.06 }

    Item {
        id: page
        anchors.fill: parent; anchors.margins: Theme.hair
        property real lift: 0
        transform: Translate { y: page.lift }
        ParallelAnimation {
            id: enter
            NumberAnimation { target: page; property: "opacity"; from: 0; to: 1; duration: Theme.mBase; easing.type: Easing.OutCubic }
            NumberAnimation { target: page; property: "lift"; from: Theme.px(8); to: 0; duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph }
        }

        // ── the head: icon, name, what it does differently, its buttons ──
        Item {
            id: top
            x: Theme.px(40); y: Theme.px(34)
            width: parent.width - Theme.px(80); height: buttons.y + buttons.height
            Image {
                id: icon
                visible: !!(root.head && root.head.icon) && status === Image.Ready
                width: Theme.px(44); height: width
                source: root.head && root.head.icon ? "file://" + root.head.icon : ""
                sourceSize: Qt.size(Theme.px(88), Theme.px(88))
                fillMode: Image.PreserveAspectFit; smooth: true; asynchronous: true
            }
            Column {
                id: names
                x: icon.visible ? icon.width + Theme.px(16) : 0
                width: parent.width - x - close.width - Theme.px(16)
                spacing: Theme.px(6)
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: root.head ? root.head.title : ""
                    color: Theme.ink; font.family: Theme.fDisplay; font.weight: Font.Light; font.pixelSize: Theme.px(30)
                }
                Text {
                    width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight
                    text: root.head ? root.head.sub : ""
                    color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(13); lineHeight: 1.1
                }
            }
            IconButton {
                id: close
                anchors.right: parent.right; y: Theme.px(8)
                name: "x"; size: 16; color: Theme.ink3
                onClicked: Ui.settingsAside = null
            }
            Row {
                id: buttons
                y: Math.max(names.height, icon.visible ? icon.height : 0) + Theme.px(20)
                spacing: Theme.px(8)
                Repeater {
                    model: root.head ? root.head.buttons || [] : []
                    TextButton {
                        required property var modelData
                        required property int index
                        text: modelData[0]
                        quiet: index > 0
                        onClicked: modelData[1](Run, Probe, Prefs)
                    }
                }
            }
        }
        // how many settings are its own, and back to every game's (a second click, one step for Ctrl Z)
        Item {
            id: own
            x: top.x; anchors.top: top.bottom; anchors.topMargin: Theme.px(18)
            width: top.width; height: Theme.px(30)
            Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
            Label {
                anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: Theme.px(2)
                text: !root.head || !root.head.own ? "Everything as every game" : root.head.own === 1 ? "1 setting of its own" : root.head.own + " settings of its own"
            }
            Text {
                visible: !!(root.head && root.head.own)
                anchors { right: parent.right; verticalCenter: parent.verticalCenter; verticalCenterOffset: Theme.px(2) }
                text: root.armed ? "Sure? Click again" : "As every game"
                color: resetHit.containsMouse || root.armed ? Theme.ink : Theme.ink3
                font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
                Behavior on color { ColorAnimation { duration: Theme.mFast } }
                MouseArea {
                    id: resetHit; anchors.fill: parent; anchors.margins: -Theme.px(6); hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (!root.armed) { root.armed = true; disarm.restart(); return; }
                        root.armed = false;
                        root.head.reset();
                    }
                }
            }
        }

        // ── its rows ─────────────────────────────────────────────────────
        Scroll {
            id: flick
            anchors { top: own.bottom; bottom: parent.bottom; left: parent.left; right: parent.right }
            contentHeight: rows.implicitHeight + Theme.px(60)
            clip: true
            Column {
                id: rows
                x: Theme.px(40); y: Theme.px(14)
                width: flick.width - Theme.px(80)
                Repeater {
                    model: root.groups
                    SetGroup {
                        required property var modelData
                        required property int index
                        width: rows.width
                        number: index
                        group: modelData
                        typeIn: false
                    }
                }
            }
        }
        Rectangle {     // the rows fade out at the bottom
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: Theme.px(60)
            gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: Theme.base } }
        }
    }
}
