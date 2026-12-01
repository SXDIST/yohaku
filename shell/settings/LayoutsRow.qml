pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import qs
import qs.components
import qs.services

// Keyboard layouts (Prefs.kbLayouts, "us,ru"): one chip each, the first is the one niri starts with. A chip
// moves left with its arrow, goes with its cross; Add searches the layouts xkb knows (up to four, xkb's limit).
Item {
    id: root
    width: parent ? parent.width : 0
    implicitHeight: col.implicitHeight + Theme.px(30)

    readonly property var codes: Prefs.kbLayouts.split(",").map(s => s.trim()).filter(s => s)
    // each layout's variant (Prefs.kbVariants, ",phonetic"), kept beside its layout when they move
    readonly property var variants: { const v = (Prefs.data.kbVariants || "").split(","); return codes.map((c, i) => (v[i] || "").trim()); }
    property var all: []                   // [[code, name]] from xkb's list
    property var allVariants: ({})         // code → [[variant, name]]
    function nameOf(c, i) {
        const v = variants[i] || "", x = all.find(a => a[0] === c.split("(")[0]);
        if (v) { const y = (allVariants[c] || []).find(a => a[0] === v); if (y) return y[1]; }
        return x ? x[1] : c;
    }
    // list: codes, or [[code, variant]]
    function put(list) {
        const pairs = list.map(x => Array.isArray(x) ? x : [x, variants[codes.indexOf(x)] || ""]);
        Edits.setMany({ kbLayouts: pairs.map(p => p[0]).join(","), kbVariants: pairs.some(p => p[1]) ? pairs.map(p => p[1]).join(",") : "" }, "Layouts");
    }
    function setVariant(i, v) { put(codes.map((c, k) => [c, k === i ? v : variants[k]])); }
    property int picking: -1               // the chip whose variants are open
    property bool adding: false

    Process {
        running: true
        command: ["sh", "-c", "sed -n '/^! layout/,/^$/p' /usr/share/X11/xkb/rules/evdev.lst | tail -n +2; echo '#'; sed -n '/^! variant/,/^$/p' /usr/share/X11/xkb/rules/evdev.lst | tail -n +2"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [lay, vars] = text.split("#\n");
                root.all = lay.split("\n").map(l => l.trim().match(/^(\S+)\s+(.+)$/)).filter(m => m).map(m => [m[1], m[2]])
                              .sort((a, b) => a[1].localeCompare(b[1]));
                const v = {};
                for (const l of (vars || "").split("\n")) {
                    const m = l.trim().match(/^(\S+)\s+(\S+):\s+(.+)$/);
                    if (m) (v[m[2]] = v[m[2]] || []).push([m[1], m[3]]);
                }
                root.allVariants = v;
            }
        }
    }

    Column {
        id: col
        y: Theme.px(15)
        width: parent.width
        spacing: Theme.px(12)
        Column {
            width: parent.width
            spacing: Theme.px(12)
            Column {
                id: names
                width: parent.width
                spacing: Theme.px(4)
                Text { text: "Layouts"; color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.px(14) }
                Text { width: parent.width; text: "The first one is where every start begins"; color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5); wrapMode: Text.WordWrap }
            }
            Flow {
                id: chips
                width: parent.width
                spacing: Theme.px(8)
                Repeater {
                    model: root.codes
                    Rectangle {
                        id: chip
                        required property string modelData
                        required property int index
                        readonly property int at: index
                        width: inner.implicitWidth + Theme.px(20); height: Theme.px(26)
                        HoverHandler { id: chipHover }
                        color: at === 0 ? Theme.press : chipHover.hovered ? Theme.hover : "transparent"
                        border.width: 1; border.color: chipHover.hovered ? Theme.ink2 : at === 0 ? Theme.ink3 : Theme.ink4
                        Behavior on color { ColorAnimation { duration: Theme.mFast } }
                        Behavior on border.color { ColorAnimation { duration: Theme.mFast } }
                        Row {
                            id: inner
                            anchors.centerIn: parent
                            spacing: Theme.px(8)
                            Icon { visible: chip.at > 0; anchors.verticalCenter: parent.verticalCenter; name: "chevron-left"; size: 13; color: lHit.containsMouse ? Theme.ink : Theme.ink3
                                MouseArea { id: lHit; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: { const l = root.codes.map((c, i) => [c, root.variants[i]]); const m = l.splice(chip.at, 1)[0]; l.splice(chip.at - 1, 0, m); root.put(l); } } }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: chip.modelData.toUpperCase(); color: Theme.ink; font.family: Theme.fMono; font.pixelSize: Theme.px(11.5) }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: root.nameOf(chip.modelData, chip.at); color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5) }
                            // the variant: phonetic, Dvorak, …
                            Icon {
                                id: varIcon
                                visible: (root.allVariants[chip.modelData] || []).length > 0
                                anchors.verticalCenter: parent.verticalCenter; name: "chevron-down"; size: 13; color: vHit.containsMouse || root.picking === chip.at ? Theme.ink : Theme.ink3
                                MouseArea { id: vHit; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: root.picking = root.picking === chip.at ? -1 : chip.at }
                                Loader {
                                    active: root.picking === chip.at
                                    sourceComponent: ChoiceList {
                                        anchorItem: varIcon
                                        opts: [["", "Standard"]].concat(root.allVariants[chip.modelData] || [])
                                        value: root.variants[chip.at] || ""
                                        onPicked: v => root.setVariant(chip.at, v)
                                        onOpenChanged: if (!open) root.picking = -1
                                        Component.onCompleted: show()
                                    }
                                }
                            }
                            Icon { visible: root.codes.length > 1; anchors.verticalCenter: parent.verticalCenter; name: "x"; size: 13; color: xHit.containsMouse ? Theme.ink : Theme.ink3
                                MouseArea { id: xHit; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: root.put(root.codes.map((c, i) => [c, root.variants[i]]).filter((c, i) => i !== chip.at)) } }
                        }
                    }
                }
                TextButton { text: "Add"; visible: root.codes.length < 4; onClicked: { root.adding = !root.adding; if (root.adding) find.forceActiveFocus(); } }
            }
        }
        // ── adding: search the list ──────────────────────────────────────
        Column {
            visible: root.adding
            width: Math.min(parent.width, Theme.px(360))
            spacing: 0
            Item {
                width: parent.width; height: Theme.px(30)
                Icon { anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 14; color: Theme.ink3 }
                TextInput {
                    id: find
                    anchors { left: parent.left; leftMargin: Theme.px(24); right: parent.right; verticalCenter: parent.verticalCenter }
                    color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.px(13.5); clip: true
                    Keys.onPressed: ev => ev.accepted = NiriConf.held(ev, () => Ui.settings = false)   // Super+letter is niri's (Settings)
                    Keys.onEscapePressed: { text = ""; root.adding = false; }
                    Keys.onReturnPressed: { const m = found.model[0]; if (m) { root.put(root.codes.map((c, i) => [c, root.variants[i]]).concat([[m[0], ""]])); text = ""; root.adding = false; } }
                    Text { anchors.fill: parent; visible: !find.text; text: "Language or code"; color: Theme.ink3; font: find.font }
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink4 }
            }
            Repeater {
                id: found
                model: {
                    const q = find.text.trim().toLowerCase();
                    return root.all.filter(a => !root.codes.includes(a[0]) && (!q || a[0].startsWith(q) || a[1].toLowerCase().includes(q))).slice(0, 7);
                }
                Item {
                    id: hitRow
                    required property var modelData
                    width: parent.width; height: Theme.px(32)
                    Rectangle { anchors.fill: parent; color: Theme.hover; opacity: aHit.containsMouse ? 1 : 0 }
                    Text { x: Theme.px(10); width: Theme.px(44); anchors.verticalCenter: parent.verticalCenter; text: hitRow.modelData[0].toUpperCase(); color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11.5) }
                    Text { x: Theme.px(58); width: parent.width - x - Theme.px(10); elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: hitRow.modelData[1]; color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.px(13.5) }
                    MouseArea { id: aHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { root.put(root.codes.map((c, i) => [c, root.variants[i]]).concat([[hitRow.modelData[0], ""]])); find.text = ""; root.adding = false; } }
                }
            }
        }
    }
}
