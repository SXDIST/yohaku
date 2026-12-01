import QtQuick
import qs
import qs.services

// The day as a row of square dots, one per half hour: what has gone is the faint unlit grid, what is left
// is lit, brighter while the sun is up (sunrise and sunset from the weather, when there is one). The dots
// light up left to right as the panel opens.
Item {
    id: root
    property real now: Date.now()
    property real rise: 0                    // today's sunrise and sunset, ms; 0 = not known
    property real set: 0
    readonly property int cells: 48
    readonly property real dot: Theme.px(4)
    readonly property real gap: Theme.px(3)
    implicitWidth: cells * (dot + gap) - gap
    implicitHeight: dot

    readonly property real dayStart: { const d = new Date(now); d.setHours(0, 0, 0, 0); return d.getTime(); }
    property real shown: 0
    NumberAnimation on shown { from: 0; to: 1; duration: Math.round(520 * Theme._m); easing.type: Easing.OutCubic }

    Row {
        spacing: root.gap
        Repeater {
            model: root.cells
            Rectangle {
                required property int index
                readonly property real from: root.dayStart + index * 1800000
                readonly property bool gone: from + 1800000 <= root.now
                readonly property bool light: root.rise > 0 && from + 900000 >= root.rise && from + 900000 < root.set
                readonly property bool lit: !gone && index / root.cells < root.shown
                width: root.dot; height: root.dot
                color: Theme.ink
                opacity: !lit ? 0.10 : root.rise === 0 ? 0.72 : light ? 0.86 : 0.40
                Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
            }
        }
    }
}
