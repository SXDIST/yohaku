import QtQuick
import qs

// Film grain: one static tiled texture, drawn once per frame as a single quad. No shader, no animation.
Image {
    anchors.fill: parent
    source: Qt.resolvedUrl("../assets/grain.png")
    fillMode: Image.Tile
    visible: Theme.grain
    opacity: 0.045
    smooth: false
    asynchronous: true
    cache: true
}
