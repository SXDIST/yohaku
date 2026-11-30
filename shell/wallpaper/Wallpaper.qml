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
PanelWindow {
    id: w
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: Theme.bg
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "yohaku-wallpaper"

    Image {
        anchors.fill: parent
        source: Prefs.wallUrl
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        smooth: Prefs.wallPhoto     // the dither is pixel art: nearest filtering keeps the dots square
        // a photo is decoded at the screen's size, not its own (a 6000 px picture would be ~100 MB)
        sourceSize: Prefs.wallPhoto ? Qt.size(w.width * (w.screen ? w.screen.devicePixelRatio : 1), w.height * (w.screen ? w.screen.devicePixelRatio : 1)) : undefined
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } }
    }
    Grain {}
}
