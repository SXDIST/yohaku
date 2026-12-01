pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import qs
import qs.components
import qs.services

// A line of the notifications column: an app as a chapter (its icon in the margin, its name, how many; under the
// pointer "Clear" takes the count's place), or one notification under it: what it says, when, its body, its
// actions. A click does what the notification offers by default; × throws it away (written away too). `wiping` (Clear, Clear all)
// writes it away: a caret backspaces its words from the last to the first, what is not a word fades with them,
// the line keeps its height until the words are gone, then closes; `wiped` then.
Item {
    id: root
    required property var row                // {kind: "app", app, icon, ids} · {kind: "note", id, n}
    property bool current: false
    property real now: Date.now()
    signal activated()
    signal hovered()
    signal unhovered()                       // the pointer left it
    signal cleared()                         // its app's Clear: the column writes those away (wiping)
    signal thrown()                          // its ×: the column writes it away
    signal wipeBegan()
    signal wiped()
    property bool wiping: false
    property int wipeDelay: 0                // ms before the caret starts here (the column goes from the bottom up)
    property real held: 0                    // its height while it is written away
    onWipingChanged: if (wiping) wipe()
    Component.onCompleted: if (wiping) wipe()
    function wipe() {
        held = height;
        clearShown = clearShown;             // whichever of the count and Clear shows is the one written away
        wipeBegan();
        eraser.start(wipeDelay);
    }
    readonly property bool chapter: row.kind === "app"
    readonly property real indent: Theme.px(64)

    // focus, as one number 0…1 that everything lit follows (the fill, the line in the margin, the colours): it comes
    // quickly with the emphasized ease and goes a little slower, so the pointer leaves a short trail
    property real glow: 0
    states: State { name: "lit"; when: root.current; PropertyChanges { target: root; glow: 1 } }
    transitions: [
        Transition { to: "lit"; NumberAnimation { property: "glow"; duration: Theme.mFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } },
        Transition { from: "lit"; NumberAnimation { property: "glow"; duration: Theme.mBase; easing.type: Easing.OutCubic } }
    ]
    function mix(a, b) { return Qt.rgba(a.r + (b.r - a.r) * glow, a.g + (b.g - a.g) * glow, a.b + (b.b - a.b) * glow, a.a + (b.a - a.a) * glow); }
    readonly property var n: chapter ? null : row.n
    readonly property bool critical: !!n && n.urgency === NotificationUrgency.Critical
    readonly property var buttons: n ? Array.from(n.actions).filter(a => a.identifier !== "default") : []
    readonly property bool canOpen: !!n && Array.from(n.actions).some(a => a.identifier === "default")

    implicitHeight: held > 0 ? held : chapter ? Theme.px(row.first ? 40 : 52) : note.implicitHeight + Theme.px(20)

    Unwrite {
        id: eraser
        z: 1
        texts: root.chapter ? [countText, clearApp, appName] : [bodyText, stamp, summary]
        onDone: fold.start()
    }
    // its words gone, the empty line closes, so what is under it moves up instead of jumping when it goes
    SequentialAnimation {
        id: fold
        PropertyAction { target: root; property: "clip"; value: true }
        NumberAnimation { target: root; property: "held"; to: 0.01; duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph }
        ScriptAction { script: root.wiped() }
    }

    function when(t) {
        if (!t) return "";
        const d = new Date(t), day = new Date(now); day.setHours(0, 0, 0, 0);
        if (t >= day.getTime()) return Qt.formatTime(d, Prefs.clock24 ? "HH:mm" : "h:mm AP");
        if (t >= day.getTime() - 6 * 86400000) return Qt.locale("en_GB").toString(d, "ddd");
        return Qt.locale("en_GB").toString(d, "d MMM");
    }

    // ── chapter: the app
    AppIcon {
        visible: root.chapter && ready
        x: root.indent - Theme.px(40); anchors { bottom: parent.bottom; bottomMargin: Theme.px(8) }
        width: Theme.px(18); height: width
        icon: root.chapter ? root.row.icon || "" : ""
        opacity: root.wiping ? 0 : 0.6
        Behavior on opacity { NumberAnimation { duration: Math.round(eraser.most * Theme._m); easing.type: Easing.InCubic } }
    }
    Text {
        id: appName
        visible: root.chapter
        x: root.indent; anchors { baseline: parent.bottom; baselineOffset: -Theme.px(9) }
        width: parent.width - x - Theme.px(100); elide: Text.ElideRight
        text: root.chapter ? root.row.app : ""
        color: Theme.ink2
        font.family: Theme.fDisplay; font.pixelSize: Theme.px(17); font.italic: true; font.weight: Font.Light
    }
    // under the pointer Clear takes the count's place (held as it is while the line is written away)
    property bool clearShown: chapHit.containsMouse
    Text {
        id: countText
        visible: root.chapter && !root.clearShown
        anchors { right: parent.right; rightMargin: Theme.px(28); baseline: parent.bottom; baselineOffset: -Theme.px(9) }
        text: root.chapter ? root.row.ids.length : ""
        color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tLabel
    }
    Text {
        id: clearApp
        visible: root.chapter && root.clearShown
        anchors { right: parent.right; rightMargin: Theme.px(28); baseline: parent.bottom; baselineOffset: -Theme.px(9) }
        text: "Clear"
        color: clearHit.containsMouse ? Theme.ink : Theme.ink2
        font.family: Theme.fUi; font.pixelSize: Theme.tSmall
        Rectangle { anchors.top: parent.bottom; anchors.topMargin: Theme.px(3); width: parent.width; height: 1; color: Theme.ink3; visible: clearHit.containsMouse }
    }
    MouseArea {
        id: chapHit
        anchors.fill: parent
        visible: root.chapter
        hoverEnabled: true
        MouseArea {
            id: clearHit
            x: clearApp.x - Theme.px(8); y: clearApp.y - Theme.px(8); width: clearApp.width + Theme.px(16); height: clearApp.height + Theme.px(16)
            enabled: !root.wiping
            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: root.cleared()
        }
    }

    // ── a notification
    Rectangle { anchors.fill: parent; visible: !root.chapter && opacity > 0; color: hit.pressed ? Theme.press : Theme.hover; opacity: hit.pressed ? 1 : root.glow }
    // the line in the margin grows from its middle
    Rectangle {
        visible: !root.chapter && root.glow > 0
        x: root.indent - Theme.px(14); width: 1; height: parent.height; color: Theme.ink
        opacity: root.glow
        transform: Scale { origin.y: root.height / 2; yScale: 0.3 + 0.7 * root.glow }
    }
    // critical: a mark in the margin, in the signal colour
    Rectangle { visible: root.critical; opacity: root.wiping ? 0 : 1; Behavior on opacity { NumberAnimation { duration: Theme.mSlow } }
        x: root.indent - Theme.px(33); y: Theme.px(16); width: Theme.px(4); height: width; color: Theme.signal }
    MouseArea {
        id: hit
        anchors.fill: parent
        visible: !root.chapter
        enabled: !root.wiping
        hoverEnabled: true
        cursorShape: root.canOpen ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPositionChanged: root.hovered()
        onExited: root.unhovered()
        onEntered: root.hovered()
        onClicked: root.activated()
    }
    Column {
        id: note
        visible: !root.chapter
        x: root.indent; y: Theme.px(10)
        width: parent.width - x - Theme.px(28)
        spacing: Theme.px(4)
        Item {
            width: parent.width; height: summary.implicitHeight
            Text {
                id: summary
                width: parent.width - stamp.width - Theme.px(12); elide: Text.ElideRight
                text: root.n ? root.n.summary : ""
                textFormat: Text.PlainText
                color: root.critical ? Theme.signal : Theme.ink
                font.family: Theme.fUi; font.pixelSize: Theme.px(13); font.weight: Font.Medium
            }
            Text {
                id: stamp
                anchors { right: parent.right; baseline: summary.baseline }
                // the time gives way to × as the row lights
                opacity: xHit.containsMouse ? 0 : 1 - root.glow
                text: root.n ? root.when(Notifs.time(root.row.id)) : ""
                color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tLabel
                renderType: Text.NativeRendering
            }
            Text {
                anchors { right: parent.right; baseline: summary.baseline }
                visible: root.glow > 0 || xHit.containsMouse
                opacity: xHit.containsMouse ? 1 : root.glow
                text: "×"; color: xHit.containsMouse ? Theme.ink : Theme.ink3
                font.family: Theme.fMono; font.pixelSize: Theme.px(15)
                MouseArea { id: xHit; anchors.fill: parent; anchors.margins: -Theme.px(8); enabled: !root.wiping; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.thrown() }
            }
        }
        Text {
            id: bodyText
            visible: text !== ""
            width: parent.width
            text: root.n ? root.n.body.trim() : ""
            textFormat: Text.PlainText
            wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
            lineHeight: 1.3
            color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
        }
        // its actions, as words
        Flow {
            visible: root.buttons.length > 0
            width: parent.width
            opacity: root.wiping ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
            topPadding: Theme.px(4)
            spacing: Theme.px(16)
            Repeater {
                model: root.buttons
                Text {
                    id: act
                    required property var modelData
                    text: modelData.text
                    color: actHit.containsMouse ? Theme.ink : Theme.ink2
                    font.family: Theme.fUi; font.pixelSize: Theme.tSmall
                    Rectangle { anchors.top: parent.bottom; anchors.topMargin: Theme.px(2); width: parent.width; height: 1; color: actHit.containsMouse ? Theme.ink2 : Theme.ink4 }
                    MouseArea { id: actHit; anchors.fill: parent; anchors.margins: -Theme.px(6); hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { act.modelData.invoke(); Ui.close(); } }
                }
            }
        }
    }
}
