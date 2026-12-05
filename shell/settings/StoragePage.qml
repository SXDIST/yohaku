pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs
import qs.components
import qs.services
import "storage.js" as S

// Settings → Storage, in tabs (only the open one is built): Overview (the disks and how full they are, what
// can go), Folders (what takes the space folder by folder, as ncdu or dua shows it), and lists that find what
// is easy to miss: the largest files, build leftovers, old downloads, copies. services/Disk runs scripts/yohaku-disk while this page is open.
//
// Removing goes through settings/Run (only logged on the dev stand): `yohaku-disk trash|rm PATH…`, then the
// helper is told what is gone, so the sizes above it shrink without counting again.
Column {
    id: root
    width: parent ? parent.width : 0
    property bool embedded: false
    spacing: 0

    readonly property bool wide: width >= Theme.px(900)
    readonly property int colW: wide ? (width - Theme.px(56)) / 2 : width

    Component.onCompleted: { Disk.watch(); Disk.refreshDisks(); Disk.askJunk(); }
    Component.onDestruction: Disk.unwatch()
    // the helper says what it has counted before: that count stays (it counts again only when asked), and the
    // folder shown before is shown again when it is inside it; nothing yet: count the home folder
    Connections {
        target: Disk
        function onCountedChanged() {
            if (!Disk.counted) return;
            if (!Disk.countRoot) { Disk.scan(Disk.home); return; }
            if (S.under(Disk.view.path, Disk.countRoot)) Disk.openCount(Disk.view.path); else Disk.open(Disk.countRoot);
        }
    }

    // ── removing, for every list on the page ───────────────────────────
    property string lastResult: ""
    function remove(paths, how, sizes, done) {
        if (!paths.length) return;
        Run.sys(Disk.argv([how].concat(paths)), how === "trash" ? "Move to Trash" : "Delete", (code, out) => {
            let res = { done: paths, failed: [] };
            try { const l = out.trim().split("\n").pop(); if (l) res = JSON.parse(l); } catch (e) {}
            if (res.done.length) Disk.forget(res.done);
            const freed = res.done.reduce((a, p) => a + Math.max(0, (sizes || {})[p] || 0), 0);
            root.lastResult = !res.done.length ? "" : how === "trash"
                ? (res.done.length === 1 ? S.base(res.done[0]) : res.done.length + " things") + " moved to the Trash (" + S.size(freed) + "); the space is freed when it is emptied."
                : (res.done.length === 1 ? S.base(res.done[0]) : res.done.length + " things") + " deleted, " + S.size(freed) + " freed."
            if (res.failed.length) root.lastResult += (root.lastResult ? " " : "") + "Not removed: " + res.failed.slice(0, 3).map(f => S.base(f[0]) + " (" + f[1] + ")").join(", ") + (res.failed.length > 3 ? "…" : "");
            // the Trash grew by what went there
            if (how === "trash" && freed && Disk.junk.trash) {
                const j = Object.assign({}, Disk.junk);
                j.trash = Object.assign({}, j.trash, { size: j.trash.size + freed });
                Disk.junk = j;
            }
            Disk.refreshDisks();
            if (done) done(res);
        });
    }
    // the disk a path is on: the one with the longest mount point that holds it
    function diskOf(path) {
        let best = null, len = -1;
        for (const d of Disk.disks) for (const a of d.mounts) if (S.under(path, a) && a.length > len) { best = d; len = a.length; }
        return best;
    }
    // the file manager, with the thing chosen in it where it can (FileManager1), else its folder
    function reveal(path, isDir) {
        const uri = "file://" + path.split("/").map(encodeURIComponent).join("/");
        if (isDir) { Run.detached(["xdg-open", path]); return; }
        Run.detached(["sh", "-c", 'dbus-send --session --print-reply --dest=org.freedesktop.FileManager1 --type=method_call /org/freedesktop/FileManager1 org.freedesktop.FileManager1.ShowItems array:string:"$1" string:"" >/dev/null 2>&1 || xdg-open "$2"',
                      "sh", uri, S.dir(path)]);
    }

    Text {
        visible: !Disk.hasNcdu
        width: parent.width; wrapMode: Text.WordWrap; bottomPadding: Theme.px(24)
        text: "Counting what takes the space needs ncdu: sudo pacman -S ncdu"
        color: Theme.signal; font.family: Theme.fUi; font.pixelSize: Theme.px(13)
    }

    // the tabs: one level, and only the open one is built
    readonly property var tabs: [{ value: "overview", text: "Overview" }, { value: "folders", text: "Folders" },
                                 { value: "big", text: "Largest files" }, { value: "left", text: "Build leftovers" },
                                 { value: "old", text: "Old downloads" }, { value: "dupes", text: "Copies" }]
    Item {
        id: tabRow
        width: parent.width; height: Theme.px(56)
        Seg {
            anchors.verticalCenter: parent.verticalCenter
            options: root.tabs
            value: Disk.tab
            onPicked: v => { Disk.tab = v; root.toTabs(); }
        }
    }
    Item { width: 1; height: Theme.px(14) }
    // a new tab starts at its top: the page scrolls back up to the tabs when it was further down
    function toTabs() {
        let f = root.parent;
        while (f && !(f.scrollTo && f.contentItem)) f = f.parent;
        if (!f) return;
        const y = tabRow.mapToItem(f.contentItem, 0, 0).y - Theme.px(16);
        if (f.contentY > y) f.scrollTo(Math.max(0, y));
    }

    Text {
        visible: !!root.lastResult
        width: parent.width; wrapMode: Text.WordWrap; bottomPadding: Theme.px(20)
        text: root.lastResult
        color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(13)
    }

    Loader {
        width: parent.width
        sourceComponent: Disk.tab === "overview" ? overviewTab : Disk.tab === "folders" ? foldersTab : findTab
    }
    Component {
        id: overviewTab
        Grid {
            columns: root.wide ? 2 : 1
            columnSpacing: Theme.px(56)
            width: parent.width

            // ── 01 Disks ───────────────────────────────────────────────────
            Column {
                width: root.colW
                SetGroup { width: parent.width; number: 1; group: ({ title: "Disks", rows: [] }); bottomPadding: Theme.px(4) }
                Repeater {
                    model: Disk.disks
                    Item {
                        id: disk
                        required property var modelData
                        readonly property var d: modelData
                        readonly property bool sys: d.mounts.indexOf("/") >= 0
                        readonly property bool here: root.diskOf(Disk.countRoot) === d
                        readonly property real full: d.size ? d.used / d.size : 0
                        width: parent.width
                        implicitHeight: Theme.px(88)
                        HoverHandler { id: dh }
                        Rectangle {
                            anchors.fill: parent; anchors.leftMargin: -Theme.px(14); anchors.rightMargin: -Theme.px(14)
                            color: disk.here ? Theme.press : Theme.hover; opacity: disk.here || dh.hovered ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
                        }
                        Rectangle { width: parent.width; height: 1; color: Theme.ink5 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Disk.openCount(disk.d.at); Disk.tab = "folders"; root.toTabs(); } }
                        Icon { y: Theme.px(17); name: "hard-drive"; size: Theme.px(15); color: Theme.ink3 }
                        Column {
                            x: Theme.px(28); y: Theme.px(14)
                            width: parent.width - x - free.width - Theme.px(16)
                            spacing: Theme.px(4)
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: disk.sys ? "System" : disk.d.label || S.base(disk.d.at)
                                color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.px(14)
                            }
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: [disk.d.mounts.slice(0, 4).join(", ") + (disk.d.mounts.length > 4 ? "…" : ""), disk.d.fs,
                                       disk.d.model || (disk.d.removable ? "removable" : ""),
                                       disk.d.snapshots ? disk.d.snapshots + " snapshots" : ""].filter(x => x).join(" · ")
                                color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
                            }
                        }
                        Column {
                            id: free
                            anchors.right: parent.right; y: Theme.px(14)
                            spacing: Theme.px(4)
                            Text { anchors.right: parent.right; text: S.size(disk.d.avail) + " free"; color: disk.full > 0.9 ? Theme.signal : Theme.ink2; font.family: Theme.fMono; font.pixelSize: Theme.px(12.5) }
                            Text { anchors.right: parent.right; text: "of " + S.size(disk.d.size); color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(12) }
                        }
                        // how full: the used part, and a tick at nine tenths (where the bar's warning starts)
                        Item {
                            x: Theme.px(28); y: Theme.px(64)
                            width: parent.width - x; height: Theme.px(5)
                            Rectangle { anchors.fill: parent; color: Theme.ink5 }
                            Rectangle { width: parent.width * Math.min(1, disk.full); height: parent.height; color: disk.full > 0.9 ? Theme.signal : Theme.ink2
                                        Behavior on width { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } } }
                            Rectangle { x: parent.width * 0.9; y: -Theme.px(2); width: 1; height: parent.height + Theme.px(4); color: Theme.ink4 }
                        }
                    }
                }
                // the home folder alone: the quickest to count, and what is most often yours to clean
                StorageLine {
                    name: "Home folder"
                    icon: "folder"
                    markable: false; canTrash: false; clickable: true
                    sizeText: S.under(Disk.home, Disk.countRoot) && Disk.view.path === Disk.home ? S.size(Disk.view.size) : ""
                    onClicked: { Disk.openCount(Disk.home); Disk.tab = "folders"; root.toTabs(); }
                    onOpenIt: root.reveal(Disk.home, true)
                }
                Text {
                    visible: Disk.disks.some(d => d.snapshots)
                    width: parent.width; wrapMode: Text.WordWrap
                    topPadding: Theme.px(10)
                    text: "Snapshots keep old copies of changed files, so their space shows as used; snapper removes the oldest by its own limits (snapper list, in a terminal)."
                    color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5); lineHeight: 1.15
                }
                Item { width: 1; height: Theme.px(30) }
            }

            // ── 02 Clean up ────────────────────────────────────────────────
            StorageClean { width: root.colW; number: 2 }
        }
    }
    Component { id: foldersTab; StorageTree { width: root.width; page: root } }
    Component { id: findTab; StorageFind { width: root.width; page: root; tab: Disk.tab } }
}
