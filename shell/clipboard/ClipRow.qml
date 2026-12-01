pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import qs.services
import "clip.js" as C

// A line of the clipboard's list: a chapter (Pinned, Today, Yesterday…, its count at the right), or one entry:
// its number (Ctrl+1…9 for the first nine), what it is (a picture's thumbnail, a colour's swatch, else the kind's
// icon), its first line with the query underlined, where it came from and how long it is, when. Pinned ones carry
// the pin; under the pointer the time gives way to the pin and ×. `wiping` writes it away as the notifications
// column does: a caret backspaces its words, the empty line closes, then `wiped`.
Item {
    id: root
    property var it: null                   // the entry (index.json), or null for a chapter
    property string head: ""                // a chapter's name
    property int many: 0                    // … and how many it holds
    property bool lead: false               // the first line of the list (a chapter there sits closer)
    property int number: 0                  // 1…: its place among the entries
    property bool current: false
    property bool now: false                // the newest entry: what the clipboard holds
    property var words: []
    property real clock: Date.now()
    property string dir: ""
    property string app: ""                 // the app it came from, by name
    property bool pinned: false
    signal activated()
    signal hovered(point p)                 // the pointer moved over it (in window coordinates)
    signal unhovered()
    signal pinClicked()
    signal thrown()
    signal wipeBegan()
    signal wiped()
    property bool wiping: false
    property int wipeDelay: 0
    property real held: 0
    onWipingChanged: if (wiping) wipe()
    Component.onCompleted: if (wiping) wipe()
    function wipe() {
        held = height;
        wipeBegan();
        eraser.start(wipeDelay);
    }

    readonly property bool chapter: !it
    readonly property string kind: it ? C.kindOf(it) : ""
    readonly property var swatch: kind === "colour" ? C.colour(it.text) : null
    readonly property real indent: Theme.px(28 + 30 + 14 + 32 + 16)
    implicitHeight: held > 0 ? held : chapter ? Theme.px(lead ? 36 : 50) : Theme.px(60)

    // focus as one number 0…1 (the fill, the bar at the edge, the colours), quick in, a little slower out
    property real glow: 0
    states: State { name: "lit"; when: root.current && !root.wiping; PropertyChanges { target: root; glow: 1 } }
    transitions: [
        Transition { to: "lit"; NumberAnimation { property: "glow"; duration: Theme.mFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } },
        Transition { from: "lit"; NumberAnimation { property: "glow"; duration: Theme.mBase; easing.type: Easing.OutCubic } }
    ]

    Unwrite {
        id: eraser
        z: 1
        texts: root.chapter ? [countText, chapName] : [stamp, sub, main]
        onDone: fold.start()
    }
    SequentialAnimation {
        id: fold
        PropertyAction { target: root; property: "clip"; value: true }
        NumberAnimation { target: root; property: "held"; to: 0.01; duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph }
        ScriptAction { script: root.wiped() }
    }

    // ── a chapter
    Text {
        id: chapName
        visible: root.chapter
        x: Theme.px(28); anchors { baseline: parent.bottom; baselineOffset: -Theme.px(10) }
        text: root.head
        color: Theme.ink2
        font.family: Theme.fDisplay; font.pixelSize: Theme.px(17); font.italic: true; font.weight: Font.Light
    }
    Icon {
        visible: root.chapter && root.head === "Pinned"
        x: chapName.x + chapName.implicitWidth + Theme.px(10); anchors { bottom: chapName.baseline; bottomMargin: -Theme.px(1) }
        name: "pin"; size: Theme.px(12); color: Theme.ink3
        opacity: root.wiping ? 0 : 1
    }
    Text {
        id: countText
        visible: root.chapter
        anchors { right: parent.right; rightMargin: Theme.px(28); baseline: parent.bottom; baselineOffset: -Theme.px(10) }
        text: root.chapter ? String(root.many) : ""
        color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tLabel
        renderType: Text.NativeRendering
    }
    Rectangle { visible: root.chapter && !root.lead; width: parent.width - Theme.px(56); x: Theme.px(28); height: 1; color: Theme.ink5 }

    // ── an entry
    Rectangle { anchors.fill: parent; visible: !root.chapter && opacity > 0; color: hit.pressed ? Theme.press : Theme.hover; opacity: hit.pressed ? 1 : root.glow }
    Rectangle {
        visible: !root.chapter && root.glow > 0
        width: 2; height: parent.height; color: Theme.ink
        opacity: root.glow
        transform: Scale { origin.y: root.height / 2; yScale: 0.3 + 0.7 * root.glow }
    }
    MouseArea {
        id: hit
        anchors.fill: parent
        visible: !root.chapter
        enabled: !root.wiping
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onPositionChanged: m => root.hovered(mapToItem(null, m.x, m.y))
        onExited: root.unhovered()
        // a middle click pins, as a pin pressed in
        onClicked: m => { if (m.button === Qt.MiddleButton) root.pinClicked(); else root.activated(); }
    }
    Text {
        visible: !root.chapter
        x: Theme.px(28); y: info.y + main.baselineOffset - baselineOffset
        text: String(root.number).padStart(2, "0")
        color: root.current ? Theme.ink2 : Theme.ink3
        opacity: root.wiping ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Theme.mBase } }
        font.family: Theme.fMono; font.pixelSize: Theme.tLabel
        renderType: Text.NativeRendering
    }
    // what it is: a picture's thumbnail, a colour's swatch, the kind's icon
    Item {
        id: glyph
        visible: !root.chapter
        x: Theme.px(28 + 30 + 14); anchors.verticalCenter: parent.verticalCenter
        width: Theme.px(32); height: width
        opacity: root.wiping ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Math.round(eraser.most * Theme._m); easing.type: Easing.InCubic } }
        Image {
            id: thumb
            anchors.fill: parent
            visible: root.kind === "image" && status === Image.Ready
            source: root.kind === "image" && root.dir ? "file://" + root.dir + "/" + (root.it.thumb || root.it.file) : ""
            sourceSize: Qt.size(Theme.px(64), Theme.px(64))
            fillMode: Image.PreserveAspectCrop
            asynchronous: true; smooth: true; cache: false
            opacity: root.current ? 1 : 0.75
            Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
        }
        Rectangle {
            anchors.fill: parent
            visible: !!root.swatch
            color: root.swatch ? Qt.rgba(root.swatch[0], root.swatch[1], root.swatch[2], 1) : "transparent"
            border.width: 1; border.color: Theme.ink4
        }
        Rectangle { anchors.fill: parent; visible: thumb.visible; color: "transparent"; border.width: 1; border.color: Theme.ink4 }
        Icon {
            anchors.centerIn: parent
            visible: !thumb.visible && !root.swatch
            name: C.ICON[root.kind] || "type"; size: Theme.px(18)
            color: root.current ? Theme.ink : Theme.ink3
            Behavior on color { ColorAnimation { duration: Theme.mFast } }
        }
    }
    Column {
        id: info
        visible: !root.chapter
        x: root.indent; anchors.verticalCenter: parent.verticalCenter
        width: parent.width - x - tail.width - Theme.px(28 + 16)
        spacing: Theme.px(4)
        Text {
            id: main
            width: parent.width
            text: root.it ? C.highlight(C.line(root.it), root.words) : ""
            textFormat: Text.StyledText
            elide: Text.ElideRight
            color: Theme.ink
            font.family: root.kind === "code" || root.kind === "path" || root.kind === "colour" || root.kind === "number" ? Theme.fMono : Theme.fUi
            font.pixelSize: root.kind === "code" || root.kind === "path" || root.kind === "colour" || root.kind === "number" ? Theme.px(13) : Theme.px(14)
        }
        Text {
            id: sub
            width: parent.width
            elide: Text.ElideRight
            color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
            text: {
                const it = root.it;
                if (!it) return "";
                const out = [];
                if (root.now) out.push("on the clipboard");
                if (root.app) out.push("from " + root.app);
                if (it.kind === "image") out.push(C.bytes(it.bytes || 0));
                else if (it.lines > 1) out.push(C.count(it.lines, "line", "lines"));
                else if (root.kind === "text") out.push(C.count(it.chars, "character", "characters"));
                else out.push(C.WORD[root.kind].toLowerCase());
                return out.join(" · ");
            }
        }
    }
    // the time; under the pointer (or chosen) the pin and × take its place
    Item {
        id: tail
        visible: !root.chapter
        anchors { right: parent.right; rightMargin: Theme.px(28); verticalCenter: parent.verticalCenter }
        width: Theme.px(64); height: parent.height
        Text {
            id: stamp
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            opacity: 1 - root.glow
            text: root.it ? C.when(root.it.at, root.clock, Prefs.clock24) : ""
            color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tLabel
            renderType: Text.NativeRendering
        }
        // a pinned one carries the pin; it comes in pressed, as a pin goes into the board
        Icon {
            id: mark
            anchors { right: parent.right; rightMargin: stamp.implicitWidth + Theme.px(10); verticalCenter: parent.verticalCenter }
            name: "pin"; size: Theme.px(13); color: Theme.ink2
            opacity: root.pinned && root.glow < 1 && !root.wiping ? 1 - root.glow : 0
            scale: root.pinned ? 1 : 1.8
            Behavior on scale { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
            Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
        }
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: Theme.px(14)
            visible: root.glow > 0
            opacity: root.glow
            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                name: root.pinned ? "pin-off" : "pin"; size: Theme.px(15)
                color: root.pinned ? Theme.ink : Theme.ink3
                onClicked: if (!root.wiping) root.pinClicked()
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "×"; color: xHit.containsMouse ? Theme.ink : Theme.ink3
                font.family: Theme.fMono; font.pixelSize: Theme.px(17)
                MouseArea { id: xHit; anchors.fill: parent; anchors.margins: -Theme.px(8); enabled: !root.wiping; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.thrown() }
            }
        }
    }
}
