pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.services

// Settings → Windows: the screen in small, as niri would lay it out — the bar, then a strip of columns at
// "New window width", the gaps between them, the focused one with its ring (at its real thickness, not
// scaled: one pixel is what one pixel looks like), and where the view scrolls to under "Centre focus".
// Click a column to focus it; everything follows the settings at once.
Item {
    id: root
    width: parent ? parent.width : 0
    implicitHeight: frame.height + Theme.px(36)

    readonly property real aspect: Screen.width > 0 && Screen.height > 0 ? Screen.width / Screen.height : 16 / 9
    readonly property real logicalW: Screen.width > 0 ? Screen.width : 2560
    readonly property real k: (frame.width - 2) / logicalW       // logical px → preview px
    readonly property int count: 4
    property int focused: 1
    property int previous: 0

    // niri: a column of proportion p takes p of the view width less the gaps around it
    readonly property real viewW: frame.width - 2
    readonly property real gap: Math.max(1, Prefs.gaps * k)
    readonly property real colW: Math.max(Theme.px(6), (viewW - gap) * Prefs.columnWidth - gap)
    function colX(i) { return gap + i * (colW + gap); }
    // where the view stands: "always" centres the focused column; "never" moves only as far as it must;
    // "when needed" centres it only if it and the one focused before do not fit together
    readonly property real viewX: {
        const l = colX(focused), r = l + colW;
        const centred = l + colW / 2 - viewW / 2;
        const minimal = r + gap > viewW ? r + gap - viewW : 0;
        if (Prefs.centerColumn === "always") return centred;
        if (Prefs.centerColumn === "on-overflow") {
            const a = Math.min(l, colX(previous)), b = Math.max(r, colX(previous) + colW);
            return b - a + 2 * gap <= viewW ? Math.max(0, Math.min(a - gap, minimal)) : centred;
        }
        return minimal;
    }

    Rectangle {
        id: frame
        y: Theme.px(4)
        width: parent.width; height: Math.round(width / root.aspect)
        color: "transparent"; border.width: 1; border.color: Theme.ink4
        clip: true

        // the bar
        Rectangle {
            x: 1; width: parent.width - 2
            y: Theme.barBottom ? parent.height - 1 - height : 1
            height: Math.max(Theme.px(4), Math.round(Theme.barH * root.k))
            color: Theme.ink5
            Behavior on y { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
        }
        // the work area under (or over) it
        Item {
            id: area
            x: 1; width: parent.width - 2
            readonly property real barPx: Math.max(Theme.px(4), Math.round(Theme.barH * root.k))
            y: 1 + (Theme.barBottom ? 0 : barPx)
            height: parent.height - 2 - barPx

            Repeater {
                model: root.count
                Rectangle {
                    id: col
                    required property int index
                    readonly property bool on: index === root.focused
                    x: root.colX(index) - root.viewX
                    y: root.gap; height: area.height - 2 * root.gap
                    width: root.colW
                    color: on ? Qt.rgba(0.804, 0.769, 0.729, 0.06) : colHit.containsMouse ? Theme.hover : "transparent"
                    border.width: 1; border.color: Theme.ink4
                    Behavior on x { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } }
                    Behavior on width { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: Theme.mFast } }

                    // the window's "content": a title line and a few of text, faint
                    Column {
                        x: Theme.px(8); y: Theme.px(8); width: parent.width - Theme.px(16)
                        spacing: Theme.px(5)
                        visible: width > Theme.px(14)
                        Repeater {
                            model: 4
                            Rectangle {
                                required property int index
                                width: parent.width * [0.45, 0.9, 0.75, 0.6][index]; height: index === 0 ? 2 : 1
                                color: col.on ? Theme.ink3 : Theme.ink4
                            }
                        }
                    }
                    // the focus ring, at its real width (outside the window, as niri draws it)
                    Rectangle {
                        visible: col.on && Prefs.focusRing > 0
                        anchors.fill: parent; anchors.margins: -Prefs.focusRing
                        color: "transparent"; border.width: Prefs.focusRing; border.color: Theme.ink
                    }
                    MouseArea {
                        id: colHit
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: if (col.index !== root.focused) { root.previous = root.focused; root.focused = col.index; }
                    }
                }
            }
        }
    }
    Text {
        anchors { top: frame.bottom; topMargin: Theme.px(8) }
        text: "Click a column to focus it"
        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(11.5)
    }
    Text {
        anchors { top: frame.bottom; topMargin: Theme.px(8); right: parent.right }
        text: Prefs.gaps + " px gaps · " + (Prefs.focusRing ? Prefs.focusRing + " px ring" : "no ring")
        color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11)
    }
}
