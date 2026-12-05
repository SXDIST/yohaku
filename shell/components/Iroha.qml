pragma ComponentBehavior: Bound
import QtQuick
import qs

// A password line that writes the Iroha poem instead of dots: the n-th character typed shows the n-th kana of
// いろはにほへと…, the old poem that uses each kana once, so what shows says how long the password is and
// nothing else (the same as dots). Each kana is brushed on as the lyrics' words are sung: it shows from the
// top left to the bottom right with a ragged, soaking front (shaders/brush.frag), a glow rises behind it and
// fades, and it lifts a little and settles. A backspace lets the last one sink and fade; cleared all at once
// (a wrong password), they go from the end back, one after another.
//
// `count`: how many characters are typed. `hush`: dimmed, while the password is being checked. `end`: where
// what is written ends (for a caret). Only `fit` kana fit the width; more typed keeps the line full.
Item {
    id: root
    property int count: 0
    property bool hush: false
    property real size: Theme.px(20)
    property color color: Theme.ink

    readonly property string poem: "いろはにほへとちりぬるをわかよたれそつねならむうゐのおくやまけふこえてあさきゆめみしゑひもせす"
    readonly property real step: Math.round(size * 1.24)
    readonly property int fit: Math.max(1, Math.floor(width / step))
    readonly property int shown: Math.min(count, fit)
    readonly property real end: shown * step
    implicitHeight: Math.round(size * 1.6)

    // slots only grow (they are reused, never recreated on screen); `peak` is how many were up before the line
    // was cleared, kept while it is 0, so each one knows its turn to go
    property int slots: 0
    property int peak: 0
    property bool _empty: true
    onShownChanged: {
        slots = Math.max(slots, shown);
        if (shown === 0) _empty = true;
        else { peak = _empty ? shown : Math.max(peak, shown); _empty = false; }
    }
    property real _hush: hush ? 0.45 : 1
    Behavior on _hush { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } }

    Repeater {
        model: root.slots
        Item {
            id: g
            required property int index
            readonly property bool on: index < root.shown
            readonly property string ch: root.poem.charAt(index % root.poem.length)
            x: index * root.step
            width: root.step; height: root.height

            property real k: 0          // how far the brush is through it, 0..1
            property real heat: 0       // the glow behind it
            property real gone: 1       // 0 on the line … 1 gone
            property int delay: 0
            opacity: (1 - gone) * root._hush
            visible: gone < 1
            transform: Translate { y: Theme.px(2) * (1 - g.k) - Theme.px(2) * g.heat + Theme.px(4) * g.gone }

            function appear() {
                leave.stop();
                gone = 0; k = 0; heat = 0;
                write.restart();
            }
            onOnChanged: {
                if (on) { appear(); return; }
                write.stop(); heat = 0; k = 1;
                delay = root.shown === 0 ? Math.max(0, root.peak - 1 - index) * Math.round(28 * Theme._m) : 0;
                leave.restart();
            }
            Component.onCompleted: if (on) appear()

            ParallelAnimation {
                id: write
                NumberAnimation { target: g; property: "k"; from: 0; to: 1; duration: Math.round(380 * Theme._m); easing.type: Easing.OutCubic }
                SequentialAnimation {
                    NumberAnimation { target: g; property: "heat"; from: 0; to: 1; duration: Math.round(150 * Theme._m); easing.type: Easing.OutCubic }
                    NumberAnimation { target: g; property: "heat"; to: 0; duration: Math.round(820 * Theme._m); easing.type: Easing.InOutQuad }
                }
            }
            SequentialAnimation {
                id: leave
                PauseAnimation { duration: g.delay }
                NumberAnimation { target: g; property: "gone"; to: 1; duration: Theme.mBase; easing.type: Easing.OutCubic }
            }

            // the kana with room around it for the glow; the brush and the glow are one shader on one small
            // layer, which exists only while it writes and glows
            Item {
                id: ink
                readonly property real pad: Math.round(root.size * 0.45)
                anchors.centerIn: parent
                width: glyph.implicitWidth + 2 * pad; height: glyph.implicitHeight + 2 * pad
                layer.enabled: g.k < 0.999 || g.heat > 0.01
                layer.effect: ShaderEffect {
                    property real edge: g.k
                    property real feather: 0.28
                    property real seed: (g.index * 7.31) % 13
                    property real heat: g.heat
                    property size texel: Qt.size(1 / Math.max(1, ink.width), 1 / Math.max(1, ink.height))
                    property real radius: ink.pad * 0.8
                    fragmentShader: Qt.resolvedUrl("../shaders/brush.frag.qsb")
                }
                Text {
                    id: glyph
                    x: ink.pad; y: ink.pad
                    text: g.ch
                    color: root.color
                    font.family: Theme.fCjk; font.pixelSize: root.size; font.weight: Font.Light
                }
            }
        }
    }
}
