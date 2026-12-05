import QtQuick
import qs

// Dot-matrix spectrum (shaders/spectrum.frag): one GPU quad, however many dots. `values` and `peakValues`
// are 64 numbers in 0..1 (Cava service); the item's size follows cols × rows.
ShaderEffect {
    id: root
    property var values: []
    property var peakValues: []
    property real cols: 5
    property real rows: 4
    property real dotSize: 2
    property real gap: 1
    property real off: 0.055
    property bool showPeaks: false

    implicitWidth: cols * (dotSize + gap) - gap
    implicitHeight: rows * (dotSize + gap) - gap

    property color color: Theme.ink
    readonly property vector4d ink: Qt.vector4d(color.r, color.g, color.b, 1)
    readonly property size size: Qt.size(width, height)
    readonly property real peaks: showPeaks ? 1 : 0

    // The shader lights whole dots: a column shows max(1, round(value × rows)) of them (and a peak dot at
    // round(peak × rows)). New values that light the same dots draw the same picture, so they are not handed
    // on: no uniforms change and the window draws no frame (the bar's wide visualizer skips ~1 frame in 10
    // while music plays, the narrow one ~6 in 7, a quiet song more). `_lit` is that count per column,
    // worked out exactly as spectrum.frag does it.
    property var _v: []
    property var _p: []
    property string _lit: ""
    function _band(a, t) {
        const x = Math.min(1, Math.max(0, t)) * 63, i = Math.floor(x), j = Math.min(i + 1, 63), f = x - i;
        return (a[i] || 0) * (1 - f) + (a[j] || 0) * f;
    }
    function _gate() {
        const n = Math.max(0, Math.ceil(cols)), r = rows, pk = showPeaks;
        let lit = cols + "x" + r + (pk ? "p" : "") + ":";
        for (let c = 0; c < n; c++) {
            const t = cols > 1 ? c / (cols - 1) : 0;
            lit += Math.max(1, Math.floor(_band(values, t) * r + 0.5)) + ",";
            if (pk) lit += Math.floor(_band(peakValues, t) * r + 0.5) + ",";
        }
        if (lit === _lit) return;
        _lit = lit;
        _v = values;
        _p = peakValues;
    }
    onValuesChanged: _gate()
    onPeakValuesChanged: _gate()
    onColsChanged: _gate()
    onRowsChanged: _gate()
    onShowPeaksChanged: _gate()
    Component.onCompleted: _gate()

    function v4(a, i) { return Qt.vector4d(a[i] || 0, a[i + 1] || 0, a[i + 2] || 0, a[i + 3] || 0); }
    property vector4d b0: v4(_v, 0);   property vector4d b1: v4(_v, 4);   property vector4d b2: v4(_v, 8);   property vector4d b3: v4(_v, 12)
    property vector4d b4: v4(_v, 16);  property vector4d b5: v4(_v, 20);  property vector4d b6: v4(_v, 24);  property vector4d b7: v4(_v, 28)
    property vector4d b8: v4(_v, 32);  property vector4d b9: v4(_v, 36);  property vector4d b10: v4(_v, 40); property vector4d b11: v4(_v, 44)
    property vector4d b12: v4(_v, 48); property vector4d b13: v4(_v, 52); property vector4d b14: v4(_v, 56); property vector4d b15: v4(_v, 60)
    property vector4d p0: v4(_p, 0);   property vector4d p1: v4(_p, 4);   property vector4d p2: v4(_p, 8);   property vector4d p3: v4(_p, 12)
    property vector4d p4: v4(_p, 16);  property vector4d p5: v4(_p, 20);  property vector4d p6: v4(_p, 24);  property vector4d p7: v4(_p, 28)
    property vector4d p8: v4(_p, 32);  property vector4d p9: v4(_p, 36);  property vector4d p10: v4(_p, 40); property vector4d p11: v4(_p, 44)
    property vector4d p12: v4(_p, 48); property vector4d p13: v4(_p, 52); property vector4d p14: v4(_p, 56); property vector4d p15: v4(_p, 60)

    fragmentShader: Qt.resolvedUrl("../shaders/spectrum.frag.qsb")
}
