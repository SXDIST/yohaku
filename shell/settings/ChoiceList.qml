pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs
import qs.components

// The list a choice row opens: a panel over the page, under the row's control (above it when there is no
// room), the current one marked. ↑↓ move, Enter picks, Esc or a click elsewhere closes; the wheel scrolls
// a long list. Lives on the window's content item, so the page's clipping and columns do not cut it.
Item {
    id: root
    property Item anchorItem                 // the control it drops from
    property var opts: []                    // [[value, text]]
    // a long list (time zones, fonts) filters as you type: the letters show at its top
    readonly property bool long: opts.length > 14
    property string filter: ""
    readonly property var shown: {
        if (!filter) return opts;
        const w = filter.toLowerCase().split(/\s+/).filter(x => x);
        return opts.filter(o => { const t = (String(o[1]) + " " + String(o[0])).toLowerCase(); return w.every(x => t.indexOf(x) >= 0); });
    }
    onFilterChanged: { sel = 0; list.positionViewAtBeginning(); }
    property var value
    property bool open: false
    signal picked(var value)

    readonly property Item host: anchorItem && anchorItem.QsWindow.window ? anchorItem.QsWindow.window.contentItem : null
    parent: host
    anchors.fill: parent
    visible: open || panel.opacity > 0
    z: 1000

    property int sel: 0
    function show() {
        filter = "";
        sel = Math.max(0, opts.findIndex(o => String(o[0]) === String(value)));
        place();
        open = true;
        keys.forceActiveFocus();
        list.positionViewAtIndex(sel, ListView.Center);
    }
    function close() { open = false; }
    function place() {
        if (!host || !anchorItem) return;
        const p = anchorItem.mapToItem(host, 0, 0);
        const w = Math.max(Theme.px(220), anchorItem.width + Theme.px(24));
        const h = Math.min(opts.length, long ? 11 : 9) * Theme.px(34) + Theme.px(8) + (long ? Theme.px(40) : 0);
        panel.width = w; panel.height = h;
        panel.x = Math.max(Theme.px(8), Math.min(host.width - w - Theme.px(8), p.x + anchorItem.width - w + Theme.px(12)));
        const below = p.y + anchorItem.height + Theme.px(8);
        panel.y = below + h < host.height - Theme.px(8) ? below : Math.max(Theme.px(8), p.y - h - Theme.px(8));
        panel.fromAbove = panel.y < p.y;
    }

    // a click anywhere else closes it (and goes nowhere)
    MouseArea { anchors.fill: parent; enabled: root.open; onPressed: root.close(); onWheel: root.close() }

    Item {
        id: keys
        focus: root.open
        Keys.onPressed: ev => {
            if (ev.key === Qt.Key_Escape) { if (root.filter) root.filter = ""; else root.close(); }
            else if (ev.key === Qt.Key_Backspace && root.long) root.filter = root.filter.slice(0, -1);
            else if (root.long && ev.text && ev.text.length === 1 && ev.text.charCodeAt(0) >= 32 && !(ev.modifiers & Qt.ControlModifier)) root.filter += ev.text;
            else if (ev.key === Qt.Key_Down) root.sel = Math.min(root.shown.length - 1, root.sel + 1);
            else if (ev.key === Qt.Key_Up) root.sel = Math.max(0, root.sel - 1);
            else if (ev.key === Qt.Key_Home) root.sel = 0;
            else if (ev.key === Qt.Key_End) root.sel = root.shown.length - 1;
            else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter || (ev.key === Qt.Key_Space && !root.long)) {
                if (root.shown.length) root.picked(root.shown[root.sel][0]);
                root.close();
            }
            else return;
            list.positionViewAtIndex(root.sel, ListView.Contain);
            ev.accepted = true;
        }
        onActiveFocusChanged: if (!activeFocus && root.open) root.close()
    }

    Rectangle {
        id: panel
        property bool fromAbove: false
        color: Theme.base
        border.width: 1; border.color: Theme.ink3
        opacity: root.open ? 1 : 0
        transform: Translate { y: root.open ? 0 : (panel.fromAbove ? Theme.px(6) : -Theme.px(6)); Behavior on y { NumberAnimation { duration: Theme.mFast; easing.type: Easing.OutCubic } } }
        Behavior on opacity { NumberAnimation { duration: Theme.mFast; easing.type: Easing.OutCubic } }
        // clicks and the wheel on the panel stay on it: at either end of the list the ListView lets the
        // wheel through, and the backdrop below would take it as "elsewhere" and close the list
        MouseArea { anchors.fill: parent; onWheel: ev => ev.accepted = true }

        // the filter: what was typed, or how to start
        Item {
            id: filterLine
            visible: root.long
            x: Theme.px(4); y: Theme.px(4); width: parent.width - Theme.px(8); height: visible ? Theme.px(36) : 0
            Icon { x: Theme.px(10); anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 14; color: root.filter ? Theme.ink : Theme.ink3 }
            Text {
                x: Theme.px(34); width: parent.width - x - Theme.px(10); anchors.verticalCenter: parent.verticalCenter
                text: root.filter || "Type to filter " + root.opts.length
                color: root.filter ? Theme.ink : Theme.ink3; elide: Text.ElideLeft
                font.family: Theme.fUi; font.pixelSize: Theme.px(13.5)
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink4 }
        }
        Text {
            visible: root.long && !root.shown.length
            anchors.centerIn: parent
            text: "Nothing matches"
            color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(13)
        }
        ListView {
            id: list
            anchors { fill: parent; margins: Theme.px(4); topMargin: Theme.px(4) + filterLine.height }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.shown
            delegate: Item {
                id: it
                required property var modelData
                required property int index
                readonly property bool on: String(modelData[0]) === String(root.value)
                width: list.width; height: Theme.px(34)
                Rectangle { anchors.fill: parent; color: Theme.press; opacity: root.sel === it.index ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.mFast } } }
                Rectangle { visible: root.sel === it.index; width: 2; height: parent.height; color: Theme.ink }
                Radio { x: Theme.px(12); anchors.verticalCenter: parent.verticalCenter; checked: it.on }
                Text {
                    x: Theme.px(36); width: parent.width - x - Theme.px(10); anchors.verticalCenter: parent.verticalCenter
                    text: it.modelData[1]; elide: Text.ElideRight
                    color: it.on || root.sel === it.index ? Theme.ink : Theme.ink2
                    font.family: Theme.fUi; font.pixelSize: Theme.px(13.5)
                }
                MouseArea {
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onEntered: root.sel = it.index
                    onClicked: { root.picked(it.modelData[0]); root.close(); }
                }
            }
        }
        // more below / above: a hairline that shows where the list is
        Rectangle {
            visible: list.contentHeight > list.height
            x: parent.width - 3; width: 1
            y: list.y + list.visibleArea.yPosition * list.height; height: list.visibleArea.heightRatio * list.height
            color: Theme.ink3
        }
    }
}
