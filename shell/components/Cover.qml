import QtQuick
import qs

// The track's cover as the player's dot matrix (shaders/picture.frag): square dots with the picture's shading,
// black left as the faint unlit grid. A new cover replaces the old one dot by dot in Bayer order (700 ms).
// Any picture works the same way (the wallpaper chooser): it fills the item, cropped about its centre.
// Two small images take turns: the one being shown and the previous one; each is decoded at one pixel per
// dot of the largest size (112² ≈ 50 KB of texture).
Item {
    id: root
    property string source: ""               // the cover URL (file://, http(s)://, data:)
    property real dotSize: Theme.px(2)
    property real gap: Theme.px(1)
    property real off: 0.055
    property int texels: 112                 // the decoded cover's size: one pixel per dot at the largest
    property int duration: 700               // the dissolve from one picture to the next

    property int cur: 1                      // which image holds the cover on screen (a loads first)
    property real progress: 1
    property bool hasOld: false

    function img(i) { return i === 0 ? a : b; }
    onSourceChanged: {
        // players often clear the cover for a moment between tracks: only an empty cover that stays
        // empty fades the picture out, otherwise the old cover turns straight into the new one
        if (!source) { clear.restart(); return; }
        clear.stop();
        const next = img(1 - cur);
        if (String(next.source) === source && next.status === Image.Ready) { swap(); return; }
        next.source = source;
    }
    Timer { id: clear; interval: 300; onTriggered: { root.img(1 - root.cur).source = ""; root.swap(); } }
    Component.onCompleted: { a.source = source; }

    function swap() {
        hasOld = img(cur).status === Image.Ready && img(cur).source != "";
        cur = 1 - cur;
        progress = 0;
        reveal.restart();
    }
    NumberAnimation { id: reveal; target: root; property: "progress"; from: 0; to: 1; duration: root.duration; easing.type: Easing.InOutCubic }

    component Src: Image {
        visible: false
        asynchronous: true
        cache: true
        smooth: true
        sourceSize: Qt.size(root.texels, root.texels)   // fixed: a size animation must not re-decode
        readonly property real aspect: implicitHeight > 0 ? implicitWidth / implicitHeight : 1
    }
    Src { id: a; onStatusChanged: if (status === Image.Ready && root.cur === 1 && String(source) === root.source) root.swap() }
    Src { id: b; onStatusChanged: if (status === Image.Ready && root.cur === 0 && String(source) === root.source) root.swap() }

    ShaderEffect {
        anchors.fill: parent
        readonly property Image now: root.img(root.cur)
        readonly property Image was: root.img(1 - root.cur)
        property var src0: was
        property var src1: now
        property vector4d ink: Qt.vector4d(Theme.ink.r, Theme.ink.g, Theme.ink.b, 1)
        property vector2d size: Qt.vector2d(width, height)
        property real dotSize: root.dotSize
        property real gap: root.gap
        property real off: root.off
        property real progress: root.progress
        property real hasOld: root.hasOld ? 1 : 0
        property real hasNew: now.status === Image.Ready && root.source !== "" ? 1 : 0
        property real aspect0: was.aspect
        property real aspect1: now.aspect
        property real texels: root.texels
        property real frame: height > 0 ? width / height : 1
        fragmentShader: Qt.resolvedUrl("../shaders/picture.frag.qsb")
    }
}
