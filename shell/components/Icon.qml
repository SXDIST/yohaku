import QtQuick
import QtQuick.Shapes
import "icons.js" as Icons

// Lucide icon as a GPU path: crisp at any size, recoloured by a property (no image, no shader pass).
// Stroke 1.5 on the 24-unit grid = a 1 px hairline at 16 px. `path`: SVG path data on the same grid instead
// of a named icon (a part of one, to move on its own: calendar/Sky).
Item {
    id: root
    property string name
    property string path: ""
    property color color: "white"
    property real size: 16
    property real stroke: 1.5

    implicitWidth: size
    implicitHeight: size

    Shape {
        width: 24
        height: 24
        scale: root.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: root.color
            strokeWidth: root.stroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: root.path || Icons.paths[root.name] || "" }
        }
    }
}
