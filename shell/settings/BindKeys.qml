import QtQuick
import Quickshell
import qs
import qs.components
import qs.services
import "../services/binds.js" as B

// A shortcut's keys as keycaps; click, then press the new ones. While it listens niri lets the keys through
// (a shortcuts inhibitor), so even Super Q can be taken. Esc cancels, Backspace clears. A key that another
// action had is taken from it (that one is left without a key, and says so). Fixed ones (media keys) only show.
Item {
    id: root
    property string bindId
    readonly property var it: B.BY_ID[bindId]
    readonly property string key: it ? B.keyOf(bindId, Prefs.binds) : ""
    readonly property bool changed: !!it && key !== it.def
    property bool listening: false
    property bool hot: false                   // its row is hovered
    readonly property bool editable: !!it && !it.fixed
    function listen() { if (!editable) return; listening = true; catcher.forceActiveFocus(); }
    implicitWidth: row.implicitWidth; implicitHeight: Theme.px(24)
    width: implicitWidth; height: implicitHeight

    function put(k) {
        const b = JSON.parse(JSON.stringify(Prefs.binds || {}));
        if (k) for (const g of B.ALL) for (const o of g.items)
            if (o.id !== bindId && !o.fixed && B.keyOf(o.id, b) === k) b[o.id] = "";
        if (k === it.def) delete b[bindId]; else b[bindId] = k;
        Edits.set("binds", b, it.title);
    }
    function reset() {
        const b = JSON.parse(JSON.stringify(Prefs.binds || {}));
        delete b[bindId];
        Edits.set("binds", b, it.title);
    }

    // niri's shortcuts reach it as keys: Settings holds them back while it is open (one inhibitor per surface)

    Row {
        id: row
        height: parent.height
        spacing: Theme.px(6)
        layoutDirection: Qt.RightToLeft
        anchors.right: parent.right
        Item {
            width: caps.width; height: parent.height
            Row {
                id: caps
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.px(4)
                visible: !root.listening
                Repeater {
                    model: B.pretty(root.key, Ui.modKey)
                    Key { required property string modelData; text: modelData; anchors.verticalCenter: parent ? parent.verticalCenter : undefined }
                }
                Text { visible: !root.key; text: "None"; color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(13); font.italic: true }
            }
            Text {
                visible: root.listening
                anchors.verticalCenter: parent.verticalCenter
                text: "Press the keys"
                color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.px(13)
                SequentialAnimation on opacity { running: root.listening; loops: Animation.Infinite
                    NumberAnimation { to: 0.45; duration: 600 } NumberAnimation { to: 1; duration: 600 } }
            }
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: -Theme.px(6); rightMargin: -Theme.px(6) }
                height: 1; color: root.listening ? Theme.ink : (hit.containsMouse || root.hot) && root.editable ? Theme.ink3 : "transparent" }
            MouseArea {
                id: hit
                anchors.fill: parent; anchors.margins: -Theme.px(6)
                enabled: !!root.it && !root.it.fixed
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: root.listen()
            }
        }
        Icon {
            visible: root.changed && !root.listening
            anchors.verticalCenter: parent.verticalCenter
            name: "rotate-ccw"; size: 14; color: rHit.containsMouse ? Theme.ink : Theme.ink3
            MouseArea { id: rHit; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.reset() }
        }
    }
    Item {
        id: catcher
        onActiveFocusChanged: if (!activeFocus) root.listening = false
        Keys.onPressed: ev => {
            ev.accepted = true;
            if (ev.key === Qt.Key_Escape && !ev.modifiers) { root.listening = false; return; }
            if (ev.key === Qt.Key_Backspace && !ev.modifiers) { root.put(""); root.listening = false; return; }
            const k = B.combo(ev.key, ev.modifiers, Ui.dev, ev.nativeScanCode);
            if (!k) return;                        // a modifier alone: wait for the rest
            root.put(k);
            root.listening = false;
        }
    }
}
