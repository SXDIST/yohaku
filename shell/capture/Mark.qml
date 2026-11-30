import QtQuick
import QtQuick.Shapes
import qs
import "marks.js" as M

// One mark of the editor (marks.js has its shape), drawn in the picture's own pixels over the whole paper.
// `base`: the picture, which a "hide" mark shows coarsely pixelated.
Item {
    id: root
    property var m: null
    property Item base: null
    property bool selected: false
    readonly property string kind: m ? m.k : ""
    readonly property color c: m ? m.c : "white"
    readonly property real s: m ? m.s : 1
    readonly property var bb: m ? M.bounds(m) : ({ x: 0, y: 0, w: 0, h: 0 })

    // the marker: one layer, so where the stroke crosses itself it is no darker
    opacity: kind === "marker" ? 0.42 : 1
    layer.enabled: kind === "marker"

    // pen, marker, line, arrow, oval
    Shape {
        visible: root.kind === "pen" || root.kind === "marker" || root.kind === "line" || root.kind === "arrow" || root.kind === "oval"
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: root.c
            strokeWidth: root.kind === "marker" ? root.s * 3.2 : root.s
            fillColor: "transparent"
            capStyle: root.kind === "marker" ? ShapePath.SquareCap : ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathPolyline {
                path: {
                    const m = root.m;
                    if (!m) return [];
                    if (m.k === "pen" || m.k === "marker") {
                        const out = [];
                        for (let i = 0; i < m.p.length; i += 2) out.push(Qt.point(m.p[i], m.p[i + 1]));
                        if (out.length === 1) out.push(Qt.point(m.p[0] + 0.01, m.p[1]));
                        return out;
                    }
                    if (m.k === "line") return [Qt.point(m.a[0], m.a[1]), Qt.point(m.b[0], m.b[1])];
                    if (m.k === "arrow") { const ar = M.arrow(m); return [Qt.point(m.a[0], m.a[1]), Qt.point(ar.end[0], ar.end[1])]; }
                    return [];
                }
            }
            PathAngleArc {
                centerX: root.kind === "oval" ? (root.m.a[0] + root.m.b[0]) / 2 : 0
                centerY: root.kind === "oval" ? (root.m.a[1] + root.m.b[1]) / 2 : 0
                radiusX: root.kind === "oval" ? Math.abs(root.m.b[0] - root.m.a[0]) / 2 : 0
                radiusY: root.kind === "oval" ? Math.abs(root.m.b[1] - root.m.a[1]) / 2 : 0
                startAngle: 0; sweepAngle: root.kind === "oval" ? 360 : 0
                moveToStart: true
            }
        }
    }
    // the arrow's head
    Shape {
        visible: root.kind === "arrow"
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: root.c; strokeWidth: Math.max(1, root.s * 0.5)
            fillColor: root.c
            joinStyle: ShapePath.RoundJoin
            PathPolyline {
                path: {
                    if (root.kind !== "arrow") return [];
                    const h = M.arrow(root.m).head;
                    return [Qt.point(h[0][0], h[0][1]), Qt.point(h[1][0], h[1][1]), Qt.point(h[2][0], h[2][1]), Qt.point(h[0][0], h[0][1])];
                }
            }
        }
    }
    // the box: its stroke centred on the edge, as the other shapes
    Rectangle {
        visible: root.kind === "box"
        x: root.bb.x; y: root.bb.y; width: root.bb.w; height: root.bb.h
        color: "transparent"; border.width: root.s; border.color: root.c
    }
    // a number in a disc
    Rectangle {
        visible: root.kind === "number"
        x: root.bb.x; y: root.bb.y; width: root.bb.w; height: root.bb.h; radius: width / 2
        color: root.c
        Text {
            anchors.centerIn: parent
            text: root.m && root.m.n !== undefined ? root.m.n : ""
            color: root.kind === "number" ? M.onColour(String(root.c)) : "black"
            font.family: Theme.fMono; font.pixelSize: parent.width * 0.55; font.weight: Font.DemiBold
        }
    }
    // text
    Text {
        id: label
        visible: root.kind === "text"
        x: root.m && root.m.a ? root.m.a[0] : 0; y: root.m && root.m.a ? root.m.a[1] : 0
        text: root.m && root.m.t || ""
        color: root.c
        font.family: Theme.fUi; font.pixelSize: root.m ? M.textSize(root.m) : 12; font.weight: Font.Medium
        style: Text.Outline; styleColor: Qt.rgba(0, 0, 0, 0.35)
    }
    // hidden: the picture under it in coarse squares
    ShaderEffectSource {
        visible: root.kind === "hide" && !!root.base
        x: root.bb.x; y: root.bb.y; width: root.bb.w; height: root.bb.h
        sourceItem: visible ? root.base : null
        sourceRect: Qt.rect(root.bb.x, root.bb.y, root.bb.w, root.bb.h)
        readonly property real cell: root.base ? Math.max(8, Math.round(Math.max(root.base.width, root.base.height) / 140)) : 8
        textureSize: Qt.size(Math.max(1, Math.ceil(root.bb.w / cell)), Math.max(1, Math.ceil(root.bb.h / cell)))
        smooth: false
        hideSource: false
    }
    // selected: a dashed frame round it
    Shape {
        id: selShape
        visible: root.selected
        x: root.bb.x - pad; y: root.bb.y - pad
        readonly property real pad: Math.max(4, root.s)
        readonly property real ws: root.base ? Math.max(1, root.base.width / 900) : 1
        width: root.bb.w + 2 * pad; height: root.bb.h + 2 * pad
        ShapePath {
            strokeColor: Theme.ink; strokeWidth: selShape.ws; fillColor: "transparent"
            strokeStyle: ShapePath.DashLine; dashPattern: [4, 3]
            startX: 0; startY: 0
            PathLine { x: root.bb.w + 2 * selShape.pad; y: 0 }
            PathLine { x: root.bb.w + 2 * selShape.pad; y: root.bb.h + 2 * selShape.pad }
            PathLine { x: 0; y: root.bb.h + 2 * selShape.pad }
            PathLine { x: 0; y: 0 }
        }
    }
}
