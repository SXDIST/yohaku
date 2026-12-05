import QtQuick
import qs
import qs.components
import qs.services

// What the bar draws: mark, workspaces, window title · track, clock and weather · load meters (each opens the
// Load panel), alerts, tray,
// layout, volume (the mixer), notifications (their column), the control centre's dots. The bar's window (Bar.qml) holds one; Settings → Bar holds another as its live preview
// (`preview`: nothing in it reacts to the pointer and it starts no spectrum of its own).
Item {
    id: root
    property var win: null                  // the bar's PanelWindow; null in the preview
    property bool preview: false
    readonly property Item musicItem: music
    readonly property Item metersItem: meters
    readonly property Item volumeItem: vol
    signal menu()                           // right-click on the track
    signal trayMenu(var handle, real rightX) // right-click on a tray icon
    clip: root.preview          // the window clips itself; the preview needs its own edge

    Rectangle {
        anchors.fill: parent
        color: Theme.base
        Grain {}
        // the hairline on the side that faces the desktop
        Rectangle { width: parent.width; y: Theme.barBottom ? 0 : parent.height - 1; height: 1; color: Theme.ink4; visible: !edge.visible }
    }

    // a fullscreen window covers this bar (Niri.covered): nothing in it is seen, so nothing in it moves
    readonly property bool covered: !!win && !!win.screen && Niri.covered.indexOf(win.screen.name) >= 0
    // music: the spectrum runs while a visualizer (or the edge) is shown and something plays
    readonly property bool wantsCava: !root.preview && !root.covered && Media.playing && (music.visible && Prefs.barViz !== "off" || Prefs.barEdge)
    onWantsCavaChanged: wantsCava ? Cava.watch(false) : Cava.unwatch(false)
    Component.onDestruction: if (wantsCava) Cava.unwatch(false)

    // edge: the bottom hairline becomes the spectrum, edge to edge, while music plays
    Spectrum {
        id: edge
        visible: Prefs.barEdge && Media.playing
        y: Theme.barBottom ? 0 : parent.height - height
        // grows away from the desktop either way (mirrored up/down only: low notes stay on the left)
        transform: Scale { yScale: Theme.barBottom ? -1 : 1; origin.y: edge.height / 2 }
        cols: Math.floor((root.width + 1) / 3); rows: 3
        dotSize: 2; gap: 1; off: 0.10
        values: visible ? Cava.values.map(v => Math.min(1, v * 1.3)) : []
    }

    // left
    Row {
        id: left
        anchors { left: parent.left; leftMargin: Theme.s4; top: parent.top; bottom: parent.bottom }
        spacing: Theme.s5
        // the mark: a click opens the start panel (an underline marks it open)
        Item {
            id: mark
            width: markText.implicitWidth; height: Theme.barH
            readonly property bool open: !!root.win && Ui.open === "start" && Ui.screen === root.win.screen
            Text {
                id: markText
                anchors.verticalCenter: parent.verticalCenter
                text: "余"
                color: Theme.ink
                font.family: Theme.fCjk
                font.pixelSize: Theme.px(17)
            }
            MouseArea {
                anchors.fill: parent; anchors.leftMargin: -Theme.s4; anchors.rightMargin: -Theme.s2
                enabled: !root.preview
                cursorShape: Qt.PointingHandCursor
                onClicked: { if (Ui.screen !== root.win.screen) Ui.show("start"); else Ui.toggle("start"); }
            }
            Rectangle {
                y: Theme.barBottom ? 0 : parent.height - 1; x: -Theme.s2
                width: parent.width + Theme.s2 * 2; height: 1; color: Theme.ink
                opacity: mark.open ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.mBase } }
            }
        }
        Workspaces { id: spaces; output: root.win && root.win.screen ? root.win.screen.name : ""; height: parent.height }
        // the title takes what the centre leaves; with too little it goes
        WindowTitle {
            visible: Prefs.barTitle && root.titleRoom >= Theme.px(48)
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, Theme.px(root.preview ? 220 : 560), root.titleRoom)
        }
    }

    // The three groups never overlap, at any scale or width. The right one is as wide as it is; the centre
    // stays on the screen's centre line while it can, then moves left out of the right one's way; the track
    // narrows (Music.room) or goes when even that is not enough; the window title takes what is left of the left.
    readonly property int gap: Theme.s5
    readonly property real leftEnd: left.x + mark.width + left.spacing + spaces.width     // the mark and workspaces
    readonly property real centreMax: tail.x - gap                                         // the right group's edge
    readonly property real musicRoom: centreMax - (leftEnd + gap) - clock.width - 1 - centre.spacing * 2
    readonly property real titleRoom: centre.x - gap - (leftEnd + left.spacing)

    // centre: the clock on the screen's centre line; while a track is on, the track and the clock are
    // centred together
    Row {
        id: centre
        anchors.verticalCenter: parent.verticalCenter
        x: Math.round(Math.max(root.leftEnd + root.gap, Math.min((root.width - width) / 2, root.centreMax - width)))
        spacing: Theme.s3
        Music {
            id: music
            squeeze: root.preview ? 0.45 : 1
            hidden: root.covered
            room: root.musicRoom
            visible: Media.has && root.musicRoom >= Theme.px(40)
            anchors.verticalCenter: parent.verticalCenter
            open: !!root.win && Ui.open === "player" && Ui.screen === root.win.screen
            onClicked: { if (Ui.screen !== root.win.screen) Ui.show("player"); else Ui.toggle("player"); }
            onMenu: root.menu()
        }
        Rectangle { visible: music.visible; width: 1; height: Theme.px(14); color: Theme.ink4; anchors.verticalCenter: parent.verticalCenter }
        // clock, date and weather: a click opens the calendar (an underline marks it open)
        Item {
            id: clock
            anchors.verticalCenter: parent.verticalCenter
            width: when.implicitWidth; height: Theme.barH
            readonly property bool open: !!root.win && Ui.open === "calendar" && Ui.screen === root.win.screen
            MouseArea {
                anchors.fill: parent; anchors.leftMargin: -Theme.s2; anchors.rightMargin: -Theme.s2
                enabled: !root.preview
                cursorShape: Qt.PointingHandCursor
                onClicked: { if (Ui.screen !== root.win.screen) Ui.show("calendar"); else Ui.toggle("calendar"); }
            }
            Rectangle {
                y: Theme.barBottom ? 0 : parent.height - 1; x: -Theme.s2
                width: parent.width + Theme.s2 * 2; height: 1; color: Theme.ink
                opacity: clock.open ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.mBase } }
            }
            Row {
                id: when
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.s3
                Text {
                    anchors.baseline: day.baseline
                    text: Time.bar
                    color: Theme.ink
                    font.family: Theme.fMono
                    font.pixelSize: Theme.px(13)
                    font.weight: Font.Medium
                    font.letterSpacing: Theme.px(13) * 0.04
                    renderType: Text.NativeRendering
                }
                Label { id: day; anchors.verticalCenter: parent.verticalCenter; text: Time.day; visible: !!text }
                Row {
                    visible: Prefs.barWeather && Weather.has
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.px(6)
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: Weather.now ? Weather.icon(Weather.now.code, Weather.now.day) : ""
                        size: 14; color: clock.open ? Theme.ink : Theme.ink2
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Weather.now ? Weather.deg(Weather.now.temp) : ""
                        color: clock.open ? Theme.ink : Theme.ink2
                        font.family: Theme.fMono
                        font.pixelSize: Theme.px(12.5)
                        renderType: Text.NativeRendering
                    }
                }
            }
        }
    }

    // right: the tray, then the system cluster. Each sign opens its own: the volume the mixer, the bell the
    // notifications column, the layout the next layout; the dots at the end the control centre. Scrolling anywhere
    // over the cluster changes the volume; a middle click mutes (volume, microphone) or holds the notifications.
    function openHere(name) { if (Ui.screen !== root.win.screen) Ui.show(name); else Ui.toggle(name); }
    function isOpen(name) { return !!root.win && Ui.open === name && Ui.screen === root.win.screen; }
    Row {
        id: tail
        anchors { right: parent.right; rightMargin: Theme.s4; verticalCenter: parent.verticalCenter }
        spacing: Theme.px(18)
        // load meters: a click on one opens the Load panel at its page (load/Load.qml)
        Meters { id: meters; visible: any; win: root.win; preview: root.preview; hidden: root.covered; anchors.verticalCenter: parent.verticalCenter }
        AlertRow { id: alerts; preview: root.preview; anchors.verticalCenter: parent.verticalCenter; visible: any }
        Tray { id: tray; visible: Prefs.barTray; anchors.verticalCenter: parent.verticalCenter; onMenuFor: (h, x) => root.trayMenu(h, x) }
        Rectangle { width: 1; height: Theme.px(14); color: Theme.ink4; anchors.verticalCenter: parent.verticalCenter; visible: tray.any && tray.visible }
        Item {
            id: sys
            anchors.verticalCenter: parent.verticalCenter
            width: cluster.implicitWidth; height: Theme.barH
            MouseArea {
                anchors.fill: parent; anchors.leftMargin: -Theme.s2; anchors.rightMargin: -Theme.s2
                enabled: !root.preview
                acceptedButtons: Qt.NoButton
                onWheel: ev => Audio.setVolume(Math.min(Prefs.volMax / 100, Audio.volume + (ev.angleDelta.y > 0 ? 1 : -1) * Prefs.volStep / 100))
            }
            Row {
                id: cluster
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.px(18)
                Sign {
                    id: lay
                    visible: Prefs.barLayout === "always" ? Niri.layouts.length > 0 : Prefs.barLayout === "several" && Niri.layouts.length > 1
                    active: !root.preview
                    onClicked: Niri.switchLayout(true)
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Niri.layoutShort
                        color: lay.ink
                        font.family: Theme.fMono
                        font.pixelSize: Theme.px(11.5)
                        font.weight: Font.Medium
                        font.letterSpacing: Theme.px(11.5) * 0.06
                        renderType: Text.NativeRendering
                    }
                }
                Sign {
                    id: vol
                    visible: Prefs.barVolume || Audio.muted       // muted shows either way
                    active: !root.preview
                    open: root.isOpen("mixer")
                    onClicked: root.openHere("mixer")
                    onMiddle: Audio.setMuted(!Audio.muted)
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: Audio.muted ? "volume-x" : "volume-2"
                        color: Audio.muted && !vol.hot && !vol.open ? Theme.ink3 : vol.ink
                    }
                }
                // the mic shows only while muted: a reminder, not an alarm (a click: the mixer; a middle click unmutes)
                Sign {
                    id: mic
                    visible: Audio.micMuted
                    active: !root.preview
                    open: root.isOpen("mixer") && !Prefs.barVolume
                    onClicked: root.openHere("mixer")
                    onMiddle: Audio.setMicMuted(false)
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "mic-off"; color: mic.hot ? Theme.ink : Theme.ink3 }
                }
                // bell: crossed under Do not disturb, dotted when something was held
                Sign {
                    id: bell
                    active: !root.preview
                    open: root.isOpen("notifs")
                    onClicked: root.openHere("notifs")
                    onMiddle: Prefs.dnd = !Prefs.dnd
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: Notifs.dnd ? (Notifs.held > 0 ? "bell-dot" : "bell-off") : "bell"
                        color: Notifs.dnd ? Theme.ink : bell.ink
                    }
                }
                // the control centre: four dots, its 2×2 of switches in small
                Sign {
                    id: cc
                    active: !root.preview
                    open: root.isOpen("control")
                    onClicked: root.openHere("control")
                    Grid {
                        anchors.verticalCenter: parent.verticalCenter
                        columns: 2; spacing: Theme.px(3)
                        Repeater {
                            model: 4
                            Rectangle { width: Theme.px(3); height: width; color: cc.ink }
                        }
                    }
                }
            }
        }
    }

    // the preview only shows
    MouseArea { anchors.fill: parent; enabled: root.preview; hoverEnabled: true; acceptedButtons: Qt.AllButtons; onWheel: ev => ev.accepted = true }
}
