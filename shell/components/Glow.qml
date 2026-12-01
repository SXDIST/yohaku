import QtQuick
import qs

// Focus or hover as one number `v`, 0…1, for whatever lights up with it (a fill, a frame, an underline, a colour):
// it comes quickly with the emphasized ease and goes a little slower, so the pointer leaves a short trail. The
// same timing as the rows of the start panel and the notifications column. `mix(a, b)`: a colour on the way.
//   Glow { id: g; lit: hit.containsMouse }   …   opacity: g.v · color: g.mix(Theme.ink2, Theme.ink)
Item {
    id: root
    property bool lit: false
    property real v: 0
    visible: false
    states: State { name: "lit"; when: root.lit; PropertyChanges { target: root; v: 1 } }
    transitions: [
        Transition { to: "lit"; NumberAnimation { property: "v"; duration: Theme.mFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } },
        Transition { from: "lit"; NumberAnimation { property: "v"; duration: Theme.mBase; easing.type: Easing.OutCubic } }
    ]
    function mix(a, b) { return Qt.rgba(a.r + (b.r - a.r) * v, a.g + (b.g - a.g) * v, a.b + (b.b - a.b) * v, a.a + (b.a - a.a) * v); }
}
