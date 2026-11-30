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

    function v4(a, i) { return Qt.vector4d(a[i] || 0, a[i + 1] || 0, a[i + 2] || 0, a[i + 3] || 0); }
    property vector4d b0: v4(values, 0);   property vector4d b1: v4(values, 4);   property vector4d b2: v4(values, 8);   property vector4d b3: v4(values, 12)
    property vector4d b4: v4(values, 16);  property vector4d b5: v4(values, 20);  property vector4d b6: v4(values, 24);  property vector4d b7: v4(values, 28)
    property vector4d b8: v4(values, 32);  property vector4d b9: v4(values, 36);  property vector4d b10: v4(values, 40); property vector4d b11: v4(values, 44)
    property vector4d b12: v4(values, 48); property vector4d b13: v4(values, 52); property vector4d b14: v4(values, 56); property vector4d b15: v4(values, 60)
    property vector4d p0: v4(peakValues, 0);   property vector4d p1: v4(peakValues, 4);   property vector4d p2: v4(peakValues, 8);   property vector4d p3: v4(peakValues, 12)
    property vector4d p4: v4(peakValues, 16);  property vector4d p5: v4(peakValues, 20);  property vector4d p6: v4(peakValues, 24);  property vector4d p7: v4(peakValues, 28)
    property vector4d p8: v4(peakValues, 32);  property vector4d p9: v4(peakValues, 36);  property vector4d p10: v4(peakValues, 40); property vector4d p11: v4(peakValues, 44)
    property vector4d p12: v4(peakValues, 48); property vector4d p13: v4(peakValues, 52); property vector4d p14: v4(peakValues, 56); property vector4d p15: v4(peakValues, 60)

    fragmentShader: Qt.resolvedUrl("../shaders/spectrum.frag.qsb")
}
