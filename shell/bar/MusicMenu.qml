pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// Right-click on the bar's track: what the bar shows (the same switches will live in Settings → Bar),
// then pause, next, and the app itself. A full-screen layer under the bar like the control centre, not an
// xdg popup: the compositor unmaps a popup the moment a click lands outside it, so it could only vanish,
// never fade. A click off the panel closes it; so does another popup opening, and it closes theirs.
Lazy {
    id: lazy
    required property var bar
    required property Item from        // the indicator it drops from
    property bool open: false
    want: open
    exitMs: Theme.mFast
    onOpenChanged: if (open) Ui.close()
    property Connections _ui: Connections {
        target: Ui
        function onOpenChanged() { if (Ui.open !== "") lazy.open = false; }
    }

    PanelWindow {
        id: win
        screen: lazy.bar.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Normal
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "yohaku-music-menu"
        WlrLayershell.keyboardFocus: Ui.auth ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive

        MouseArea { anchors.fill: parent; onClicked: lazy.open = false }

        Panel {
            id: panel
            x: Math.round(lazy.from.mapToItem(null, 0, 0).x) - Theme.s2
            y: Theme.barBottom ? parent.height - height - Theme.s2 : Theme.s2
            width: Theme.px(360); height: col.implicitHeight
            opacity: lazy.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
            focus: true
            Component.onCompleted: forceActiveFocus()
            Keys.onEscapePressed: lazy.open = false
            MouseArea { anchors.fill: parent }       // clicks on the panel stay on the panel

            Column {
                id: col
                width: parent.width
                topPadding: Theme.px(6); bottomPadding: Theme.px(6)
                Label { x: Theme.px(18); topPadding: Theme.px(12); bottomPadding: Theme.px(10); text: "Show in bar" }
                Repeater {
                    model: [
                        { t: "Text", key: "barText", opts: [{ value: "title", text: "Title" }, { value: "lyrics", text: "Lyrics" }, { value: "none", text: "None" }] },
                        { t: "Visualizer", key: "barViz", opts: [{ value: "small", text: "Small" }, { value: "wide", text: "Wide" }, { value: "off", text: "Off" }] }
                    ]
                    Item {
                        id: mr
                        required property var modelData
                        width: col.width; height: Theme.px(40)
                        Text { x: Theme.px(18); anchors.verticalCenter: parent.verticalCenter; text: mr.modelData.t; color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(13) }
                        Seg {
                            anchors { right: parent.right; rightMargin: Theme.px(18); verticalCenter: parent.verticalCenter }
                            options: mr.modelData.opts
                            value: Prefs[mr.modelData.key]
                            onPicked: v => Prefs[mr.modelData.key] = v
                        }
                    }
                }
                Item {
                    width: col.width; height: Theme.px(40)
                    Text { x: Theme.px(18); anchors.verticalCenter: parent.verticalCenter; text: "Bar edge"; color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(13) }
                    Switch {
                        anchors { right: parent.right; rightMargin: Theme.px(18); verticalCenter: parent.verticalCenter }
                        checked: Prefs.barEdge
                        onToggled: on => Prefs.barEdge = on
                    }
                }
                Item {
                    width: col.width; height: Theme.px(40)
                    Text { x: Theme.px(18); anchors.verticalCenter: parent.verticalCenter; text: "Time lyrics from the audio"; color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(13) }
                    Switch {
                        anchors { right: parent.right; rightMargin: Theme.px(18); verticalCenter: parent.verticalCenter }
                        checked: Prefs.lyricsAlign
                        onToggled: on => Prefs.lyricsAlign = on
                    }
                }
                Item { width: col.width; height: Theme.px(13); Rectangle { y: Theme.px(6); width: parent.width; height: 1; color: Theme.ink4 } }
                Repeater {
                    model: [
                        { icon: Media.playing ? "pause" : "play", t: Media.playing ? "Pause" : "Play", f: () => Media.toggle() },
                        { icon: "skip-forward", t: "Next", f: () => Media.next() },
                        { icon: "external-link", t: "Open " + (Media.source || "player"), f: () => Media.raise() },
                        { icon: "settings", t: "More settings", f: () => Ui.showSettings("music") }
                    ]
                    Item {
                        id: mi
                        required property var modelData
                        width: col.width; height: Theme.px(36)
                        Rectangle { anchors.fill: parent; color: Theme.hover; opacity: mh.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.mFast } } }
                        Row {
                            x: Theme.px(18); anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.px(12)
                            Icon { anchors.verticalCenter: parent.verticalCenter; name: mi.modelData.icon; size: 15; color: mh.containsMouse ? Theme.ink : Theme.ink3 }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: mi.modelData.t; color: mh.containsMouse ? Theme.ink : Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(13) }
                        }
                        MouseArea { id: mh; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { mi.modelData.f(); lazy.open = false; } }
                    }
                }
            }
        }
    }
}
