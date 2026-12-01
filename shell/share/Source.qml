import QtQuick
import Quickshell
import qs
import qs.components

// One screen or window in the sharing chooser: its picture as the covers' dot matrix (taken by the portal when
// the request came, so it is how it looked then), under it its name and where it is. As the wallpaper chooser's
// tiles: the others step back, the chosen one gets the corner ticks. With several to share (an app that takes
// more than one), a marked one carries a bone square.
Item {
    id: root
    property var it: null               // a screen {name, make, model, w, h, thumb} or a window {id, title, appId, ws, w, h, thumb}
    property bool isWindow: false
    property bool chosen: false
    property bool marked: false
    property bool ready: false          // the thumbnails are there
    signal picked()
    signal activated()

    readonly property int frameH: Math.round(width * 10 / 16)
    readonly property string icon: {
        if (!isWindow || !it) return "";
        const e = DesktopEntries.heuristicLookup(it.appId);
        return e ? e.icon || "" : "";
    }

    Item {
        id: frame
        width: parent.width; height: root.frameH
        Rectangle { anchors.fill: parent; color: Theme.bg }
        Cover {
            anchors.fill: parent
            source: root.ready && root.it && root.it.thumb ? "file://" + root.it.thumb : ""
            texels: 160
            duration: 420
        }
        // the others step back; the pointer brings one half way
        Rectangle {
            anchors.fill: parent; color: Theme.bg
            opacity: root.chosen ? 0 : hit.containsMouse ? 0.08 : 0.26
            Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
        }
        Rectangle {
            anchors.fill: parent; color: "transparent"; border.width: 1
            border.color: root.chosen ? Theme.ink2 : hit.containsMouse ? Theme.ink3 : Theme.ink4
            Behavior on border.color { ColorAnimation { duration: Theme.mFast } }
        }
        Item {
            anchors.fill: parent; anchors.margins: -Theme.px(5)
            opacity: root.chosen ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
            Ticks { color: Theme.ink }
        }
        // marked for sharing (several at once)
        Rectangle {
            visible: root.marked
            anchors { right: parent.right; top: parent.top; margins: Theme.px(8) }
            width: Theme.px(14); height: width
            color: Theme.ink
            Icon { anchors.centerIn: parent; name: "check"; size: Theme.px(10); color: Theme.base }
        }
    }

    // its name, and where it is
    Row {
        id: nameRow
        y: frame.height + Theme.px(10)
        width: parent.width
        spacing: Theme.px(7)
        AppIcon {
            visible: root.isWindow && root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.px(14); height: width
            icon: root.icon
            color: root.chosen ? Theme.ink : Theme.ink2
        }
        Text {
            width: parent.width - (root.isWindow && root.icon !== "" ? Theme.px(21) : 0)
            elide: Text.ElideRight
            text: !root.it ? "" : root.isWindow ? (root.it.title || root.it.appId || "Untitled") : root.it.name
            color: root.chosen ? Theme.ink : hit.containsMouse ? Theme.ink2 : Theme.ink2
            Behavior on color { ColorAnimation { duration: Theme.mFast } }
            font.family: Theme.fUi; font.pixelSize: Theme.tSmall
        }
    }
    Text {
        y: nameRow.y + nameRow.height + Theme.px(3)
        width: parent.width; elide: Text.ElideRight
        text: {
            const i = root.it;
            if (!i) return "";
            if (root.isWindow) return (i.appId || "window") + (i.ws ? " · " + i.ws : "");
            return [i.make, i.model].filter(s => s).join(" ") || (i.w + " × " + i.h);
        }
        color: Theme.ink3
        font.family: Theme.fMono; font.pixelSize: Theme.px(10.5)
        renderType: Text.NativeRendering
    }

    MouseArea {
        id: hit
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.picked()
        onDoubleClicked: root.activated()
    }
}
