pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

// Settings → Window rules: how a given app's windows open (floating, maximized, on which workspace and
// screen, how wide, how see-through, hidden from screen sharing). Each rule is a group of ordinary rows;
// they go into niri.kdl as window-rule blocks (NiriConf), in this order, so a later rule wins.
// A rule matches the app id exactly ("firefox"); with "Pattern" on, app and title are regular expressions.
Column {
    id: root
    width: parent ? parent.width : 0
    spacing: 0

    readonly property var rules: Prefs.data.rules || []
    Component.onCompleted: Probe.readOutputs()
    function put(list, label) { Edits.set("rules", list, label || "Window rules"); }
    function edit(i, patch) {
        const l = JSON.parse(JSON.stringify(rules));
        l[i] = Object.assign(l[i], patch);
        for (const k in l[i]) if (l[i][k] === "" || l[i][k] === null || l[i][k] === false) delete l[i][k];
        if (!l[i].app && !l[i].title) l[i].app = "";        // keep the rule while it is being filled in
        put(l);
    }
    function remove(i) { const l = rules.slice(); l.splice(i, 1); put(l, "Rule removed"); }
    function move(i, d) { const l = rules.slice(), j = i + d; if (j < 0 || j >= l.length) return; const t = l[i]; l[i] = l[j]; l[j] = t; put(l); }
    function add(app, title) { put(rules.concat([{ app: app || "", title: title || "", float: true }]), "Rule added"); open = rules.length - 1; }
    property int open: -1                  // the rule being edited

    // the app ids open now, for "From an open window"
    property var windows: []
    function refresh() {
        const seen = {}, out = [];
        for (const w of Niri.windowList()) if (w.appId && !seen[w.appId]) { seen[w.appId] = true; out.push([w.appId, w.appId + (w.title ? "  ·  " + w.title : "")]); }
        windows = out;
    }
    Component.onDestruction: {}

    function summary(r) {
        const s = [];
        if (r.full) s.push("full screen"); else if (r.max) s.push("maximized"); else if (r.float === true) s.push("floating"); else if (r.float === false) s.push("tiled");
        if (r.width) s.push(Math.round(r.width * 100) + "% wide");
        if (r.ws) s.push("on " + r.ws);
        if (r.output) s.push("on " + r.output);
        if (r.opacity && r.opacity < 1) s.push(Math.round(r.opacity * 100) + "% opaque");
        if (r.noShare) s.push("hidden from sharing");
        return s.join(" · ") || "no change yet";
    }
    function groupFor(i) {
        const r = () => root.rules[i] || {};
        const opens = () => r().full ? "full" : r().max ? "max" : r().float === true ? "float" : r().float === false ? "tile" : "";
        const ws = [["", "Wherever it starts"]].concat((Prefs.data.workspaces || []).filter(w => w && w.name).map(w => [w.name, w.name]));
        return { title: "", rows: [
            { t: "text", title: "App", sub: "Its app id, as niri reports it (niri msg windows)", placeholder: "firefox", get: () => r().app || "", set: v => root.edit(i, { app: v.trim() }) },
            { t: "text", title: "Title", sub: "Only windows with this title; empty: any", placeholder: "any", get: () => r().title || "", set: v => root.edit(i, { title: v.trim() }) },
            { t: "switch", title: "Pattern", sub: "App and title are regular expressions (^steam_app_ matches every Steam game)", get: () => !!r().re, set: v => root.edit(i, { re: v }) },
            { t: "seg", title: "Opens", opts: [["", "As usual"], ["tile", "Tiled"], ["float", "Floating"], ["max", "Maximized"], ["full", "Full screen"]],
              get: () => opens(), set: v => root.edit(i, { float: v === "float" ? true : v === "tile" ? false : null, max: v === "max", full: v === "full" }) },
            { t: "seg", title: "Width", opts: [[0, "Usual"], [0.33333, "1/3"], [0.5, "1/2"], [0.66667, "2/3"], [1, "Full"]],
              get: () => r().width || 0, set: v => root.edit(i, { width: +v || null }) },
            { t: "choice", title: "Workspace", sub: "Named workspaces are made on the Workspaces page", opts: ws, get: () => r().ws || "", set: v => root.edit(i, { ws: v }) },
            { t: "choice", title: "Screen", opts: [["", "Wherever it starts"]].concat(Probe.outputOpts), get: () => r().output || "", set: v => root.edit(i, { output: v }) },
            { t: "slider", title: "Opacity", min: 0.3, max: 1, step: 0.05, fmt: v => Math.round(v * 100) + "%", get: () => r().opacity || 1, set: v => root.edit(i, { opacity: v >= 1 ? null : v }) },
            { t: "switch", title: "Hide from screen sharing", sub: "Black in recordings and calls; you still see it", get: () => !!r().noShare, set: v => root.edit(i, { noShare: v }) },
        ] };
    }

    Text {
        visible: !root.rules.length
        width: parent.width; wrapMode: Text.WordWrap
        bottomPadding: Theme.px(20)
        text: "No rules yet. A rule says how one app's windows open: say, a calculator always floating, a chat on workspace 2, a password manager hidden from screen sharing."
        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(13)
    }
    Repeater {
        model: root.rules
        Column {
            id: rule
            required property var modelData
            required property int index
            width: root.width
            readonly property bool opened: root.open === index
            // the rule's line: what it matches and what it does; a click opens it
            Item {
                width: parent.width; height: Theme.px(58)
                HoverHandler { id: hov }
                Rectangle { anchors.fill: parent; anchors.leftMargin: -Theme.px(14); anchors.rightMargin: -Theme.px(14); color: rule.opened ? Theme.press : Theme.hover
                            opacity: rule.opened || hov.hovered ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.mFast } } }
                Rectangle { width: parent.width; height: 1; color: Theme.ink5 }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - tools.width - Theme.px(20)
                    spacing: Theme.px(4)
                    Text { width: parent.width; elide: Text.ElideRight
                           text: (rule.modelData.app || "any app") + (rule.modelData.title ? "  ·  “" + rule.modelData.title + "”" : "")
                           color: Theme.ink; font.family: Theme.fMono; font.pixelSize: Theme.px(13) }
                    Text { width: parent.width; elide: Text.ElideRight; text: root.summary(rule.modelData)
                           color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5) }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.open = rule.opened ? -1 : rule.index }
                Row {
                    id: tools
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: Theme.px(6)
                    opacity: hov.hovered || rule.opened ? 1 : 0.5
                    IconButton { name: "arrow-up"; visible: rule.index > 0; onClicked: root.move(rule.index, -1) }
                    IconButton { name: "arrow-down"; visible: rule.index < root.rules.length - 1; onClicked: root.move(rule.index, 1) }
                    IconButton { name: "trash-2"; onClicked: { root.remove(rule.index); root.open = -1; } }
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "chevron-down"; size: 14; color: Theme.ink3
                           rotation: rule.opened ? 180 : 0; Behavior on rotation { NumberAnimation { duration: Theme.mBase } } }
                }
            }
            Loader {
                active: rule.opened
                width: parent.width
                height: item ? item.implicitHeight : 0      // a Loader keeps its size after it unloads
                sourceComponent: Item {
                    implicitHeight: g.implicitHeight
                    SetGroup { id: g; x: Theme.px(18); width: parent.width - Theme.px(18); group: root.groupFor(rule.index); bottomPadding: Theme.px(18) }
                }
            }
        }
    }
    Item { width: 1; height: Theme.px(20) }
    Row {
        spacing: Theme.px(10)
        TextButton { text: "Add a rule"; onClicked: root.add("", "") }
        TextButton { text: "From an open window"; quiet: true; onClicked: { root.refresh(); picker.opened = !picker.opened; } }
    }
    // the open windows to make a rule for
    Column {
        id: picker
        property bool opened: false
        visible: opened
        width: parent.width
        topPadding: Theme.px(12)
        Text { visible: !root.windows.length; text: "No windows are open."; color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(13) }
        Repeater {
            model: picker.opened ? root.windows : []
            Item {
                id: w
                required property var modelData
                width: picker.width; height: Theme.px(38)
                HoverHandler { id: wh }
                Rectangle { anchors.fill: parent; anchors.leftMargin: -Theme.px(14); anchors.rightMargin: -Theme.px(14); color: Theme.hover; opacity: wh.hovered ? 1 : 0 }
                Text { anchors.verticalCenter: parent.verticalCenter; width: parent.width; elide: Text.ElideRight; text: w.modelData[1]
                       color: wh.hovered ? Theme.ink : Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(13.5) }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.add(w.modelData[0], ""); picker.opened = false; } }
            }
        }
    }
    Item { width: 1; height: Theme.px(30) }
}
