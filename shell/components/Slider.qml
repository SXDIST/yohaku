import QtQuick
import qs

// A Rail you can drag, click or scroll. `moved(v)` while dragging, `released(v)` at the end; the owner
// decides what the value is (the rail follows `value`, not the pointer, so a refused change snaps back).
Rail {
    id: root
    property real step: 0.05
    signal moved(real v)
    signal released(real v)
    property bool dragging: hit.pressed
    hot: hit.containsMouse || hit.pressed

    MouseArea {
        id: hit
        anchors.fill: parent; anchors.topMargin: -8; anchors.bottomMargin: -8
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        preventStealing: true
        function at(x) { return Math.max(0, Math.min(1, x / root.width)); }
        onPressed: ev => root.moved(at(ev.x))
        onPositionChanged: ev => { if (pressed) root.moved(at(ev.x)); }
        onReleased: ev => root.released(at(ev.x))
        onWheel: ev => { const v = Math.max(0, Math.min(1, root.value + (ev.angleDelta.y > 0 ? root.step : -root.step))); root.moved(v); root.released(v); }
    }
}
