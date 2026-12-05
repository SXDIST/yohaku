pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

// One row of a Settings page: the name (and a line under it) on the left, the control on the right. What
// it edits is `row.key` of Prefs, through Edits (so Ctrl Z can take it back). Kinds: see pages.js.
//
// The whole row answers the pointer: it lifts on hover, a click anywhere on a switch row flips it, on a
// choice row opens its list, on a text row starts typing. A value that differs from its default gets a
// small mark before the name; hovering the row shows a way back to the default (and says what it is).
Item {
    id: root
    required property var row
    property bool first: false
    property bool flash: false              // just found by search: a short highlight
    property string query: ""               // the search, to underline what matched
    signal open(string page)                // a custom row shown in search results leads to its page
    property string pageId: ""
    property bool inSearch: false

    // a row of a part with its own data (Displays) brings get() and set(v) instead of a key
    // a switch with not: true shows the key turned around ("Touchpad" on while tpOff is false)
    readonly property var value: row.get ? row.get(Prefs.data, Probe) : row.key ? (row.not ? !Prefs.data[row.key] : Prefs.data[row.key]) : undefined
    // a row that follows another value until set (one game's, after every game's) brings def(), own() and
    // reset(): own() says it has a value of its own, reset() drops it, defName names what it follows
    readonly property var def: row.def ? row.def(Prefs.data) : row.key && !row.get ? (row.not ? !Prefs.defaults[row.key] : Prefs.defaults[row.key]) : undefined
    readonly property bool changed: row.own ? !!row.own() : def !== undefined && JSON.stringify(value) !== JSON.stringify(def)
    function set(v) { if (row.set) row.set(v, Run, Probe); else Edits.set(row.key, row.not ? !v : v, row.title); }
    // why it cannot be changed right now ("No battery on this machine"), or ""
    readonly property string offWhy: row.off ? row.off(Prefs, Alerts, Probe) || "" : ""
    readonly property bool shown: !row.when || !!row.when(Prefs, Probe)
    // the choices: a list, or a function of Prefs and Probe (fonts, time zones: asked when shown)
    readonly property var opts: typeof row.opts === "function" ? (shown ? row.opts(Prefs, Probe) || [] : []) : row.opts || []
    readonly property bool plain: row.t !== "note" && row.t !== "custom"
    // a row with buttons: [[label, fn(Run, Probe, Prefs)]] or a function giving them
    readonly property var buttons: row.t !== "button" ? [] : typeof row.btns === "function" ? row.btns(Prefs, Probe) || [] : row.btns || []
    readonly property bool hot: plain && !offWhy && hover.hovered
    // a wide control (five segments) beside a narrow column would squeeze the name to "Lock a…":
    // then the control goes under the name instead
    readonly property bool stacked: row.t === "seg" && width - control.width - Theme.px(56) < Theme.px(170) || long
    // text {long: true}: a sentence or more (a dictation hint), written under the name across the row, wrapped
    readonly property bool long: row.t === "text" && !!row.long

    // how a value reads ("Default: 6 s")
    function textOf(v) {
        if (opts.length) { const o = opts.find(x => String(x[0]) === String(v)); if (o) return o[1]; }
        if (row.t === "switch") return v ? "On" : "Off";
        if (row.t === "slider" && row.fmt) return row.fmt(+v);
        return v === "" ? (row.placeholder || "empty") : String(v);
    }
    // the title with the searched words underlined
    function marked(s) {
        const esc = t => t.replace(/&/g, "&amp;").replace(/</g, "&lt;");
        const words = query.toLowerCase().split(/\s+/).filter(w => w);
        if (!words.length) return esc(s);
        const low = s.toLowerCase(), hit = new Array(s.length).fill(false);
        for (const w of words) { let i = low.indexOf(w); while (i >= 0) { for (let k = i; k < i + w.length; k++) hit[k] = true; i = low.indexOf(w, i + 1); } }
        let out = "", on = false;
        for (let i = 0; i < s.length; i++) {
            if (hit[i] !== on) { out += hit[i] ? "<u>" : "</u>"; on = hit[i]; }
            out += esc(s[i]);
        }
        return out + (on ? "</u>" : "");
    }

    width: parent ? parent.width : 0
    visible: shown
    implicitHeight: !shown ? 0 : row.t === "custom" && (!inSearch || row.live) ? (custom.item ? custom.item.implicitHeight : 0)
                  : row.t === "note" ? note.implicitHeight + Theme.px(18)
                  : stacked ? names.implicitHeight + control.height + Theme.px(42)
                  : Math.max(Theme.px(52), names.implicitHeight + Theme.px(30))

    HoverHandler { id: hover; enabled: root.plain }

    // ── the lift: hover, and the flash of a row found by search ──────────
    Rectangle {
        anchors.fill: parent; anchors.leftMargin: -Theme.px(14); anchors.rightMargin: -Theme.px(14)
        color: root.flash ? Theme.press : Theme.hover
        opacity: root.flash || root.hot ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: root.flash ? Theme.mSlow * 2 : Theme.mFast; easing.type: Easing.OutCubic } }
    }
    Rectangle { visible: !root.first && root.row.t !== "custom"; width: parent.width; height: 1; color: Theme.ink5 }

    // a click anywhere on the row does the obvious thing (the controls on top take their own clicks)
    MouseArea {
        anchors.fill: parent
        enabled: root.plain && !root.offWhy && (root.row.t === "switch" || root.row.t === "choice" || root.row.t === "text" || root.row.t === "time" || root.row.t === "bind" && bind.editable)
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (root.row.t === "switch") root.set(!root.value);
            else if (root.row.t === "choice") choice.toggle();
            else if (root.row.t === "bind") bind.listen();
            else if (root.long) { area.forceActiveFocus(); area.cursorPosition = area.length; }
            else { input.forceActiveFocus(); input.selectAll(); }
        }
    }

    // ── a note ───────────────────────────────────────────────────────────
    Text {
        id: note
        visible: root.row.t === "note"
        y: Theme.px(10); width: parent.width * 0.8
        text: root.row.title || ""
        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5); wrapMode: Text.WordWrap; lineHeight: 1.15
    }

    // ── a component of its own (a custom page part) ─────────────────────
    Loader {
        id: custom
        width: parent.width
        active: root.row.t === "custom" && (!root.inSearch || !!root.row.live)   // live: a row of its own, works in search too
        source: active ? root.row.src : ""
        onLoaded: {
            if (item.hasOwnProperty("embedded")) item.embedded = true;
            if (item.hasOwnProperty("spec")) item.spec = root.row;     // a generic part takes its row (AppRow)
        }
    }
    // in search results: a way to the page that holds it
    Item {
        visible: root.row.t === "custom" && root.inSearch && !root.row.live
        width: parent.width; height: Theme.px(52)
        HoverHandler { id: openHover }
        Rectangle { anchors.fill: parent; anchors.leftMargin: -Theme.px(14); anchors.rightMargin: -Theme.px(14); color: Theme.hover
            opacity: openHover.hovered ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.mFast } } }
        Text { anchors.verticalCenter: parent.verticalCenter; text: "Open " + root.row.title; color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.px(14) }
        Icon { anchors { right: parent.right; verticalCenter: parent.verticalCenter } name: "chevron-right"; color: openHover.hovered ? Theme.ink : Theme.ink3
            transform: Translate { x: openHover.hovered ? Theme.px(3) : 0; Behavior on x { NumberAnimation { duration: Theme.mFast } } } }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.open(root.pageId) }
    }

    // ── name and description ─────────────────────────────────────────────
    // changed from its default: a small mark in the margin
    Rectangle {
        visible: root.plain && root.changed
        x: -Theme.px(9); y: Theme.px(15) + Theme.px(7) - height / 2
        width: Theme.px(3); height: width; color: Theme.ink2
    }
    Column {
        id: names
        visible: root.plain
        y: Theme.px(15)
        width: root.stacked ? parent.width : parent.width - control.width - reset.width - Theme.px(40)
        spacing: Theme.px(4)
        Text {
            width: parent.width
            text: root.marked(root.row.title || "")
            textFormat: root.query ? Text.StyledText : Text.PlainText
            color: root.offWhy ? Theme.ink3 : Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.px(14); elide: Text.ElideRight
        }
        Text {
            readonly property string why: root.offWhy || (resetHit.containsMouse ? (root.row.defName || "Default") + ": " + root.textOf(root.def) : "")
            // under a slider the line is free across the whole row (a slider is one line high)
            visible: !!(why || root.row.sub); width: root.row.t === "slider" && !root.stacked ? root.width - Theme.px(40) : parent.width
            text: why || root.row.sub || ""
            color: resetHit.containsMouse ? Theme.ink2 : Theme.ink3
            font.family: Theme.fUi; font.pixelSize: Theme.px(12.5); wrapMode: Text.WordWrap; lineHeight: 1.1
        }
    }

    // ── back to the default (on hover, when it differs) ──────────────────
    Item {
        id: reset
        visible: root.plain && root.changed && !root.offWhy
        x: root.long ? parent.width - width : root.stacked ? control.x + control.width + Theme.px(14) : control.x - width - Theme.px(14)
        y: root.long ? names.y : control.y + (control.height - height) / 2
        width: Theme.px(16); height: Theme.px(16)
        opacity: root.hot || resetHit.containsMouse ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
        Icon { anchors.centerIn: parent; name: "rotate-ccw"; size: 14; color: resetHit.containsMouse ? Theme.ink : Theme.ink3 }
        MouseArea { id: resetHit; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: root.row.reset ? root.row.reset() : root.set(JSON.parse(JSON.stringify(root.def))) }
    }

    // ── the control ──────────────────────────────────────────────────────
    Item {
        id: control
        visible: root.plain
        enabled: !root.offWhy
        opacity: root.offWhy ? 0.4 : 1
        x: root.stacked ? 0 : parent.width - width
        y: root.stacked ? names.y + names.implicitHeight + Theme.px(12) : Theme.px(15) + Math.max(0, (Theme.px(18) - height) / 2)
        width: kid.width; height: kid.height
        readonly property Item kid: sw.visible ? sw : seg.visible ? seg : slider.visible ? slider : field.visible ? field : longField.visible ? longField : bind.visible ? bind : btnRow.visible ? btnRow : choice

        Row {
            id: btnRow
            visible: root.row.t === "button"
            spacing: Theme.px(8)
            Repeater {
                model: root.buttons
                TextButton {
                    required property var modelData
                    required property int index
                    text: modelData[0]
                    quiet: index < root.buttons.length - 1 || !!root.row.quiet
                    onClicked: modelData[1](Run, Probe, Prefs)
                }
            }
        }
        BindKeys { id: bind; visible: root.row.t === "bind"; bindId: root.row.id || ""; hot: root.hot }
        Switch {
            id: sw
            visible: root.row.t === "switch"
            checked: !!root.value
            hot: root.hot
            onToggled: on => root.set(on)
        }
        Seg {
            id: seg
            visible: root.row.t === "seg"
            options: root.opts.map(o => ({ value: String(o[0]), text: o[1] }))
            value: String(root.value)
            onPicked: v => { const o = root.opts.find(x => String(x[0]) === v); root.set(o ? o[0] : v); }
        }
        Row {
            id: slider
            visible: root.row.t === "slider"
            spacing: Theme.px(14)
            readonly property real lo: root.row.min || 0
            readonly property real hi: root.row.max || 1
            Slider {
                id: rail
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.px(200)
                step: (root.row.step || 0.01) / (slider.hi - slider.lo)
                // the night light's warmth reads warmer to the right
                readonly property real frac: ((+root.value || 0) - slider.lo) / (slider.hi - slider.lo)
                value: root.row.invert ? 1 - frac : frac
                function pick(f) {
                    const x = root.row.invert ? 1 - f : f, st = root.row.step || 0.01;
                    const v = Math.round((slider.lo + x * (slider.hi - slider.lo)) / st) * st;
                    root.set(+v.toFixed(4));
                }
                onMoved: f => pick(f)
                onReleased: f => pick(f)
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.px(64); horizontalAlignment: Text.AlignRight
                text: root.row.fmt ? root.row.fmt(+root.value) : String(root.value)
                color: rail.dragging ? Theme.ink : root.hot ? Theme.ink2 : Theme.ink3
                font.family: Theme.fMono; font.pixelSize: Theme.px(12)
                Behavior on color { ColorAnimation { duration: Theme.mFast } }
            }
        }
        // text and time: commit on Enter or when focus leaves; Esc puts it back
        Item {
            id: field
            visible: (root.row.t === "text" || root.row.t === "time") && !root.long
            width: Theme.px(root.row.t === "time" ? 70 : 240); height: Theme.px(24)
            TextInput {
                id: input
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                text: root.value === undefined ? "" : String(root.value)
                color: Theme.ink; selectionColor: Theme.ink3; selectedTextColor: Theme.bg
                font.family: root.row.t === "time" ? Theme.fMono : Theme.fUi; font.pixelSize: Theme.px(13.5)
                horizontalAlignment: Text.AlignRight
                clip: true; selectByMouse: true
                inputMask: root.row.t === "time" ? "99:99" : ""
                function commit() {
                    let v = text.trim();
                    if (root.row.t === "time") {
                        const m = v.match(/^(\d\d):(\d\d)$/);
                        if (!m || +m[1] > 23 || +m[2] > 59) { text = String(root.value); return; }
                    }
                    root.set(v);
                }
                onEditingFinished: commit()
                Keys.onPressed: ev => ev.accepted = NiriConf.held(ev, () => Ui.settings = false)   // Super+letter is niri's (Settings)
                Keys.onEscapePressed: { text = String(root.value); focus = false; }
                Keys.onUpPressed: ev => ev.accepted = true      // arrows stay in the field, not turn the page
                Keys.onDownPressed: ev => ev.accepted = true
                Text {
                    anchors.fill: parent; horizontalAlignment: Text.AlignRight
                    visible: !input.text && !input.activeFocus
                    text: root.row.placeholder || ""; color: Theme.ink3
                    font: input.font
                }
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1
                color: input.activeFocus ? Theme.ink : root.hot ? Theme.ink3 : Theme.ink4
                Behavior on color { ColorAnimation { duration: Theme.mFast } } }
        }
        // a long text: the whole of it, wrapped, as wide as the row. Enter or leaving the field keeps it,
        // Shift Enter starts a new line, Esc puts it back
        Item {
            id: longField
            visible: root.long
            width: root.width; height: area.implicitHeight + Theme.px(12)
            TextEdit {
                id: area
                width: parent.width
                text: root.value === undefined ? "" : String(root.value)
                color: Theme.ink; selectionColor: Theme.ink3; selectedTextColor: Theme.bg
                font.family: Theme.fUi; font.pixelSize: Theme.px(13.5)
                wrapMode: TextEdit.Wrap; selectByMouse: true
                function commit() { if (text.trim() !== String(root.value === undefined ? "" : root.value)) root.set(text.trim()); }
                onActiveFocusChanged: if (!activeFocus) commit()
                Keys.onPressed: ev => ev.accepted = NiriConf.held(ev, () => Ui.settings = false)   // Super+letter is niri's (Settings)
                Keys.onReturnPressed: ev => { if (ev.modifiers & Qt.ShiftModifier) ev.accepted = false; else focus = false; }
                Keys.onEnterPressed: focus = false
                Keys.onEscapePressed: { text = root.value === undefined ? "" : String(root.value); focus = false; }
                Keys.onUpPressed: ev => ev.accepted = true
                Keys.onDownPressed: ev => ev.accepted = true
                Text {
                    anchors.fill: parent
                    visible: !area.text && !area.activeFocus
                    text: root.row.placeholder || ""; color: Theme.ink3
                    font: area.font
                }
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1
                color: area.activeFocus ? Theme.ink : root.hot ? Theme.ink3 : Theme.ink4
                Behavior on color { ColorAnimation { duration: Theme.mFast } } }
        }
        // a longer list: the chosen one and a chevron; the list opens over the page
        Item {
            id: choice
            visible: root.row.t === "choice"
            width: Math.max(Theme.px(160), cur.implicitWidth + Theme.px(30)); height: Theme.px(24)
            property bool opened: false
            function toggle() { if (opened) { opened = false; return; } opened = true; }
            Text {
                id: cur
                anchors { right: chev.left; rightMargin: Theme.px(8); verticalCenter: parent.verticalCenter }
                text: root.textOf(root.value)
                color: root.hot || choice.opened ? Theme.ink : Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(13.5)
                Behavior on color { ColorAnimation { duration: Theme.mFast } }
            }
            Icon { id: chev; anchors { right: parent.right; verticalCenter: parent.verticalCenter } name: "chevron-down"; size: 14
                color: root.hot || choice.opened ? Theme.ink : Theme.ink3
                rotation: choice.opened ? 180 : 0; Behavior on rotation { NumberAnimation { duration: Theme.mBase } } }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: choice.opened ? Theme.ink : root.hot ? Theme.ink3 : Theme.ink4
                Behavior on color { ColorAnimation { duration: Theme.mFast } } }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: choice.toggle() }
            // exists only while open (and while it fades out)
            property bool live: false
            onOpenedChanged: if (opened) { live = true; drop.stop(); } else drop.restart()
            Timer { id: drop; interval: Theme.mFast + 60; onTriggered: choice.live = false }
            Loader {
                id: listLoader
                active: choice.live
                sourceComponent: ChoiceList {
                    anchorItem: choice
                    opts: root.opts
                    value: root.value
                    onPicked: v => root.set(v)
                    onOpenChanged: if (!open) choice.opened = false
                    Component.onCompleted: show()
                }
            }
            Connections { target: choice; function onOpenedChanged() { if (choice.opened && listLoader.item && !listLoader.item.open) listLoader.item.show(); } }
        }
    }
}
