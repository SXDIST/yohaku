pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs
import qs.services

// The equalizer drawn over the spectrum, on the same log axis: ±12 dB, the zero line dashed, a square
// knob per band sitting on the curve. Drag a knob (left/right: frequency, up/down: gain, relative to where
// the drag began); it is heard on release. Scroll on a knob nudges the gain. Double-click empty space adds
// a band there; right-click a knob removes it.
Item {
    id: root
    readonly property real range: 12
    function yOf(g) { return height / 2 - g / range * (height / 2 - 8); }
    function gOf(y) { return Math.max(-range, Math.min(range, (height / 2 - y) / (height / 2 - 8) * range)); }
    function xOf(f) { return Eq.posOf(f) * width; }
    function fOf(x) { return Eq.freqAt(Math.max(0, Math.min(1, x / width))); }
    property int sel: Eq.bands.length ? Eq.bands[0].i : -1
    readonly property var selBand: Eq.bands.find(b => b.i === sel) || null

    Rectangle { anchors.fill: parent; color: Qt.rgba(11 / 255, 10 / 255, 9 / 255, 0.38) }
    // zero line, dashed
    Row {
        y: Math.round(root.height / 2); spacing: 4
        Repeater { model: Math.ceil(root.width / 6); Rectangle { width: 2; height: 1; color: Qt.rgba(Theme.ink.r, Theme.ink.g, Theme.ink.b, 0.28) } }
    }
    Text { anchors.right: parent.right; anchors.rightMargin: 2; y: root.height / 2 - height - 4; text: "0 dB"; color: Qt.rgba(Theme.ink.r, Theme.ink.g, Theme.ink.b, 0.45); font.family: Theme.fMono; font.pixelSize: Theme.px(10) }
    // the selected band's frequency line
    Rectangle { visible: !!root.selBand; x: root.selBand ? Math.round(root.xOf(root.selBand.f)) : 0; width: 1; height: parent.height; color: Qt.rgba(Theme.ink.r, Theme.ink.g, Theme.ink.b, 0.35) }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Theme.ink; strokeWidth: 1.5; fillColor: "transparent"
            joinStyle: ShapePath.RoundJoin
            PathPolyline {
                path: {
                    const c = Eq.curve, n = c.length, pts = [];
                    for (let i = 0; i < n; i++) pts.push(Qt.point(i / (n - 1) * root.width, root.yOf(Math.max(-root.range * 1.3, Math.min(root.range * 1.3, c[i])))));
                    return pts;
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onDoubleClicked: ev => { const i = Eq.addBand(root.fOf(ev.x), root.gOf(ev.y)); if (i >= 0) root.sel = i; }
    }

    // the model is the count, not the array: a drag rewrites the bands on every move, and the knob
    // under the pointer must survive that
    Repeater {
        model: Eq.bands.length
        Rectangle {
            id: knob
            required property int index
            readonly property var modelData: Eq.bands[index] || ({ i: -1, f: 1000, g: 0, type: "" })
            readonly property bool on: root.sel === modelData.i
            x: root.xOf(modelData.f) - width / 2
            y: root.yOf(Math.max(-root.range * 1.3, Math.min(root.range * 1.3, Eq.at(modelData.f)))) - height / 2
            width: 9; height: 9
            color: on ? Theme.ink : Theme.base
            border.width: 1; border.color: Theme.ink
            scale: drag.containsMouse || drag.pressed ? 1.3 : 1
            Behavior on scale { NumberAnimation { duration: Theme.mFast } }
            MouseArea {
                id: drag
                anchors.fill: parent; anchors.margins: -8
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.SizeAllCursor
                preventStealing: true
                property point start
                property real f0
                property real g0
                onPressed: ev => {
                    root.sel = knob.modelData.i;
                    if (ev.button === Qt.RightButton) { Eq.removeBand(knob.modelData.i); return; }
                    start = mapToItem(root, ev.x, ev.y); f0 = knob.modelData.f; g0 = knob.modelData.g;
                }
                onPositionChanged: ev => {
                    if (!pressed || !(pressedButtons & Qt.LeftButton)) return;
                    const p = mapToItem(root, ev.x, ev.y);
                    const dg = (start.y - p.y) / (root.height / 2 - 8) * root.range;
                    Eq.setBand(knob.modelData.i, root.fOf(root.xOf(f0) + p.x - start.x), g0 + dg);
                }
                onReleased: ev => { if (ev.button === Qt.LeftButton) Eq.commit(); }
                onWheel: ev => { root.sel = knob.modelData.i; Eq.setBand(knob.modelData.i, knob.modelData.f, knob.modelData.g + (ev.angleDelta.y > 0 ? 0.5 : -0.5)); wheelCommit.restart(); }
            }
        }
    }
    Timer { id: wheelCommit; interval: 400; onTriggered: Eq.commit() }

    Text {
        visible: !!root.selBand
        readonly property real kx: root.selBand ? root.xOf(root.selBand.f) : 0
        x: kx + 12 + width > root.width ? kx - 12 - width : kx + 12
        y: root.selBand ? Math.max(0, root.yOf(Eq.at(root.selBand.f)) - 12 - height) : 0
        text: root.selBand ? (root.selBand.f >= 1000 ? (root.selBand.f / 1000).toFixed(root.selBand.f % 1000 ? 1 : 0) + "k" : root.selBand.f) + " Hz  "
            + Eq._db(root.selBand.g) + "  " + root.selBand.type : ""
        color: Theme.ink; font.family: Theme.fMono; font.pixelSize: Theme.px(12)
    }
    Text {
        visible: Eq.bands.length === 0
        anchors.centerIn: parent
        text: "Flat. Double-click to add a band."
        color: Theme.ink3; font.family: Theme.fDisplay; font.italic: true; font.pixelSize: Theme.px(15)
    }
}
