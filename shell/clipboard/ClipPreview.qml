pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import qs.services
import "clip.js" as C

// The clipboard's right side: the chosen entry whole. A picture as it is, arriving in Bayer dots when the choice
// moves (shaders/dotreveal.frag); a colour as a swatch with its values; a link as its site in the display serif
// and the address under it; text and code as they are, up to what fits, faded at the foot. Then a few facts and
// what the keys do with it; the words are buttons too.
Item {
    id: root
    property var it: null
    property string dir: ""
    property string app: ""
    property real clock: Date.now()
    property bool pinned: false
    property bool now: false
    signal act(string what)                  // paste · copy · pin · open · edit · remove

    readonly property string kind: it ? C.kindOf(it) : ""
    readonly property var swatch: kind === "colour" ? C.colour(it.text) : null
    readonly property bool mono: kind === "code" || kind === "path"
    // a short line (a number, a few words) reads big, in the display face
    readonly property bool big: !!it && (kind === "text" || kind === "number") && (it.chars || 0) < 80 && (it.lines || 1) <= 1
    // the field takes what the facts and the actions at the foot leave
    readonly property real fieldH: Math.max(Theme.px(100), height - body.y - field.y - Theme.px(28 + 24 + 24) - foot.height)   // 28: the “and N more” line

    // the reveal starts again whenever another entry is shown
    property string key: it ? it.id : ""
    property real reveal: 0
    onKeyChanged: { reveal = 0; dither.restart(); }
    Component.onCompleted: dither.restart()
    NumberAnimation { id: dither; target: root; property: "reveal"; from: 0; to: 1; duration: 360; easing.type: Easing.OutQuad }

    readonly property var facts: {
        const it = root.it;
        if (!it) return [];
        const out = [["copied", C.whenLong(it.at, clock, Prefs.clock24)]];
        if (app) out.push(["from", app]);
        if (it.kind === "image") out.push(["size", (it.w ? it.w + " × " + it.h + " · " : "") + (it.mime || "").replace("image/", "").toUpperCase() + " · " + C.bytes(it.bytes || 0)]);
        else out.push(["length", C.count(it.chars, "character", "characters") + (it.lines > 1 ? " · " + C.count(it.lines, "line", "lines") : "")]);
        if (swatch) out.push(["values", "rgb " + swatch.slice(0, 3).map(v => Math.round(v * 255)).join(" ") + (swatch[3] < 1 ? " · " + Math.round(swatch[3] * 100) + "%" : "")]);
        if (pinned && it.pinnedAt) out.push(["pinned", C.whenLong(it.pinnedAt, clock, Prefs.clock24)]);
        return out;
    }
    // [what, word, key]
    readonly property var acts: {
        if (!it) return [];
        const paste = Prefs.data.clipPaste;
        const out = [["paste", paste ? "Paste" : "Copy", "↵"], ["copy", paste ? "Copy only" : "Paste", "⇧↵"],
                     ["pin", pinned ? "Unpin" : "Pin, so it stays", "⇥"]];
        if (kind === "link" || kind === "path" || kind === "email") out.push(["open", kind === "link" ? "Open the link" : kind === "email" ? "Write to it" : "Open", "⌃O"]);
        if (kind === "image") out.push(["open", "Open the picture", "⌃O"], ["edit", "Draw on it", "⌃E"]);
        out.push(["remove", "Remove", "Del"]);
        return out;
    }

    Column {
        id: body
        x: Theme.px(40); y: Theme.px(30)
        width: parent.width - Theme.px(80)

        TypeOn {
            label: true
            to: !root.it ? "" : (C.WORD[root.kind] + (root.now ? " · on the clipboard" : "") + (root.pinned ? " · pinned" : "")).toUpperCase()
            step: 18
        }
        Item { width: 1; height: Theme.px(14) }

        // ── the field: the entry itself, in corner ticks
        Item {
            id: field
            width: parent.width; height: root.fieldH
            opacity: root.it ? 1 : 0

            // a picture
            Image {
                id: pic
                visible: false
                source: root.kind === "image" && root.dir ? "file://" + root.dir + "/" + root.it.file : ""
                sourceSize: Qt.size(Math.round(field.width * 1.5), Math.round(field.height * 1.5))
                asynchronous: true; smooth: true; cache: false
            }
            ShaderEffect {
                visible: root.kind === "image" && pic.status === Image.Ready
                readonly property real k: pic.implicitWidth && pic.implicitHeight ? Math.min(field.width / pic.implicitWidth, field.height / pic.implicitHeight, 1.5) : 1
                width: Math.round(pic.implicitWidth * k); height: Math.round(pic.implicitHeight * k)
                anchors.centerIn: parent
                property variant source: pic
                property vector2d size: Qt.vector2d(width, height)
                property real cell: Theme.px(4)
                property real progress: root.reveal
                fragmentShader: Qt.resolvedUrl("../shaders/dotreveal.frag.qsb")
            }
            Text {
                visible: root.kind === "image" && pic.status === Image.Error
                anchors.centerIn: parent
                text: "The picture is gone."; color: Theme.ink3
                font.family: Theme.fDisplay; font.italic: true; font.pixelSize: Theme.px(15)
            }

            // a colour
            Rectangle {
                visible: !!root.swatch
                width: Theme.px(160); height: width
                anchors.verticalCenter: parent.verticalCenter
                color: root.swatch ? Qt.rgba(root.swatch[0], root.swatch[1], root.swatch[2], root.swatch[3]) : "transparent"
                border.width: 1; border.color: Theme.ink4
                transform: Scale { origin.x: Theme.px(80); origin.y: Theme.px(80); xScale: 0.92 + 0.08 * root.reveal; yScale: xScale }
                opacity: root.reveal
            }
            Text {
                visible: !!root.swatch
                x: Theme.px(160 + 28); anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x
                text: root.swatch ? root.it.text.trim() : ""
                elide: Text.ElideRight
                color: Theme.ink
                font.family: Theme.fDisplay; font.pixelSize: Theme.px(34); font.weight: Font.Light
            }

            // a link: its site big, the address under it
            Column {
                visible: root.kind === "link"
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                spacing: Theme.px(14)
                opacity: root.reveal
                Text {
                    width: parent.width
                    text: {
                        if (root.kind !== "link") return "";
                        const m = /^(?:\w+:\/\/)?(?:www\.)?([^\/?#:]+)/i.exec(root.it.text.trim());
                        return m ? m[1] : root.it.text.trim();
                    }
                    elide: Text.ElideRight
                    color: Theme.ink
                    font.family: Theme.fDisplay; font.pixelSize: Theme.px(38); font.weight: Font.Light
                    font.letterSpacing: -Theme.px(38) * 0.01
                }
                Text {
                    width: parent.width
                    text: root.kind === "link" ? root.it.text.trim() : ""
                    wrapMode: Text.WrapAnywhere; maximumLineCount: 5; elide: Text.ElideRight
                    color: Theme.ink2; font.family: Theme.fMono; font.pixelSize: Theme.px(12.5)
                    lineHeight: 1.25
                }
            }

            // text and the rest: as it is, as much as fits, the foot fading into the panel
            Item {
                visible: root.it && root.kind !== "image" && root.kind !== "link" && !root.swatch
                anchors.fill: parent
                clip: true
                opacity: root.reveal
                transform: Translate { y: (1 - root.reveal) * Theme.px(6) }
                Text {
                    id: whole
                    width: parent.width
                    text: root.it && root.it.text ? root.it.text.replace(/\t/g, "    ") : ""
                    textFormat: Text.PlainText
                    wrapMode: root.mono ? Text.WrapAnywhere : Text.Wrap
                    color: Theme.ink
                    lineHeight: root.mono ? 1.2 : 1.3
                    font.family: root.mono ? Theme.fMono : root.big ? Theme.fDisplay : Theme.fUi
                    font.pixelSize: root.mono ? Theme.px(12.5) : root.big ? Theme.px(root.kind === "number" ? 44 : 30) : Theme.px(14)
                    font.weight: root.big ? Font.Light : Font.Normal
                }
                Rectangle {
                    visible: whole.height > parent.height
                    anchors.bottom: parent.bottom
                    width: parent.width; height: Theme.px(64)
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0) }
                        GradientStop { position: 1; color: Theme.base }
                    }
                }
            }
        }
        // how much more there is than the field shows
        Text {
            id: more
            topPadding: Theme.px(8)
            visible: text !== ""
            text: {
                const it = root.it;
                if (!it || it.kind === "image" || root.kind === "link" || root.swatch) return "";
                if (whole.height <= root.fieldH && (it.chars || 0) <= (it.text || "").length) return "";
                const shown = whole.height > root.fieldH ? Math.max(1, Math.floor(root.fieldH / (whole.height / Math.max(1, whole.lineCount)))) : whole.lineCount;
                const rest = Math.max(0, (it.lines || 1) - shown);
                return rest > 0 ? "and " + C.count(rest, "more line", "more lines") : "and " + C.count(it.chars - (it.text || "").length, "more character", "more characters");
            }
            color: Theme.ink3; font.family: Theme.fDisplay; font.italic: true; font.pixelSize: Theme.px(13)
        }

    }
    // the facts and what can be done, at the foot: they stay put while the choice moves
    Column {
        id: foot
        x: body.x; width: body.width
        anchors { bottom: parent.bottom; bottomMargin: Theme.px(24) }
        Grid {
            visible: root.facts.length > 0
            columns: 2; rowSpacing: Theme.px(8); columnSpacing: 0
            Repeater {
                model: root.facts.length * 2
                Text {
                    required property int index
                    readonly property bool isKey: index % 2 === 0
                    width: isKey ? Theme.px(90) : foot.width - Theme.px(90)
                    text: root.facts[Math.floor(index / 2)][isKey ? 0 : 1]
                    elide: Text.ElideRight
                    color: isKey ? Theme.ink3 : Theme.ink2
                    font.family: Theme.fMono; font.pixelSize: Theme.px(12)
                    renderType: Text.NativeRendering
                }
            }
        }

        Item { width: 1; height: Theme.px(22); visible: root.acts.length > 0 }
        Rectangle { width: parent.width; height: 1; color: Theme.ink4; visible: root.acts.length > 0 }
        Column {
            topPadding: Theme.px(10)
            width: parent.width
            Repeater {
                model: root.acts
                Item {
                    id: actRow
                    required property var modelData
                    width: parent.width; height: Theme.px(30)
                    Rectangle { anchors.fill: parent; anchors.leftMargin: -Theme.px(10); anchors.rightMargin: -Theme.px(10)
                        color: actHit.pressed ? Theme.press : Theme.hover; opacity: actHit.containsMouse ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Theme.mFast } } }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - Theme.px(56); elide: Text.ElideRight
                        text: actRow.modelData[1]
                        color: actRow.modelData[0] === "remove" ? (actHit.containsMouse ? Theme.signal : Theme.ink3) : actHit.containsMouse ? Theme.ink : Theme.ink2
                        Behavior on color { ColorAnimation { duration: Theme.mFast } }
                        font.family: Theme.fUi; font.pixelSize: Theme.px(13.5)
                    }
                    Key { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: actRow.modelData[2] }
                    MouseArea { id: actHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.act(actRow.modelData[0]) }
                }
            }
        }
    }
}
