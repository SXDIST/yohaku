import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// Wallpaper on the background layer; niri keeps it still while workspaces scroll
// (layer-rule place-within-backdrop in niri/config.kdl).
// Memory: dot wallpapers are stored at their dot grid (1280×720 = 2 px cells from Settings, the bundled one 640×360) and upscaled on the GPU
// with nearest filtering, so the texture is ~4 MB instead of ~15 MB. Never set sourceSize to the screen for
// such an image: Qt would then upscale it on the CPU. A photo (Settings → Wallpaper → Photo) is the opposite. Grain is a separate tiled layer, not baked in.
// A new wallpaper comes down the screen as a dithered curtain over the old one (shaders/wallswap.frag): two
// images take turns, the next one loads unseen and the old one is let go when the curtain is down.
// The live eye (wallpaper/Eye, Prefs.wallEye) is drawn over them instead: it fades in, then the pictures are let
// go; it follows the pointer over the desktop of any output (Wall.gaze) and blinks at a click there.
PanelWindow {
    id: w
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: Theme.bg
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "yohaku-wallpaper"

    readonly property real dpr: w.screen ? w.screen.devicePixelRatio : 1
    property int cur: 0                         // the image on screen
    property real progress: 1
    readonly property bool turning: turn.running
    function img(i) { return i === 0 ? a : b; }

    // the eye covers the screen: the pictures under it can go
    readonly property bool eyeOver: eyeLoader.item !== null && eyeLoader.item.opacity === 1
    readonly property string want: eyeOver ? "" : Prefs.wallUrl
    onWantChanged: take()
    Component.onCompleted: { a.photo = Prefs.wallPhoto; a.source = want; }
    function take() {
        if (turn.running) turn.complete();
        if (!want) { a.source = ""; b.source = ""; return; }
        const now = img(cur), next = img(1 - cur);
        if (String(now.source) === want) { next.source = ""; return; }
        if (String(next.source) === want && next.status === Image.Ready) { swap(); return; }
        next.photo = Prefs.wallPhoto;
        next.source = want;
    }
    // the next one is there (or could not be read: then the curtain brings the bare background)
    function arrived(i) {
        const it = img(i);
        if (i !== cur && String(it.source) === want && (it.status === Image.Ready || it.status === Image.Error)) swap();
    }
    function swap() {
        const old = img(cur);
        const had = old.status === Image.Ready && String(old.source) !== "";
        cur = 1 - cur;
        if (!had || Theme._m === 0) { progress = 1; old.source = ""; return; }
        progress = 0;
        turn.restart();
    }
    NumberAnimation {
        id: turn
        target: w; property: "progress"; from: 0; to: 1
        duration: Math.round(1100 * Theme._m)
        easing.type: Easing.InOutSine
        onFinished: w.img(1 - w.cur).source = ""     // the old one's memory goes back
    }

    WallPic { id: a; index: 0; host: w }
    WallPic { id: b; index: 1; host: w }

    ShaderEffect {
        anchors.fill: parent
        visible: w.turning
        readonly property Image now: w.img(w.cur)
        readonly property Image was: w.img(1 - w.cur)
        property var src0: was
        property var src1: now
        property vector2d size: Qt.vector2d(width, height)
        property real cell: 2
        property real band: 0.32
        property real progress: w.progress
        property real aspect0: was.aspect
        property real aspect1: now.aspect
        property vector4d bg: Qt.vector4d(Theme.bg.r, Theme.bg.g, Theme.bg.b, 1)
        property real has0: was.status === Image.Ready ? 1 : 0
        property real has1: now.status === Image.Ready ? 1 : 0
        fragmentShader: Qt.resolvedUrl("../shaders/wallswap.frag.qsb")
    }

    // kept while it fades out over the picture coming back
    property bool eyeHold: false
    Connections { target: Prefs; function onWallEyeChanged() { if (!Prefs.wallEye) w.eyeHold = true; } }
    Loader {
        id: eyeLoader
        anchors.fill: parent
        active: Prefs.wallEye || w.eyeHold
        sourceComponent: Eye {
            id: eye
            alive: true
            dpr: w.dpr
            hasTarget: Wall.gazeSeen
            target: Qt.point(Wall.gazeX - (w.screen ? w.screen.x : 0), Wall.gazeY - (w.screen ? w.screen.y : 0))
            opacity: 0
            Component.onCompleted: opacity = Qt.binding(() => Prefs.wallEye ? 1 : 0)
            Behavior on opacity { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } }
            onOpacityChanged: if (opacity === 0 && !Prefs.wallEye) w.eyeHold = false
            Connections { target: Wall; function onBlink() { eye.blink(); } }
        }
    }
    // the pointer over the desktop: where the eye looks; a click blinks it. niri gives no pointer to a surface
    // placed within the backdrop, so a clear window of its own on the same layer hears it (only for the eye)
    LazyLoader {
        active: Prefs.wallEye
        PanelWindow {
            screen: w.screen
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "yohaku-wallpaper-eye"
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                onPositionChanged: m => Wall.gaze(m.x + (w.screen ? w.screen.x : 0), m.y + (w.screen ? w.screen.y : 0))
                onPressed: Wall.blink()
            }
        }
    }
    Grain {}
}
