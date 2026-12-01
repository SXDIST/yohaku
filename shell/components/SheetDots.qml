import QtQuick
import qs

// A sheet's ground while it takes over from the other sheet (components/SheetSwap): Bayer dots of the
// panel's colour fill it over the other sheet, in that one's frame (shaders/sheetdots.frag). Sits in the sheet, under its hairline
// and ticks; the sheet's own colour is clear meanwhile.
ShaderEffect {
    required property SheetSwap swap
    anchors.fill: parent
    z: -1
    visible: swap.handing
    property vector2d size: Qt.vector2d(width, height)
    property real cell: Theme.px(3)
    property real progress: swap.ground
    property vector4d base: Qt.vector4d(Theme.base.r, Theme.base.g, Theme.base.b, 1)
    fragmentShader: Qt.resolvedUrl("../shaders/sheetdots.frag.qsb")
}
