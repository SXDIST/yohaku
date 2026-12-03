pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import "search.js" as Search

// The launcher's right side: the selected item. Its icon as a halftone of dots in a ticked field (the dots
// switch on in Bayer order whenever the selection moves), the name in the display serif, a few facts, and
// what Enter and Tab will do.
Item {
    id: root
    property var row: null                   // the selected row (null while the rows are actions)
    property var item: null                  // the app or window behind it
    property real calc: NaN
    property int uses: 0
    property real last: 0
    property real maxHeight: Infinity        // the icon's field shrinks (down to a point) to keep the whole within it

    readonly property bool isCalc: !!row && row.kind === "calc"
    readonly property bool isWindow: !!item && item.kind === "window"
    implicitHeight: body.implicitHeight + Theme.px(34 + 30)

    // the reveal restarts whenever another item is shown
    readonly property string key: isCalc ? "calc" : (item ? item.key : "")
    property real reveal: 0
    onKeyChanged: { reveal = 0; dither.restart(); }
    Component.onCompleted: dither.restart()
    NumberAnimation { id: dither; target: root; property: "reveal"; from: 0; to: 1; duration: 300; easing.type: Easing.OutQuad }

    function pad2(n) { return String(n).padStart(2, "0"); }
    readonly property var facts: {
        const it = item;
        if (!it) return [];
        if (it.kind === "window") return [["workspace", pad2(it.win.ws)]];
        const out = [["category", (it.cat || "app").toUpperCase()]];
        if (it.openOn) out.push(["open on", pad2(it.openOn) + (it.windows > 1 ? " · " + it.windows + " windows" : "")]);
        if (uses) out.push(["launched", (uses === 1 ? "once" : uses + " times") + (last ? " · last " + Search.ago(last) : "")]);
        const run = it.entry.execString || Search.toArray(it.entry.command).join(" ");
        if (run) out.push(["runs", run]);
        return out;
    }
    readonly property var acts: {
        if (isCalc) return [["Copy to clipboard", "↵"]];
        const it = item;
        if (!it) return [];
        if (it.kind === "window") return [["Go to window", "↵"]];
        const out = [["Open", "↵"]];
        if (it.openOn) out.push(["Go to its window", ""]);
        const a = it.entry.actions || [];
        for (let i = 0; i < a.length && out.length < 4; i++) out.push([a[i].name, ""]);
        if (out.length > 1) out[1][1] = "⇥";            // Tab lists them all
        return out;
    }

    Column {
        id: body
        x: Theme.px(40); y: Theme.px(34)
        width: parent.width - Theme.px(80)

        // the field: faint dot grid, the icon in dots, corner ticks
        Item {
            id: field
            anchors.horizontalCenter: parent.horizontalCenter
            // the rest of the side: everything but this field (summed apart, so the size does not depend on itself)
            readonly property real rest: {
                let h = Theme.px(34 + 30);
                for (const c of body.children) if (c !== field && c.visible) h += c.height;
                return h;
            }
            width: Math.round(Math.max(Theme.px(120), Math.min(Theme.px(300), root.maxHeight - rest))); height: width
            AppIcon {
                anchors.fill: parent
                dots: true; cells: 50; inset: 0.1
                icon: root.isCalc || !root.item ? "" : root.item.icon || ""
                progress: root.reveal
            }
            Text {   // the calculator has no icon: its result fills the field
                visible: root.isCalc
                anchors.centerIn: parent
                width: parent.width - Theme.px(40)
                horizontalAlignment: Text.AlignHCenter
                fontSizeMode: Text.HorizontalFit; minimumPixelSize: Theme.px(24)
                text: root.isCalc ? String(root.calc) : ""
                color: Theme.ink; opacity: root.reveal
                font.family: Theme.fDisplay; font.pixelSize: Theme.px(96); font.weight: Font.Light
            }
            Ticks { color: Theme.ink3 }
        }
        Item { width: 1; height: Theme.px(30) }

        Text {
            width: parent.width
            text: root.isCalc ? "= " + root.calc : (root.item ? root.item.name : "")
            wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
            color: Theme.ink
            font.family: Theme.fDisplay; font.pixelSize: Theme.px(38); font.weight: Font.Light
            font.letterSpacing: -Theme.px(38) * 0.01
        }
        Text {
            width: parent.width
            topPadding: Theme.px(10)
            visible: text !== ""
            text: root.isCalc ? "Arithmetic in the query line"
                : !root.item ? "" : root.isWindow ? (root.item.app || "") : (root.item.comment || root.item.generic || "")
            wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
            color: Theme.ink2
            font.family: Theme.fDisplay; font.pixelSize: Theme.px(17); font.weight: Font.Light; font.italic: true
        }

        Grid {
            visible: root.facts.length > 0
            topPadding: Theme.px(24)
            columns: 2; rowSpacing: Theme.px(9); columnSpacing: 0
            Repeater {
                model: root.facts.length * 2
                Text {
                    required property int index
                    readonly property bool isKey: index % 2 === 0
                    width: isKey ? Theme.px(110) : body.width - Theme.px(110)
                    text: root.facts[Math.floor(index / 2)][isKey ? 0 : 1]
                    elide: Text.ElideRight
                    color: isKey ? Theme.ink3 : Theme.ink2
                    font.family: Theme.fMono; font.pixelSize: Theme.px(12)
                    renderType: Text.NativeRendering
                }
            }
        }

        Item { width: 1; height: Theme.px(28); visible: root.acts.length > 0 }
        Rectangle { width: parent.width; height: 1; color: Theme.ink4; visible: root.acts.length > 0 }
        Column {
            topPadding: Theme.px(18)
            width: parent.width
            spacing: Theme.px(4)
            Repeater {
                model: root.acts
                Item {
                    required property var modelData
                    width: parent.width; height: Theme.px(26)
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - Theme.px(40); elide: Text.ElideRight
                        text: parent.modelData[0]
                        color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(13.5)
                    }
                    Key {
                        visible: parent.modelData[1] !== ""
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        text: parent.modelData[1]
                    }
                }
            }
        }
    }
}
