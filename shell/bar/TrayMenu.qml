pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// A tray icon's menu, drawn by the shell in its own type and ink (the app only sends the entries over
// DBusMenu), so it follows Settings → Fonts at once; Qt's native menu took the font only when the shell
// started. Submenus open in place with a way back; a long one stops above the screen's edge and scrolls.
// A full-screen layer under the bar like MusicMenu, so it fades both ways: a click off the panel closes
// it; so does another popup opening, and it closes theirs.
// Keys: ↑ ↓ to move, Enter or → to choose, ← or Backspace for the parent menu, Esc to close.
Lazy {
    id: lazy
    required property var bar
    property var handle: null           // the item's menu (QsMenuHandle)
    property real rightX: 0             // the right edge of the icon, in bar coordinates
    property bool open: false
    property var stack: []              // submenus walked into: [{ entry, title }]
    property int cur: -1                // the row under the pointer or the keyboard, -1: none
    want: open
    exitMs: Theme.mFast
    onOpenChanged: if (open) Ui.close()
    property Connections _ui: Connections {
        target: Ui
        function onOpenChanged() { if (Ui.open !== "") lazy.open = false; }
    }

    function show(h, x) {
        if (open && handle === h) { open = false; return; }
        handle = h; rightX = x; stack = []; cur = -1; open = true;
    }
    function into(entry) { stack = stack.concat([{ entry: entry, title: label(entry.text) }]); cur = -1; }
    function back() { if (stack.length) { stack = stack.slice(0, -1); cur = -1; } else open = false; }
    // DBusMenu marks the access key with "_" and writes a real underscore as "__"
    function label(t) { return String(t || "").replace(/__/g, "\u0001").replace(/_/g, "").replace(/\u0001/g, "_"); }

    PanelWindow {
        id: win
        screen: lazy.bar.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Normal
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "yohaku-tray-menu"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        MouseArea { anchors.fill: parent; onClicked: lazy.open = false }

        QsMenuOpener {
            id: opener
            menu: lazy.stack.length ? lazy.stack[lazy.stack.length - 1].entry : lazy.handle
        }
        // every menu on the way down stays open: when nothing holds a menu open, DBusMenu drops its entries,
        // and with them the submenu being shown (it came up empty)
        QsMenuOpener { menu: lazy.handle }
        Instantiator {
            model: lazy.stack
            delegate: QsMenuOpener { required property var modelData; menu: modelData.entry }
        }
        FontMetrics { id: fm; font.family: Theme.fUi; font.pixelSize: Theme.px(13) }   // sizes the panel

        Panel {
            id: panel
            // the right edge 8 px past the icon's, kept on the screen
            x: Math.max(Theme.s2, Math.round(lazy.rightX + Theme.s2 - width))
            y: Theme.barBottom ? parent.height - height - Theme.s2 : Theme.s2
            width: Math.round(Math.min(Theme.px(380), Math.max(Theme.px(200), body.widest)))
            height: body.implicitHeight
            opacity: lazy.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
            focus: true
            Component.onCompleted: forceActiveFocus()
            MouseArea { anchors.fill: parent }       // clicks on the panel stay on the panel

            Keys.onPressed: ev => {
                const rows = opener.children.values;
                const live = i => rows[i] && !rows[i].isSeparator && rows[i].enabled;
                const step = d => {
                    let i = lazy.cur;
                    for (let n = 0; n < rows.length; n++) {
                        i = (i + d + rows.length) % rows.length;
                        if (live(i)) { lazy.cur = i; list.reveal(i); return; }
                    }
                };
                if (ev.key === Qt.Key_Down) step(1);
                else if (ev.key === Qt.Key_Up) step(lazy.cur < 0 ? 0 : -1);
                else if (ev.key === Qt.Key_Escape) lazy.open = false;
                else if (ev.key === Qt.Key_Left || ev.key === Qt.Key_Backspace) { if (lazy.stack.length) lazy.back(); }
                else if ((ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter || ev.key === Qt.Key_Right) && live(lazy.cur)) {
                    const e = rows[lazy.cur];
                    if (e.hasChildren) lazy.into(e);
                    else if (ev.key !== Qt.Key_Right) { e.triggered(); lazy.open = false; }
                } else return;
                ev.accepted = true;
            }

            Column {
                id: body
                width: parent.width
                topPadding: Theme.px(6); bottomPadding: Theme.px(6)
                // room on the left for a tick or a square when any entry here has one
                readonly property bool marks: {
                    const v = opener.children.values;
                    for (let i = 0; i < v.length; i++) if (v[i].buttonType !== QsMenuButtonType.None) return true;
                    return false;
                }
                readonly property real lead: marks ? Theme.px(44) : Theme.px(18)
                // the widest entry decides the panel's width
                readonly property real widest: {
                    const v = opener.children.values;
                    let w = lazy.stack.length ? fm.advanceWidth(lazy.stack[lazy.stack.length - 1].title) + Theme.px(48) : 0;
                    for (let i = 0; i < v.length; i++)
                        if (!v[i].isSeparator) w = Math.max(w, fm.advanceWidth(lazy.label(v[i].text)) + lead + Theme.px(v[i].hasChildren ? 44 : 22));
                    return w;
                }

                // inside a submenu: its name, and the way back
                Item {
                    visible: lazy.stack.length > 0
                    width: body.width; height: visible ? Theme.px(36) : 0
                    Rectangle { anchors.fill: parent; color: Theme.hover; opacity: bh.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.mFast } } }
                    Row {
                        x: Theme.px(14); anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.px(8)
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: "chevron-left"; size: 15; color: bh.containsMouse ? Theme.ink : Theme.ink3 }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: lazy.stack.length ? lazy.stack[lazy.stack.length - 1].title : ""
                            color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.px(13); font.weight: Font.Medium
                        }
                    }
                    MouseArea { id: bh; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: lazy.back() }
                }
                Item { visible: lazy.stack.length > 0; width: body.width; height: visible ? Theme.px(13) : 0; Rectangle { y: Theme.px(6); width: parent.width; height: 1; color: Theme.ink4 } }

                // the entries; a long menu (a list of languages, say) stops above the screen's edge and scrolls
                Item {
                    width: body.width; height: list.height
                    Flickable {
                        id: list
                        // from the screen, not the layer: an anchored PanelWindow's height reads 0
                        readonly property real maxH: (win.screen ? win.screen.height : 1080) - Theme.barH - Theme.s2 * 2
                                                     - Theme.px(12) - (lazy.stack.length ? Theme.px(49) : 0)
                        function reveal(i) {
                            const r = rep.itemAt(i);
                            if (!r) return;
                            if (r.y < contentY) contentY = r.y;
                            else if (r.y + r.height > contentY + height) contentY = r.y + r.height - height;
                        }
                        width: parent.width
                        height: Math.min(rows.implicitHeight, maxH)
                        contentHeight: rows.implicitHeight
                        interactive: contentHeight > height
                        clip: interactive
                        boundsBehavior: Flickable.StopAtBounds
                        onContentHeightChanged: contentY = 0

                        Column {
                            id: rows
                            width: list.width
                            Repeater {
                                id: rep
                                model: opener.children
                                delegate: Item {
                                    id: row
                                    required property QsMenuEntry modelData
                                    required property int index
                                    readonly property bool hot: lazy.cur === index
                                    readonly property bool checked: modelData.checkState === Qt.Checked
                                    readonly property int kind: modelData.buttonType
                                    width: rows.width
                                    height: modelData.isSeparator ? Theme.px(13) : Theme.px(36)

                                    Rectangle { visible: row.modelData.isSeparator; y: Theme.px(6); width: parent.width; height: 1; color: Theme.ink4 }

                                    Item {
                                        anchors.fill: parent
                                        visible: !row.modelData.isSeparator
                                        opacity: row.modelData.enabled ? 1 : 0.45
                                        Rectangle { anchors.fill: parent; color: Theme.hover; opacity: row.hot ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.mFast } } }
                                        // a check box: a tick when on, an empty square when off; a radio button: a small square, filled when chosen
                                        Rectangle {
                                            visible: row.kind === QsMenuButtonType.CheckBox && !row.checked
                                            x: Theme.px(20); anchors.verticalCenter: parent.verticalCenter
                                            width: Theme.px(10); height: width
                                            color: "transparent"; border.width: Theme.hair; border.color: Theme.ink3
                                        }
                                        Icon {
                                            visible: row.kind === QsMenuButtonType.CheckBox && row.checked
                                            x: Theme.px(18); anchors.verticalCenter: parent.verticalCenter
                                            name: "check"; size: 14; color: Theme.ink
                                        }
                                        Rectangle {
                                            visible: row.kind === QsMenuButtonType.RadioButton
                                            x: Theme.px(21); anchors.verticalCenter: parent.verticalCenter
                                            width: Theme.px(7); height: width
                                            color: row.checked ? Theme.ink : "transparent"
                                            border.width: row.checked ? 0 : Theme.hair; border.color: Theme.ink3
                                        }
                                        Text {
                                            x: body.lead
                                            width: parent.width - x - Theme.px(row.modelData.hasChildren ? 40 : 18)
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: lazy.label(row.modelData.text)
                                            elide: Text.ElideRight
                                            color: row.hot ? Theme.ink : Theme.ink2
                                            font.family: Theme.fUi; font.pixelSize: Theme.px(13)
                                        }
                                        Icon {
                                            visible: row.modelData.hasChildren
                                            anchors { right: parent.right; rightMargin: Theme.px(14); verticalCenter: parent.verticalCenter }
                                            name: "chevron-right"; size: 15; color: row.hot ? Theme.ink : Theme.ink3
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            enabled: row.modelData.enabled
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: lazy.cur = row.index
                                            onExited: if (lazy.cur === row.index) lazy.cur = -1
                                            onClicked: {
                                                if (row.modelData.hasChildren) lazy.into(row.modelData);
                                                else { row.modelData.triggered(); lazy.open = false; }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    // where the list is, while it scrolls
                    Rectangle {
                        visible: list.interactive
                        x: parent.width - Theme.px(3); width: Theme.px(2)
                        y: list.visibleArea.yPosition * list.height
                        height: list.visibleArea.heightRatio * list.height
                        color: Theme.ink4
                    }
                }
            }
        }
    }
}
