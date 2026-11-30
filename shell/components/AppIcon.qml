import QtQuick
import Quickshell
import qs

// An app's icon (from the icon theme) drawn in the shell's ink by one shader: plain bone at row size, or a
// halftone of square dots (`dots`) for large sizes, revealed in Bayer order by `progress`.
Item {
    id: root
    property string icon: ""                 // icon name or path, as a desktop entry gives it
    property bool dots: false
    property int cells: 50                   // dots across (dots mode)
    property real inset: 0.1                 // empty margin of the dot field around the icon
    property real grid: 0.08                 // the faint grid of unlit dots
    property real progress: 1
    property color color: Theme.ink

    readonly property string path: icon ? Quickshell.iconPath(icon, true) : ""
    readonly property bool ready: img.status === Image.Ready

    Image {
        id: img
        visible: false
        source: root.path
        asynchronous: true
        smooth: true
        // dots: about one texel per dot, so one sample is the dot's average; tone: 2× for crisp edges
        readonly property int n: root.dots ? Math.round(root.cells * (1 - 2 * root.inset)) : Math.ceil(root.width * 2)
        sourceSize: Qt.size(n, n)
    }
    ShaderEffect {
        anchors.fill: parent
        visible: root.dots || root.ready
        property var source: img
        property vector4d ink: Qt.vector4d(root.color.r, root.color.g, root.color.b, 1)
        property vector2d size: Qt.vector2d(width, height)
        property real mode: root.dots ? 1 : 0
        property real cells: root.cells
        property real inset: root.inset
        property real grid: root.grid
        property real progress: root.ready ? root.progress : 0
        fragmentShader: Qt.resolvedUrl("../shaders/icon.frag.qsb")
    }
}
