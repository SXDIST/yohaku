pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import qs.services
import "storage.js" as S

// Settings → Storage → Folders: what takes the space, one folder at a time, the largest first, as ncdu or dua shows it.
// A folder's size is from the count (scripts/yohaku-disk: ncdu), its files as they are now. Click a folder to
// go into it, the path above to go back up; mark lines in the margin to move them to the Trash or delete them
// together. A folder on another disk, or one that was not counted, says so and has no size.
Column {
    id: root
    required property var page
    spacing: 0

    readonly property var v: Disk.view
    readonly property var entries: v.entries || []
    readonly property real most: entries.length ? Math.max(1, entries[0].s) : 1
    property int shown: 60                  // lines drawn; "Show more" adds
    onVChanged: { if (v.path !== _lastPath) { shown = 60; marks = ({}); _lastPath = v.path; } }
    property string _lastPath: ""
    property var marks: ({})                // path → bytes
    function toggle(p, s) { const m = Object.assign({}, marks); if (m[p] !== undefined) delete m[p]; else m[p] = s; marks = m; }
    function full(e) { return (v.path === "/" ? "" : v.path) + "/" + e.n; }

    // the path, a part at a time, ~ for home
    readonly property var crumbs: {
        const p = v.path || "", out = [];
        if (!p) return out;
        let start = 0, acc = "";
        if (S.under(p, Disk.home)) { out.push({ name: "~", path: Disk.home }); acc = Disk.home; start = Disk.home.length; }
        else out.push({ name: "/", path: "/" });
        for (const part of p.slice(start).split("/").filter(x => x)) { acc = acc.replace(/\/$/, "") + "/" + part; out.push({ name: part, path: acc }); }
        return out;
    }


    // where we are, and the count it comes from
    Item {
        width: parent.width; height: Theme.px(56)
        Flow {
            id: path
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - status.width - Theme.px(24)
            spacing: Theme.px(2)
            Repeater {
                model: root.crumbs
                Row {
                    id: crumb
                    required property var modelData
                    required property int index
                    spacing: Theme.px(2)
                    Text {
                        visible: crumb.index > 1 || crumb.index === 1 && root.crumbs[0].name !== "/"
                        text: "/"; color: Theme.ink4; font.family: Theme.fMono; font.pixelSize: Theme.px(14)
                    }
                    Text {
                        text: crumb.modelData.name
                        color: crumb.index === root.crumbs.length - 1 ? Theme.ink : ch.containsMouse ? Theme.ink : Theme.ink3
                        font.family: Theme.fMono; font.pixelSize: Theme.px(14)
                        font.underline: ch.containsMouse && crumb.index < root.crumbs.length - 1
                        MouseArea { id: ch; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Disk.open(crumb.modelData.path) }
                    }
                }
            }
            Text {
                visible: root.v.counted !== undefined
                leftPadding: Theme.px(14)
                text: root.v.counted ? S.size(root.v.size) + " · " + S.things(root.v.items) : ""
                color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(12.5)
            }
        }
        Row {
            id: status
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: Theme.px(14)
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Disk.scanning ? "Counting " + S.tilde(Disk.scanning, Disk.home) + "… " + S.count(Disk.scanFiles) + " files"
                    : Disk.countRoot ? "Counted " + S.since(Disk.countAt) + (Disk.scanErrors ? " · " + Disk.scanErrors + " unreadable" : "")
                    : ""
                color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
                // a slow breath while counting
                SequentialAnimation on opacity {
                    running: !!Disk.scanning; loops: Animation.Infinite
                    onRunningChanged: if (!running) parent.opacity = 1
                    NumberAnimation { to: 0.45; duration: 700; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
                }
            }
            TextButton {
                visible: !Disk.scanning && !!root.v.path
                quiet: true
                // a folder outside the count is counted on its own
                text: root.v.counted ? "Count again" : "Count this folder"
                onClicked: Disk.scan(root.v.counted ? Disk.countRoot : root.v.path)
            }
            TextButton {
                visible: !Disk.scanning && Disk.scanErrors > 0 && S.under(root.v.path, Disk.countRoot) && !S.under(Disk.countRoot, Disk.home)
                quiet: true
                text: "As administrator"
                onClicked: Disk.scan(Disk.countRoot, true)
            }
        }
    }

    Text {
        visible: !!root.v.error
        width: parent.width; bottomPadding: Theme.px(12)
        text: "Cannot read this folder: " + (root.v.error || "")
        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(13)
    }
    // up a level
    StorageLine {
        visible: !!root.v.path && root.v.path !== "/"
        name: ".."
        sub: ""
        icon: "chevron-left"
        markable: false; canOpen: false; canTrash: false; clickable: true
        onClicked: Disk.open(S.dir(root.v.path))
    }
    Repeater {
        model: root.entries.slice(0, root.shown)
        StorageLine {
            required property var modelData
            readonly property var e: modelData
            readonly property string p: root.full(e)
            name: e.n
            icon: e.k === "d" ? "folder" : e.k === "o" ? "hard-drive" : "file"
            tag: e.k === "o" ? "another disk" : e.f & 2 ? "node_modules" : e.f & 1 ? "cache" : e.k === "d" && e.s < 0 ? "not counted" : e.k === "l" ? "link" : ""
            dim: e.s < 0
            sizeText: e.s < 0 ? "" : S.size(e.s)
            frac: e.s < 0 ? -1 : e.s / root.most
            clickable: e.k === "d" || e.k === "o"
            marked: root.marks[p] !== undefined
            markable: e.k !== "o"
            canTrash: e.k !== "o"
            onClicked: Disk.open(p)
            onMark: root.toggle(p, e.s)
            onOpenIt: root.page.reveal(p, e.k === "d" || e.k === "o")
            onTrashIt: root.page.remove([p], "trash", ({ [p]: e.s }))
        }
    }
    Item {
        visible: root.entries.length > root.shown || !!(root.v.rest && root.v.rest.n > 0)
        width: parent.width; height: Theme.px(48)
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: {
                const hidden = root.entries.slice(root.shown), r = root.v.rest || { n: 0, s: 0 };
                const n = hidden.length + r.n, s = hidden.reduce((a, e) => a + Math.max(0, e.s), 0) + r.s;
                return n + " smaller · " + S.size(s);
            }
            color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
        }
        TextButton {
            visible: root.entries.length > root.shown
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            quiet: true
            text: "Show more"
            onClicked: root.shown += 100
        }
    }
    Text {
        visible: !!root.v.path && !root.entries.length && !root.v.error
        width: parent.width; topPadding: Theme.px(14); bottomPadding: Theme.px(14)
        text: "Empty."
        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(13)
    }
    StorageMarks {
        marks: root.marks
        onClear: root.marks = ({})
        onTrash: root.page.remove(Object.keys(root.marks), "trash", root.marks, () => root.marks = ({}))
        onDel: root.page.remove(Object.keys(root.marks), "rm", root.marks, () => root.marks = ({}))
    }
    Item { width: 1; height: Theme.px(36) }
}
