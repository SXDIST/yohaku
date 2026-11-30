import QtQuick
import qs

// Brings its parent in when it is made: clear and a little low, then after `delay` ms it fades and rises into
// place, as the lines of the sheet of shortcuts and of Settings do under their typed names. `on`: false, it is
// simply there (a list refilled later, a search). The parent must not have a transform of its own.
Item {
    id: root
    property bool on: true
    property int delay: 0
    readonly property Item it: parent
    visible: false

    Translate { id: lift }
    Component.onCompleted: {
        if (!on || !it || Theme._m === 0) return;
        it.transform = [lift];
        it.opacity = 0; lift.y = Theme.px(3);
        come.start();
    }
    SequentialAnimation {
        id: come
        PauseAnimation { duration: Math.round(root.delay * Theme._m) }
        ParallelAnimation {
            NumberAnimation { target: root.it; property: "opacity"; to: 1; duration: Theme.mBase; easing.type: Easing.OutCubic }
            NumberAnimation { target: lift; property: "y"; to: 0; duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph }
        }
    }
}
