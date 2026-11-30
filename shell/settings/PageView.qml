pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import qs.services

// A Settings page: its title and one line, then its groups ("01 LAYOUT"), in two columns when the page is
// wide and every group is plain rows; a page made of its own component takes the full width.
Column {
    id: root
    required property var page
    property string flashKey: ""            // a row just found by search
    signal open(string page)
    spacing: 0

    // the groups this computer has (a touchpad's only with a touchpad)
    readonly property var groups: page.groups.filter(g => !g.when || !!g.when(Prefs, Probe))
    readonly property bool wide: width >= Theme.px(900) && groups.length > 1 && groups.every(g => g.rows.every(r => r.t !== "custom" || !r.embed))
    // where the two columns end nearest each other (a row with a line under it counts for more)
    readonly property int cut: {
        const h = groups.map(g => 1 + g.rows.reduce((a, r) => a + (r.weight || (r.t === "note" ? 0.8 : r.sub ? 1.4 : 1)), 0));
        let best = 1, diff = Infinity;
        for (let c = 1; c < h.length; c++) {
            const a = h.slice(0, c).reduce((x, y) => x + y, 0), b = h.slice(c).reduce((x, y) => x + y, 0);
            if (Math.abs(a - b) < diff) { diff = Math.abs(a - b); best = c; }
        }
        return best;
    }
    // the columns, set once a change has settled: a new page changes groups, wide and cut one after another, and
    // each new array made the Repeaters below build every row again (three whole pages per click). Same groups
    // in the same columns: nothing is rebuilt.
    property var cols: []
    readonly property var colA: cols.length ? cols[0] : []
    function relayout() {
        const next = wide ? [groups.slice(0, cut), groups.slice(cut)] : [groups];
        const same = next.length === cols.length && next.every((c, i) => c.length === cols[i].length && c.every((g, j) => g === cols[i][j]));
        if (!same) cols = next;
    }
    onGroupsChanged: Qt.callLater(relayout)
    onWideChanged: Qt.callLater(relayout)
    onCutChanged: Qt.callLater(relayout)
    Component.onCompleted: relayout()

    // the row of a key (or a title), for search to scroll to it
    function rowItem(key) {
        const find = it => {
            for (const c of it.children) {
                if (c.row !== undefined && c.row && (c.row.key || c.row.title) === key) return c;
                const r = find(c);
                if (r) return r;
            }
            return null;
        };
        return key ? find(root) : null;
    }

    // the title types itself as the OSD's words do; another page backspaces it to what the two titles share
    // and types the rest, with a hairline caret while it types
    Typed {
        text: titleTyper.typed
        font: Qt.font({ family: Theme.fDisplay, weight: Font.Light, pixelSize: Theme.px(44) })
        Typer { id: titleTyper; target: root.page.title; step: 46 }
        Rectangle {
            x: parent.advance + Theme.px(6); anchors.verticalCenter: parent.verticalCenter
            width: 1; height: Theme.px(36); color: Theme.ink
            opacity: titleTyper.running ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } }
        }
    }
    Text {
        width: parent.width
        topPadding: Theme.px(12); bottomPadding: Theme.px(root.page.top ? 22 : 30)
        text: root.page.sub || ""
        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(14); wrapMode: Text.WordWrap
    }
    // a page may open with a part of its own (the Bar page's live preview), with a caption under it
    Loader {
        active: !!root.page.top
        width: parent.width
        source: active ? root.page.top : ""
    }
    Item {
        visible: !!root.page.top
        width: parent.width; height: Theme.px(10 + 11 + 34)
        Label { y: Theme.px(10); text: root.page.topCaption || "Preview · live" }
        Label { y: Theme.px(10); anchors.right: parent.right; text: "Changes apply instantly · Ctrl Z to undo" }
    }
    Row {
        width: parent.width
        spacing: Theme.px(56)
        Repeater {
            model: root.cols
            Column {
                id: col
                required property var modelData
                required property int index
                width: root.cols.length > 1 ? (root.width - Theme.px(56)) / 2 : root.width
                Repeater {
                    model: col.modelData
                    SetGroup {
                        required property var modelData
                        required property int index
                        width: col.width
                        number: (col.index === 0 ? 0 : root.colA.length) + index + 1
                        group: modelData
                        flashKey: root.flashKey
                        onOpen: p => root.open(p)
                    }
                }
            }
        }
    }
    // a system command that failed (timedatectl, nmcli…): what it said
    Text {
        visible: !!Run.error
        width: parent.width; wrapMode: Text.WordWrap
        topPadding: Theme.px(8)
        text: Run.error
        color: Theme.signal; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
    }
    // back to the defaults, for this page's own keys (not the system's: outputs, the power profile…);
    // asks for a second click, and is one step for Ctrl Z
    readonly property var keys: {
        const out = [];
        for (const g of page.groups) for (const r of g.rows) if (r.key && !r.get) out.push(r.key);
        if (page.id === "wallpaper") out.push("wallSource", "wallMode", "wallPlace", "wallInk", "wallInvert");
        return out.filter(k => Prefs.defaults[k] !== undefined);
    }
    readonly property var changedKeys: keys.filter(k => JSON.stringify(Prefs.data[k]) !== JSON.stringify(Prefs.defaults[k]))
    property bool armed: false
    Timer { id: disarm; interval: 3500; onTriggered: root.armed = false }
    onPageChanged: armed = false
    Item { width: 1; height: Theme.px(40) }
    Row {
        visible: root.changedKeys.length > 0
        spacing: Theme.px(14)
        TextButton {
            text: root.armed ? "Sure? Click again" : "Reset this page"
            quiet: !root.armed
            onClicked: {
                if (!root.armed) { root.armed = true; disarm.restart(); return; }
                root.armed = false;
                const v = {};
                for (const k of root.changedKeys) v[k] = JSON.parse(JSON.stringify(Prefs.defaults[k]));
                Edits.setMany(v, root.page.title + " reset");
            }
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: root.changedKeys.length === 1 ? "1 setting differs from the default" : root.changedKeys.length + " settings differ from the defaults"
        }
    }
    Item { width: 1; height: Theme.px(48) }
}
