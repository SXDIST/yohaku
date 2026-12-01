pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

// A line of the notifications column: an app as a chapter (its icon in the margin, its name, how many; under the
// pointer "Clear" takes the count's place), or one notification under it: what it says, when, its body, its
// actions. A click does what the notification offers by default; × throws it away.
//
// Its words come from the column's model, copied when the notification arrived, so a line still has them while it
// goes after its notification is gone. A line that comes while the column is open grows in. `leave` (set by the
// column) sends it away: at `leave.at` a caret backspaces its words from the last to the first, the line keeps its
// height until they are gone, then closes, and `gone` tells the column it may drop it. A quick leave (its
// notification went by itself) or one that comes too late (the line was made again halfway, scrolled back into
// view) only fades and closes. Whatever happens to it, the column's watchdog drops it in the end.
Item {
    id: root
    required property string key
    required property string kind            // "app" | "note"
    required property string app
    required property string icon
    required property int nid
    required property string summary
    required property string body
    required property bool critical
    required property real stamp             // ms since epoch, when it arrived
    required property int count              // a chapter: how many it holds
    required property bool first             // the first chapter (less room above it)
    required property real born              // when it came into the open column (0: it was there when it opened)
    property bool current: false
    property real now: Date.now()
    property var leave: null                 // {at, quick} while it goes (the column's `leaving`)
    signal activated()
    signal hovered()
    signal unhovered()                       // the pointer left it
    signal cleared()                         // its app's Clear
    signal thrown()                          // its ×
    signal gone()                            // closed: the column may drop it

    readonly property bool chapter: kind === "app"
    readonly property bool leaving: !!leave
    readonly property real indent: Theme.px(64)
    readonly property var n: chapter ? null : Notifs.get(nid)       // for its actions; null once it is gone
    readonly property var buttons: n ? Array.from(n.actions).filter(a => a.identifier !== "default") : []
    readonly property bool canOpen: !!n && Array.from(n.actions).some(a => a.identifier === "default")

    // ── height: what it needs, frozen while its words go, times how open it is
    property real lead: Theme.px(first ? 40 : 52)
    Behavior on lead { enabled: !root.leaving; NumberAnimation { duration: Theme.mSlow; easing.type: Easing.InOutCubic } }
    readonly property real natural: chapter ? lead : note.implicitHeight + Theme.px(20)
    property real held: 0
    property real open: 1                    // 0 closed … 1 open
    implicitHeight: Math.max(0, (leaving ? held : natural) * open)
    clip: open < 1

    Component.onCompleted: {
        if (born > 0 && Date.now() - born < 400 && Theme._m > 0 && !leaving) { open = 0; face.opacity = 0; grow.start(); }
        if (leaving) go();
    }
    onLeaveChanged: if (leave) go()
    property bool going: false
    function go() {
        if (going) return;
        going = true;
        grow.stop();
        held = natural;
        clearShown = clearShown;             // whichever of the count and Clear shows is the one written away
        const late = Date.now() > leave.at + 120;
        if (leave.quick || late || Theme._m === 0 || open < 1) { fold.start(); return; }
        try { eraser.start(Math.max(0, leave.at - Date.now())); }
        catch (e) { console.warn("InboxRow:", e); fold.start(); }       // whatever breaks, it still goes smoothly
    }
    ParallelAnimation {
        id: grow
        NumberAnimation { target: root; property: "open"; to: 1; duration: Theme.mSlow; easing.type: Easing.InOutCubic }
        SequentialAnimation {
            PauseAnimation { duration: Theme.mFast }
            NumberAnimation { target: face; property: "opacity"; to: 1; duration: Theme.mBase; easing.type: Easing.OutCubic }
        }
    }
    Unwrite {
        id: eraser
        z: 1
        texts: root.chapter ? [countText, clearApp, appName] : [bodyText, stamp, summaryText]
        onDone: fold.start()
    }
    // its words gone (or never written away), the line closes, so what is under it moves up instead of jumping
    SequentialAnimation {
        id: fold
        ParallelAnimation {
            NumberAnimation { target: face; property: "opacity"; to: 0; duration: Theme.mBase; easing.type: Easing.OutCubic }
            NumberAnimation { target: root; property: "open"; to: 0; duration: Math.round(320 * Theme._m); easing.type: Easing.InOutCubic }
        }
        ScriptAction { script: root.gone() }
    }

    // focus, as one number 0…1 that everything lit follows (the fill, the line in the margin, the colours): it comes
    // quickly with the emphasized ease and goes a little slower, so the pointer leaves a short trail
    property real glow: 0
    states: State { name: "lit"; when: root.current && !root.leaving; PropertyChanges { target: root; glow: 1 } }
    transitions: [
        Transition { to: "lit"; NumberAnimation { property: "glow"; duration: Theme.mFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } },
        Transition { from: "lit"; NumberAnimation { property: "glow"; duration: Theme.mBase; easing.type: Easing.OutCubic } }
    ]

    function when(t) {
        if (!t) return "";
        const d = new Date(t), day = new Date(now); day.setHours(0, 0, 0, 0);
        if (t >= day.getTime()) return Qt.formatTime(d, Prefs.clock24 ? "HH:mm" : "h:mm AP");
        if (t >= day.getTime() - 6 * 86400000) return Qt.locale("en_GB").toString(d, "ddd");
        return Qt.locale("en_GB").toString(d, "d MMM");
    }

    Item {
        id: face
        width: parent.width; height: root.held > 0 ? root.held : root.natural

        // ── chapter: the app
        AppIcon {
            visible: root.chapter && ready
            x: root.indent - Theme.px(40); anchors { bottom: parent.bottom; bottomMargin: Theme.px(8) }
            width: Theme.px(18); height: width
            icon: root.chapter ? root.icon : ""
            opacity: root.leaving ? 0 : 0.6
            Behavior on opacity { NumberAnimation { duration: Math.round(eraser.most * Theme._m); easing.type: Easing.InCubic } }
        }
        Text {
            id: appName
            visible: root.chapter
            x: root.indent; anchors { baseline: parent.bottom; baselineOffset: -Theme.px(9) }
            width: parent.width - x - Theme.px(100); elide: Text.ElideRight
            text: root.chapter ? root.app : ""
            color: Theme.ink2
            font.family: Theme.fDisplay; font.pixelSize: Theme.px(17); font.italic: true; font.weight: Font.Light
        }
        // under the pointer Clear takes the count's place (held as it is while the line is written away)
        Text {
            id: countText
            visible: root.chapter && !root.clearShown
            anchors { right: parent.right; rightMargin: Theme.px(28); baseline: parent.bottom; baselineOffset: -Theme.px(9) }
            text: root.chapter ? root.count : ""
            color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tLabel
        }
        Text {
            id: clearApp
            visible: root.chapter && root.clearShown
            anchors { right: parent.right; rightMargin: Theme.px(28); baseline: parent.bottom; baselineOffset: -Theme.px(9) }
            text: "Clear"
            color: clearHit.containsMouse ? Theme.ink : Theme.ink2
            font.family: Theme.fUi; font.pixelSize: Theme.tSmall
            Rectangle { anchors.top: parent.bottom; anchors.topMargin: Theme.px(3); width: parent.width; height: 1; color: Theme.ink3; visible: clearHit.containsMouse && !root.leaving }
        }
        MouseArea {
            id: chapHit
            anchors.fill: parent
            visible: root.chapter
            hoverEnabled: true
            MouseArea {
                id: clearHit
                x: clearApp.x - Theme.px(8); y: clearApp.y - Theme.px(8); width: clearApp.width + Theme.px(16); height: clearApp.height + Theme.px(16)
                enabled: !root.leaving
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
            transform: Scale { origin.y: face.height / 2; yScale: 0.3 + 0.7 * root.glow }
        }
        // critical: a mark in the margin, in the signal colour
        Rectangle { visible: root.critical; opacity: root.leaving ? 0 : 1; Behavior on opacity { NumberAnimation { duration: Theme.mSlow } }
            x: root.indent - Theme.px(33); y: Theme.px(16); width: Theme.px(4); height: width; color: Theme.signal }
        MouseArea {
            id: hit
            anchors.fill: parent
            visible: !root.chapter
            enabled: !root.leaving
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
                width: parent.width; height: summaryText.implicitHeight
                Text {
                    id: summaryText
                    width: parent.width - stamp.width - Theme.px(12); elide: Text.ElideRight
                    text: root.chapter ? "" : root.summary
                    textFormat: Text.PlainText
                    color: root.critical ? Theme.signal : Theme.ink
                    font.family: Theme.fUi; font.pixelSize: Theme.px(13); font.weight: Font.Medium
                }
                Text {
                    id: stamp
                    anchors { right: parent.right; baseline: summaryText.baseline }
                    // the time gives way to × as the row lights
                    opacity: xHit.containsMouse ? 0 : 1 - root.glow
                    text: root.chapter ? "" : root.when(root.stamp)
                    color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tLabel
                    renderType: Text.NativeRendering
                }
                Text {
                    anchors { right: parent.right; baseline: summaryText.baseline }
                    visible: root.glow > 0 || xHit.containsMouse
                    opacity: root.leaving ? 0 : xHit.containsMouse ? 1 : root.glow
                    text: "×"; color: xHit.containsMouse ? Theme.ink : Theme.ink3
                    font.family: Theme.fMono; font.pixelSize: Theme.px(15)
                    MouseArea { id: xHit; anchors.fill: parent; anchors.margins: -Theme.px(8); enabled: !root.leaving; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.thrown() }
                }
            }
            Text {
                id: bodyText
                visible: text !== ""
                width: parent.width
                text: root.chapter ? "" : root.body
                textFormat: Text.PlainText
                wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
                lineHeight: 1.3
                color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
            }
            // its actions, as words
            Flow {
                visible: root.buttons.length > 0
                width: parent.width
                opacity: root.leaving ? 0 : 1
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
                        MouseArea { id: actHit; anchors.fill: parent; anchors.margins: -Theme.px(6); enabled: !root.leaving; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { act.modelData.invoke(); Ui.close(); } }
                    }
                }
            }
        }
    }
    property bool clearShown: chapHit.containsMouse
}
