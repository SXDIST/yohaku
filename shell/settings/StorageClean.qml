pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import qs.services
import "storage.js" as S

// Settings → Storage → Clean up: what can go without losing anything of yours, a line each (the Trash, app and
// developer caches, AUR builds, crash dumps, the system log, old packages, unused packages, Steam leftovers,
// unused Flatpak runtimes, Docker). A line with parts opens to them; the known caches are chosen at first,
// data that only looks like a cache (models, saves) waits to be ticked. "Clean" asks for a second click;
// what needs the administrator goes through pkexec, which asks for the password.
Column {
    id: root
    property int number: 2
    spacing: 0

    readonly property var order: ["trash", "caches", "dev", "aur", "coredumps", "thumbs", "pacman", "orphans", "journal", "steam", "flatpak", "docker"]
    readonly property var cats: {
        const j = Disk.junk, l = order.filter(id => j[id]).map(id => j[id]);
        for (const id in j) if (order.indexOf(id) < 0) l.push(j[id]);
        return l;
    }
    readonly property var some: cats.filter(c => c.size !== 0)
    readonly property var none: cats.filter(c => c.size === 0)

    // ticks changed by hand: category → path → bool (the rest keep what the helper suggests)
    property var chosen: ({})
    function isOn(c, it) { const o = chosen[c.id]; return o && o[it.p] !== undefined ? o[it.p] : !!it.on; }
    function tick(c, it) {
        const all = Object.assign({}, chosen), o = Object.assign({}, all[c.id] || {});
        o[it.p] = !isOn(c, it);
        all[c.id] = o;
        chosen = all;
    }
    function picked(c) { return c.cleanItems ? (c.items || []).filter(it => isOn(c, it)) : []; }
    function amount(c) { return c.cleanItems ? picked(c).reduce((a, it) => a + it.s, 0) : c.size; }
    readonly property real total: { chosen; return some.reduce((a, c) => a + Math.max(0, amount(c)), 0); }

    property string open: ""                // the category showing its parts
    property string armed: ""               // the category whose Clean asks "Sure?"
    Timer { id: disarm; interval: 3500; onTriggered: root.armed = "" }

    function clean(c) {
        const items = picked(c).map(it => it.p);
        if (c.cleanItems && !items.length) return;
        const argv = c.clean.concat(items);
        if (c.terminal) { Run.inTerminal(argv); return; }
        Run.sys(argv, c.title, () => { Disk.askJunk(); Disk.refreshDisks(); });
    }

    SetGroup { width: parent.width; number: root.number; group: ({ title: "Clean up", rows: [] }); bottomPadding: Theme.px(4) }

    Item {
        width: parent.width; height: Theme.px(64)
        Text {
            id: sum
            y: Theme.px(10)
            text: !root.cats.length ? "Looking…" : S.size(root.total)
            color: Theme.ink; font.family: Theme.fDisplay; font.weight: Font.Light; font.pixelSize: Theme.px(30)
        }
        Text {
            anchors { left: sum.right; leftMargin: Theme.px(12); baseline: sum.baseline }
            width: parent.width - sum.width - Theme.px(12); elide: Text.ElideRight
            text: !root.cats.length ? "" : Disk.junkBusy ? "can go, of what was looked at so far…" : "can go, as chosen below"
            color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(13)
        }
    }

    Repeater {
        model: root.some
        Column {
            id: cat
            required property var modelData
            readonly property var c: modelData
            readonly property bool hasParts: !!(c.items && c.items.length)
            readonly property bool opened: root.open === c.id
            readonly property real amount: { root.chosen; return root.amount(c); }
            width: root.width

            Item {
                width: parent.width
                implicitHeight: Math.max(Theme.px(56), names.implicitHeight + Theme.px(30))
                HoverHandler { id: ch }
                Rectangle {
                    anchors.fill: parent; anchors.leftMargin: -Theme.px(14); anchors.rightMargin: -Theme.px(14)
                    color: cat.opened ? Theme.press : Theme.hover; opacity: cat.opened || ch.hovered ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
                }
                Rectangle { width: parent.width; height: 1; color: Theme.ink5 }
                MouseArea { anchors.fill: parent; enabled: cat.hasParts; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.open = cat.opened ? "" : cat.c.id }
                Column {
                    id: names
                    y: Theme.px(15)
                    width: parent.width - side.width - Theme.px(20)
                    spacing: Theme.px(4)
                    Row {
                        spacing: Theme.px(8)
                        Text { text: cat.c.title; color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.px(14) }
                        Icon { visible: cat.hasParts; anchors.verticalCenter: parent.verticalCenter; name: "chevron-down"; size: Theme.px(12); color: Theme.ink3
                               rotation: cat.opened ? 180 : 0; Behavior on rotation { NumberAnimation { duration: Theme.mBase } } }
                    }
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        text: cat.c.sub + (cat.c.root ? ". Asks for your password" : cat.c.terminal ? ". Opens a terminal" : "")
                              + (cat.c.cleanItems ? " · " + root.picked(cat.c).length + " of " + cat.c.items.length + " chosen" : "")
                        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5); lineHeight: 1.1
                    }
                }
                Row {
                    id: side
                    anchors.right: parent.right; y: Theme.px(13)
                    spacing: Theme.px(14)
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        // nothing chosen: what all of it would be, faint
                        text: cat.c.size < 0 ? "" : S.size(cat.amount > 0 ? cat.amount : cat.c.size)
                        color: cat.amount > 0 ? Theme.ink2 : Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(12.5)
                    }
                    TextButton {
                        enabled: cat.c.size < 0 || cat.amount > 0
                        text: root.armed === cat.c.id ? "Sure?" : "Clean"
                        quiet: root.armed !== cat.c.id
                        onClicked: {
                            if (root.armed !== cat.c.id) { root.armed = cat.c.id; disarm.restart(); return; }
                            root.armed = "";
                            root.clean(cat.c);
                        }
                    }
                }
            }
            // its parts, each with a tick
            Loader {
                active: cat.opened && cat.hasParts
                width: parent.width
                height: item ? item.implicitHeight : 0
                sourceComponent: Column {
                    x: Theme.px(14)
                    width: cat.width - Theme.px(14)
                    bottomPadding: Theme.px(12)
                    Repeater {
                        model: cat.c.items.slice(0, 60)
                        StorageLine {
                            required property var modelData
                            readonly property var it: modelData
                            name: it.name
                            sub: [it.where || "", it.note || "", it.m ? "changed " + S.ago(it.m) : ""].filter(x => x).join(" · ")
                            icon: cat.c.id === "orphans" ? "package" : "folder"
                            sizeText: S.size(it.s)
                            marked: { root.chosen; return root.isOn(cat.c, it); }
                            canOpen: cat.c.id !== "orphans"
                            canTrash: false
                            onMark: root.tick(cat.c, it)
                            onOpenIt: Run.detached(["xdg-open", it.p])
                        }
                    }
                }
            }
        }
    }
    Text {
        visible: root.none.length > 0 && !Disk.junkBusy
        width: parent.width; wrapMode: Text.WordWrap
        topPadding: Theme.px(14)
        text: "Nothing to clean in " + root.none.map(c => c.title.charAt(0).toLowerCase() + c.title.slice(1)).join(", ").replace(/, ([^,]*)$/, " and $1") + "."
        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
    }
    Item { width: 1; height: Theme.px(30) }
}
