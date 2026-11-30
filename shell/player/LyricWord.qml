pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import qs

// One word of the sung lyric line (LyricsView): dim until sung; as the line's fill passes (`k`) its bright copy
// fills it from the left with a soft front (shaders/wipe.frag), a glow rises behind it and fades after; it lifts a little and
// settles. The glow and the fill's layer exist only while they show, so a line costs one or two of them.
Item {
    id: w
    property real clock: 0
    required property var modelData
    property alias font: dim.font
    property alias lineHeight: dim.lineHeight
    property real k: 0                 // how far the line's fill is through this word, 0..1 (smoothed by the line)
    // the glow: up while the word fills, then fades over 0.8 s from when it was full
    property real full: -1
    onKChanged: if (k >= 0.999 && full < 0) full = clock; else if (k < 0.999) full = -1;
    readonly property real heat: k <= 0 ? 0 : full < 0 ? Math.min(1, k * 4) : Math.max(0, 1 - (clock - full) / 0.8)
    implicitWidth: dim.implicitWidth; implicitHeight: dim.implicitHeight
    transform: Translate { y: -Theme.px(3) * w.heat + Theme.px(1) * (1 - w.k) }
    Loader {   // the glow: a blurred copy, only while it shows
        active: w.heat > 0.01
        anchors.fill: parent
        sourceComponent: Text {
            text: w.modelData.text; color: Theme.ink; font: dim.font; lineHeight: dim.lineHeight
            opacity: 0.55 * w.heat
            layer.enabled: true
            layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 20; autoPaddingEnabled: true }
        }
    }
    Text { id: dim; text: w.modelData.text; color: Theme.ink; opacity: 0.42 }
    Text {
        text: w.modelData.text; color: Theme.ink; font: dim.font; lineHeight: dim.lineHeight
        visible: w.k > 0
        layer.enabled: w.k > 0 && w.k < 0.999
        layer.effect: ShaderEffect {
            property real edge: w.k
            property real feather: Math.min(0.9, Theme.px(18) / Math.max(1, w.width))
            fragmentShader: Qt.resolvedUrl("../shaders/wipe.frag.qsb")
        }
    }
}
