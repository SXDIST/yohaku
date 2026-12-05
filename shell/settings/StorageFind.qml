pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import qs.services
import "storage.js" as S

// Settings → Storage, the tabs after Folders: lists of what is easy to miss in the folder counted above. The largest files;
// build leftovers (node_modules, Rust's target, Python environments, folders marked as caches with
// CACHEDIR.TAG), each of which a build or an install makes again; downloads nobody opened for months; copies
// of the same file (fclones, when installed). Mark lines to move them to the Trash or delete them.
Column {
    id: root
    required property var page
    required property string tab            // big · left · old · dupes
    spacing: 0

    property int days: 90
    property var marks: ({})
    onTabChanged: { marks = ({}); ask(); }
    function toggle(p, s) { const m = Object.assign({}, marks); if (m[p] !== undefined) delete m[p]; else m[p] = s; marks = m; }
    function ask() {
        if (tab === "big") Disk.askBig();
        else if (tab === "left") Disk.askLeftovers();
        else if (tab === "old") Disk.askOld(Disk.home + "/Downloads", days);
    }
    onDaysChanged: ask()
    // after removing: copies drop out of their groups (a group of one is no longer copies); the other lists are asked again
    function after(res) {
        marks = ({});
        if (tab !== "dupes") { ask(); return; }
        const gone = {};
        for (const p of res.done) gone[p] = true;
        const groups = (Disk.dupes.groups || []).map(g => ({ s: g.s, files: g.files.filter(f => !gone[f]) })).filter(g => g.files.length > 1);
        Disk.dupes = Object.assign({}, Disk.dupes, { groups: groups });
    }
    Component.onCompleted: ask()
    Connections { target: Disk; function onCountedChanged() { if (Disk.counted) root.ask(); } }

    readonly property var kinds: ({ node: "npm packages, back with npm install", cargo: "Rust build output, back with cargo build",
                                    venv: "a Python environment, made again from its project", cache: "marked as a cache by what made it" })
    readonly property string where: Disk.countRoot ? " in " + S.tilde(Disk.countRoot, Disk.home) : ""

    // what the list is, and the controls it has (how old; look for copies)
    Item {
        visible: root.tab === "old" || root.tab === "dupes" && Disk.hasFclones && !!Disk.countRoot
        width: parent.width; height: visible ? Theme.px(40) : 0
        Seg {
            visible: root.tab === "old"
            anchors.verticalCenter: parent.verticalCenter
            options: [{ value: "30", text: "1 month" }, { value: "90", text: "3 months" }, { value: "180", text: "Half a year" }, { value: "365", text: "A year" }]
            value: String(root.days)
            onPicked: v => root.days = +v
        }
        TextButton {
            visible: root.tab === "dupes" && Disk.hasFclones && !Disk.dupes.busy && !!Disk.countRoot
            anchors.verticalCenter: parent.verticalCenter
            text: Disk.dupes.path ? "Look again" : "Look for copies"
            onClicked: { root.marks = ({}); Disk.askDupes(Disk.countRoot); }
        }
    }
    Text {
        width: parent.width; wrapMode: Text.WordWrap
        topPadding: Theme.px(4); bottomPadding: Theme.px(10)
        text: root.tab === "big" ? "The largest files" + root.where + ", from the count above."
            : root.tab === "left" ? "Folders a build or an install makes again" + root.where + "; the ones untouched for longest are the safest to let go."
            : root.tab === "old" ? "What in ~/Downloads has not changed for " + { 30: "a month", 90: "three months", 180: "half a year", 365: "a year" }[root.days] + "."
            : !Disk.hasFclones ? "Finding copies needs fclones: sudo pacman -S fclones"
            : Disk.dupes.busy ? "Comparing the files" + root.where + " of 1 MB and more… on a large folder this takes a while."
            : Disk.dupes.path ? "Files that are the same, byte for byte" + root.where + ". Keep one of each: “Mark all but the first” marks the rest."
            : "Files that are the same, byte for byte" + root.where + " (fclones reads them; the larger the folder, the longer it takes)."
        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
    }

    // ── the lists ────────────────────────────────────────────────────────
    readonly property var lines: {
        if (tab === "big") return Disk.big.map(f => ({ p: f.p, s: f.s, name: S.base(f.p), sub: S.tilde(S.dir(f.p), Disk.home) + " · changed " + S.ago(f.m), icon: "file", dir: false }));
        if (tab === "left") return Disk.leftovers.map(d => ({ p: d.p, s: d.s, name: S.base(S.dir(d.p)) + " / " + S.base(d.p),
                                                             sub: S.tilde(d.p, Disk.home) + " · " + root.kinds[d.kind] + " · changed " + S.ago(d.m), icon: "folder", dir: true }));
        if (tab === "old") return (Disk.old.files || []).map(f => ({ p: f.p, s: f.s, name: S.base(f.p), sub: "changed " + S.ago(f.m), icon: f.d ? "folder" : "file", dir: f.d }));
        const out = [];
        for (const g of Disk.dupes.groups || []) {
            out.push({ head: true, s: g.s, n: g.files.length, files: g.files });
            for (const f of g.files) out.push({ p: f, s: g.s, name: S.base(f), sub: S.tilde(S.dir(f), Disk.home), icon: "copy", dir: false });
        }
        return out;
    }
    readonly property real most: lines.reduce((a, l) => Math.max(a, l.head ? 0 : l.s), 1)
    property int shown: 25
    onLinesChanged: if (lines.length < shown) shown = 25

    Repeater {
        model: root.lines.slice(0, root.shown)
        Loader {
            id: ld
            required property var modelData
            width: root.width
            sourceComponent: modelData.head ? head : line
            Component {
                id: head
                Item {
                    width: root.width; height: Theme.px(40)
                    Label { anchors.bottom: parent.bottom; anchors.bottomMargin: Theme.px(8); text: ld.modelData.n + " copies · " + S.size(ld.modelData.s) + " each" }
                }
            }
            Component {
                id: line
                StorageLine {
                    width: root.width
                    name: ld.modelData.name
                    sub: ld.modelData.sub
                    icon: ld.modelData.icon
                    sizeText: S.size(ld.modelData.s)
                    frac: root.tab === "dupes" ? -1 : ld.modelData.s / root.most
                    marked: root.marks[ld.modelData.p] !== undefined
                    clickable: ld.modelData.dir
                    onClicked: root.page.reveal(ld.modelData.p, true)
                    onMark: root.toggle(ld.modelData.p, ld.modelData.s)
                    onOpenIt: root.page.reveal(ld.modelData.p, ld.modelData.dir)
                    onTrashIt: root.page.remove([ld.modelData.p], "trash", ({ [ld.modelData.p]: ld.modelData.s }), res => root.after(res))
                }
            }
        }
    }
    Item {
        visible: root.lines.length > root.shown || root.tab === "dupes" && (Disk.dupes.groups || []).length > 0
        width: parent.width; height: Theme.px(48)
        TextButton {
            visible: root.tab === "dupes" && (Disk.dupes.groups || []).length > 0
            anchors.verticalCenter: parent.verticalCenter
            quiet: true
            text: "Mark all but the first"
            onClicked: { const m = {}; for (const g of Disk.dupes.groups) for (const f of g.files.slice(1)) m[f] = g.s; root.marks = m; }
        }
        TextButton {
            visible: root.lines.length > root.shown
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            quiet: true
            text: "Show more"
            onClicked: root.shown += 100
        }
    }
    Text {
        visible: !root.lines.length && (root.tab !== "dupes" || !!Disk.dupes.path && !Disk.dupes.busy)
        width: parent.width; topPadding: Theme.px(10); bottomPadding: Theme.px(10)
        text: root.tab === "dupes" ? (Disk.dupes.error || "No copies of 1 MB or more.") : root.tab === "old" ? "Nothing that old." : root.tab === "left" ? "None found." : ""
        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(13)
    }
    StorageMarks {
        marks: root.marks
        onClear: root.marks = ({})
        onTrash: root.page.remove(Object.keys(root.marks), "trash", root.marks, res => root.after(res))
        onDel: root.page.remove(Object.keys(root.marks), "rm", root.marks, res => root.after(res))
    }
    Item { width: 1; height: Theme.px(24) }
}
