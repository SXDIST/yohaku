pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import qs.services

// A short list kept in one Prefs key (named workspaces, autostart commands): a line per item with its
// text and a second line, arrows to reorder, a bin; Add puts an empty one at the end, ready to type.
// From its row in pages.js (spec): key, fields [{k, placeholder, mono, opts(Probe)}], empty (the text when
// there is nothing), add (the button), sub(item) (the second line).
Column {
    id: root
    property var spec: ({})
    width: parent ? parent.width : 0
    topPadding: Theme.px(6)
    bottomPadding: Theme.px(10)

    readonly property string key: spec.key || ""
    readonly property var items: key ? Prefs.data[key] || [] : []
    readonly property var fields: spec.fields || []
    function put(list, label) { Edits.set(key, list, label || spec.title || key); }
    function edit(i, k, v) { const l = JSON.parse(JSON.stringify(items)); l[i][k] = v; put(l); }
    function remove(i) { const l = items.slice(); l.splice(i, 1); put(l); }
    function move(i, d) { const l = items.slice(), j = i + d; if (j < 0 || j >= l.length) return; const t = l[i]; l[i] = l[j]; l[j] = t; put(l); }
    function add(item) {
        const o = item || {};
        if (!item) for (const f of fields) o[f.k] = "";
        put(items.concat([o]));
    }

    Text {
        visible: !root.items.length && !!root.spec.empty
        width: parent.width; wrapMode: Text.WordWrap
        bottomPadding: Theme.px(14)
        text: root.spec.empty || ""
        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(13)
    }
    Repeater {
        model: root.items
        Item {
            id: it
            required property var modelData
            required property int index
            width: root.width; height: Theme.px(56)
            HoverHandler { id: hov }
            Rectangle { anchors.fill: parent; anchors.leftMargin: -Theme.px(14); anchors.rightMargin: -Theme.px(14); color: Theme.hover
                        opacity: hov.hovered ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.mFast } } }
            Rectangle { width: parent.width; height: 1; color: Theme.ink5 }
            Text {
                x: 0; anchors.verticalCenter: parent.verticalCenter
                text: String(it.index + 1).padStart(2, "0")
                color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tLabel
            }
            Row {
                x: Theme.px(34); anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - tools.width - Theme.px(16)
                spacing: Theme.px(18)
                Repeater {
                    model: root.fields
                    Item {
                        id: cell
                        required property var modelData
                        readonly property var f: modelData
                        readonly property var choices: f.opts ? f.opts(Probe) : null
                        width: f.width ? f.width * parent.width : (parent.width - Theme.px(18) * (root.fields.length - 1)) / root.fields.length
                        height: Theme.px(26)
                        // a typed field
                        TextInput {
                            id: input
                            visible: !cell.choices
                            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                            text: it.modelData[cell.f.k] || ""
                            color: Theme.ink; selectionColor: Theme.ink3; selectedTextColor: Theme.bg
                            font.family: cell.f.mono ? Theme.fMono : Theme.fUi; font.pixelSize: Theme.px(cell.f.mono ? 12.5 : 13.5)
                            clip: true; selectByMouse: true
                            onEditingFinished: if (text !== (it.modelData[cell.f.k] || "")) root.edit(it.index, cell.f.k, text.trim())
                            Keys.onPressed: ev => ev.accepted = NiriConf.held(ev, () => Ui.settings = false)   // Super+letter is niri's (Settings)
                            Keys.onEscapePressed: { text = it.modelData[cell.f.k] || ""; focus = false; }
                            Component.onCompleted: if (!text && it.index === root.items.length - 1 && cell.f === root.fields[0]) forceActiveFocus()
                            Text { anchors.fill: parent; visible: !input.text && !input.activeFocus; text: cell.f.placeholder || ""; color: Theme.ink3; font: input.font; elide: Text.ElideRight }
                        }
                        // a pick from a list (a screen)
                        Text {
                            id: pick
                            visible: !!cell.choices
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width; elide: Text.ElideRight
                            text: { const c = (cell.choices || []).find(o => o[0] === (it.modelData[cell.f.k] || "")); return c ? c[1] : it.modelData[cell.f.k] || ""; }
                            color: pickHit.containsMouse ? Theme.ink : Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(13.5)
                            MouseArea {
                                id: pickHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                // each click takes the next one
                                onClicked: {
                                    const c = cell.choices || [], i = c.findIndex(o => o[0] === (it.modelData[cell.f.k] || ""));
                                    if (c.length) root.edit(it.index, cell.f.k, c[(i + 1) % c.length][0]);
                                }
                            }
                        }
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1
                                    color: input.activeFocus ? Theme.ink : hov.hovered ? Theme.ink4 : "transparent" }
                    }
                }
            }
            Row {
                id: tools
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Theme.px(6)
                opacity: hov.hovered ? 1 : 0.45
                IconButton { name: "arrow-up"; visible: it.index > 0; onClicked: root.move(it.index, -1) }
                IconButton { name: "arrow-down"; visible: it.index < root.items.length - 1; onClicked: root.move(it.index, 1) }
                IconButton { name: "trash-2"; onClicked: root.remove(it.index) }
            }
        }
    }
    Item { width: 1; height: Theme.px(14) }
    TextButton { text: root.spec.add || "Add"; onClicked: root.add() }
}
