import QtQuick
import qs
import qs.bar

// Settings → Bar: the bar itself, drawn by the same code (bar/BarBody.qml), following every change at
// once. It is laid out at least 1100 px wide (a screen's bar has far more room than the page) and scaled
// to the page. Alerts show as they are now.
Rectangle {
    id: root
    width: parent ? parent.width : 0
    readonly property real wide: Math.max(width - 2, Theme.px(1100))
    readonly property real k: (width - 2) / wide
    height: Math.round(Theme.barH * k) + 2
    color: "transparent"
    border.width: 1; border.color: Theme.ink4
    clip: true
    BarBody {
        x: 1; y: 1; width: root.wide; height: Theme.barH
        scale: root.k; transformOrigin: Item.TopLeft
        preview: true
    }
}
